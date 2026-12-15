import Foundation

/// A completed pilgrimage certificate. Only finished rounds are archived —
/// mirroring the exam app's "only signed reports are kept" model.
struct CultCertificate: Codable, Identifiable {
    var id: String
    var albumID: String
    var completedAt: Date
    var info: PersonalInfo
    var faceID: String
    var nudeSocksID: String     // full-body, nude above socks (socks kept on)
    /// Player-selected images (n, unlimited). The two mandatory shots above
    /// are always included and cannot be removed.
    var extraAssetIDs: [String] = []
    var longImageID: String?
}

/// One in-progress or finished pilgrimage. Intermediate state is never saved
/// as a certificate; only CultCertificate is archived on completion.
struct CultRound: Codable, Identifiable {
    var id: String
    var albumID: String
    var startedAt: Date
    var info: PersonalInfo?
    var faceID: String?
    var nudeSocksID: String?
    var stageIndex: Int = 0
    var completed: Bool = false
}

final class CultManager: ObservableObject {
    static let shared = CultManager()
    private let storage = StorageManager.shared
    private let crypto = CryptoManager.shared
    private let roundName = "cult-round"
    private let certsName = "cult-certificates"

    @Published var round: CultRound?
    @Published var certificates: [CultCertificate] = []
    @Published var documents: CultDocuments = CultDocuments.load(storage: StorageManager.shared)

    private let docsName = "cult-documents"

    private init() {
        round = try? storage.loadCodable(CultRound.self, name: roundName)
        certificates = (try? storage.loadCodable([CultCertificate].self, name: certsName)) ?? []
        documents = CultDocuments.load(storage: storage)
    }

    func saveDocuments(_ d: CultDocuments) {
        documents = d
        try? storage.saveCodable(d, as: docsName)
    }

    func ensureRound() -> CultRound {
        if let r = round {
            ensureAlbum(r)
            return r
        }
        let id = UUID().uuidString
        let r = CultRound(
            id: id,
            albumID: "cult-\(Int(Date().timeIntervalSince1970))-\(id.prefix(6))",
            startedAt: Date()
        )
        round = r
        ensureAlbum(r)
        persistRound()
        return r
    }

    private func ensureAlbum(_ r: CultRound) {
        AlbumManager.shared.ensureAlbum(
            id: r.albumID, name: "天体教参拜 \(r.startedAt.formatted(date: .abbreviated, time: .shortened))",
            startTime: r.startedAt, sessionID: r.id, owner: .cult
        )
        _ = try? crypto.albumKey(for: r.albumID)
    }

    func saveRound(_ r: CultRound) { round = r; persistRound() }

    private func persistRound() {
        guard let r = round else { return }
        try? storage.saveCodable(r, as: roundName)
    }

    /// Archive only a completed pilgrimage. The round is cleared so the next
    /// visit starts fresh; history keeps only certificates.
    func archive(info: PersonalInfo, faceID: String, nudeSocksID: String) -> CultCertificate {
        let r = ensureRound()
        let cert = CultCertificate(
            id: UUID().uuidString, albumID: r.albumID, completedAt: Date(),
            info: info, faceID: faceID, nudeSocksID: nudeSocksID, longImageID: nil
        )
        certificates.insert(cert, at: 0)
        try? storage.saveCodable(certificates, as: certsName)
        round = nil
        try? FileManager.default.removeItem(at: storage.indexURLForDelete(roundName))
        return cert
    }

    func updateCertificate(_ cert: CultCertificate) {
        guard let i = certificates.firstIndex(where: { $0.id == cert.id }) else { return }
        certificates[i] = cert
        try? storage.saveCodable(certificates, as: certsName)
    }
}
