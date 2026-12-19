import Foundation

/// One QR-linked "战利品" album. The QR payload is a random opaque token —
/// no private data, no hash, no encryption — valid only inside this app,
/// which maps the token to the album via this local registry.
struct CultSpolia: Codable, Identifiable {
    var id: String                 // random opaque token (QR payload)
    var albumID: String
    var createdAt: Date
    var tier: String = ""
    var lastLivePhotoDay: String = ""   // yyyy-MM-dd; one free visit per day
    var offeredCount: Int = 0
}

/// Certificate tier by number of offered photos to 斯波莉娅.
enum SpoliaTier: String, CaseIterable {
    case firstTaste = "初尝禁果"
    case shyOffering = "羞涩献出"
    case willing = "自觉打开"
    case fallen = "完全沦陷"
    case publicToy = "公开玩物"

    static func tier(for count: Int) -> SpoliaTier {
        switch count {
        case 0..<6: return .firstTaste
        case 6..<12: return .shyOffering
        case 12..<24: return .willing
        case 24..<36: return .fallen
        default: return .publicToy
        }
    }
}

final class CultSpoliaManager: ObservableObject {
    static let shared = CultSpoliaManager()
    private let storage = StorageManager.shared
    private let crypto = CryptoManager.shared
    private let regName = "cult-spolia-registry"

    @Published var spolia: [CultSpolia] = []

    private init() {
        spolia = (try? storage.loadCodable([CultSpolia].self, name: regName)) ?? []
    }

    private func persist() {
        try? storage.saveCodable(spolia, as: regName)
    }

    /// Opaque random token — not derived from any private data, not a hash,
    /// not encrypted. Scanning it outside this app yields only gibberish.
    private func newToken() -> String {
        "SPL-" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(12).uppercased()
    }

    /// Create the trophy album for a certificate. One QR per round maximum.
    @discardableResult
    func create(forCertificate certID: String, offerAssetIDs: [String], sourceAlbumID: String) -> CultSpolia {
        // reuse existing spolia for this round if present
        if let existing = spolia.first(where: { $0.id.hasPrefix("SPL-") && $0.albumID == sourceAlbumID }) {
            return existing
        }
        let token = newToken()
        let albumID = "spolia-\(token)"
        let s = CultSpolia(id: token, albumID: albumID, createdAt: Date())
        spolia.append(s)
        persist()

        AlbumManager.shared.ensureAlbum(
            id: albumID,
            name: "斯波莉娅 · 战利品 (\(certID.prefix(6)))",
            startTime: Date(), sessionID: certID, owner: .spolia
        )
        _ = try? crypto.albumKey(for: albumID)

        // Copy offered photos into the trophy album, encrypted.
        for aid in offerAssetIDs {
            copyAsset(aid, from: sourceAlbumID, to: albumID)
        }
        if let i = spolia.firstIndex(where: { $0.id == token }) {
            spolia[i].offeredCount = offerAssetIDs.count
            spolia[i].tier = SpoliaTier.tier(for: offerAssetIDs.count).rawValue
            persist()
        }
        // 新战利品箱 -> 天体教金标博主在 X 自动发一条带二维码证书的推文（幂等）
        XManager.shared.publishSpolia(token: token, spoliaID: albumID, certID: certID,
                                      tier: SpoliaTier.tier(for: offerAssetIDs.count).rawValue,
                                      offeredCount: offerAssetIDs.count)
        return spolia.first(where: { $0.id == token })!
    }

    private func copyAsset(_ id: String, from srcAlbum: String, to dstAlbum: String) {
        guard let a = try? storage.loadCodable(MediaAsset.self, name: "asset.\(id)", albumID: srcAlbum),
              let key = try? crypto.albumKey(for: srcAlbum) else { return }
        let data = try? crypto.open(
            Data(contentsOf: storage.mediaURL(for: a.encryptedFileName)), using: key
        )
        guard let data else { return }
        guard let dstKey = try? crypto.albumKey(for: dstAlbum) else { return }
        let newID = "spolia-img-\(UUID().uuidString)"
        let name = "\(newID).enc"
        try? crypto.seal(data, using: dstKey).write(to: storage.mediaURL(for: name), options: .atomic)
        let copy = MediaAsset(
            id: newID, albumID: dstAlbum, kind: a.kind,
            encryptedFileName: name, thumbFileName: nil, duration: a.duration,
            createdAt: Date(), checkItemID: "spolia-offer", stepIndex: 0, segmentIndex: 0,
            caption: "上供"
        )
        try? storage.saveCodable(copy, as: "asset.\(newID)", albumID: dstAlbum)
        AlbumManager.shared.commitAsset(copy)
    }

    func find(token: String) -> CultSpolia? {
        spolia.first { $0.id == token.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
    }

    func assets(for s: CultSpolia) -> [MediaAsset] {
        AlbumManager.shared.assets(in: s.albumID)
    }

    func addLivePhoto(_ asset: MediaAsset, to s: CultSpolia) {
        AlbumManager.shared.commitAsset(asset)
        guard let i = spolia.firstIndex(where: { $0.id == s.id }) else { return }
        spolia[i].offeredCount += 1
        spolia[i].tier = SpoliaTier.tier(for: spolia[i].offeredCount).rawValue
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        spolia[i].lastLivePhotoDay = f.string(from: Date())
        persist()
        XManager.shared.refreshSpolia(token: s.id, tier: spolia[i].tier,
                                      offeredCount: spolia[i].offeredCount)
    }

    func needLivePhotoToday(_ s: CultSpolia) -> Bool {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        return s.lastLivePhotoDay != f.string(from: Date())
    }

    /// Delete the album, all its photos, and invalidate the QR (remove token).
    func delete(_ s: CultSpolia) {
        AlbumManager.shared.deleteAlbum(id: s.albumID)
        spolia.removeAll { $0.id == s.id }
        persist()
        XManager.shared.removeSpolia(token: s.id)   // X 上对应推文与评论一并撤下
    }

    func clearPhotos(_ s: CultSpolia) {
        for a in assets(for: s) {
            CryptoManager.shared.secureWipe(StorageManager.shared.mediaURL(for: a.encryptedFileName))
            StorageManager.shared.deleteIndex("asset.\(a.id)")
        }
        StorageManager.shared.purgeTempDirectory()
        if let i = spolia.firstIndex(where: { $0.id == s.id }) {
            spolia[i].offeredCount = 0
            spolia[i].tier = SpoliaTier.tier(for: 0).rawValue
            spolia[i].lastLivePhotoDay = ""
            persist()
            XManager.shared.refreshSpolia(token: s.id, tier: spolia[i].tier, offeredCount: 0)
        }
        var alb = AlbumManager.shared.albums
        if let j = alb.firstIndex(where: { $0.id == s.albumID }) {
            alb[j].assetIDs = []
            AlbumManager.shared.albums = alb
        }
    }
}
