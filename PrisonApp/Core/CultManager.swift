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

/// One in-progress pilgrimage. Each unfinished save owns one album, created
/// only when the player explicitly starts a new pilgrimage.
struct CultRound: Codable, Identifiable {
    var id: String
    var albumID: String
    var startedAt: Date
    var info: PersonalInfo?
    var faceID: String?
    var nudeSocksID: String?
    var stageIndex: Int = 0
    var completed: Bool = false
    /// Latest progress label saved alongside the stage, for the resume list.
    var progressTitle: String = "参拜须知"
}

final class CultManager: ObservableObject {
    static let shared = CultManager()
    private let storage = StorageManager.shared
    private let crypto = CryptoManager.shared
    private let roundsName = "cult-rounds"
    private let legacyRoundName = "cult-round"   // pre-migration single save
    private let certsName = "cult-certificates"

    /// All unfinished pilgrimages.
    @Published var rounds: [CultRound] = []
    @Published var certificates: [CultCertificate] = []
    @Published var documents: CultDocuments = CultDocuments.load(storage: StorageManager.shared)

    private let docsName = "cult-documents"

    private init() {
        if let list = try? storage.loadCodable([CultRound].self, name: roundsName) {
            rounds = list
        } else if let legacy = try? storage.loadCodable(CultRound.self, name: legacyRoundName) {
            rounds = [legacy]                       // migrate the old single round
            persistRounds()
            try? FileManager.default.removeItem(at: storage.indexURLForDelete(legacyRoundName))
        }
        certificates = (try? storage.loadCodable([CultCertificate].self, name: certsName)) ?? []
        documents = CultDocuments.load(storage: storage)
    }

    func saveDocuments(_ d: CultDocuments) {
        documents = d
        try? storage.saveCodable(d, as: docsName)
    }

    /// Create a brand-new pilgrimage AND its album. Called only when the
    /// player chooses "new" — never on module entry.
    @discardableResult
    func beginRound() -> CultRound {
        let id = UUID().uuidString
        let r = CultRound(
            id: id,
            albumID: "cult-\(Int(Date().timeIntervalSince1970))-\(id.prefix(6))",
            startedAt: Date(),
            progressTitle: "参拜须知"
        )
        rounds.insert(r, at: 0)
        ensureAlbum(r)
        persistRounds()
        return r
    }

    func round(withID id: String) -> CultRound? { rounds.first { $0.id == id } }

    func albumAssetCount(_ albumID: String) -> Int {
        AlbumManager.shared.assets(in: albumID).count
    }

    private func ensureAlbum(_ r: CultRound) {
        AlbumManager.shared.ensureAlbum(
            id: r.albumID, name: "天体教参拜 \(r.startedAt.formatted(date: .abbreviated, time: .shortened))",
            startTime: r.startedAt, sessionID: r.id, owner: .cult
        )
        _ = try? crypto.albumKey(for: r.albumID)
    }

    /// Persist every stage/identity change into the specific round.
    func saveRound(_ r: CultRound) {
        guard let i = rounds.firstIndex(where: { $0.id == r.id }) else { return }
        rounds[i] = r
        persistRounds()
    }

    private func persistRounds() {
        try? storage.saveCodable(rounds, as: roundsName)
    }

    /// Delete an unfinished pilgrimage and its album together.
    func deleteRound(_ r: CultRound) {
        AlbumManager.shared.deleteAlbum(id: r.albumID)
        rounds.removeAll { $0.id == r.id }
        persistRounds()
    }

    func deleteRound(id: String) {
        guard let r = round(withID: id) else { return }
        deleteRound(r)
    }

    /// Archive only a completed pilgrimage. The round is removed so it no
    /// longer appears as an unfinished save; history keeps only certificates.
    func archive(roundID: String, info: PersonalInfo, faceID: String, nudeSocksID: String) -> CultCertificate? {
        guard let r = round(withID: roundID) else { return nil }
        let cert = CultCertificate(
            id: UUID().uuidString, albumID: r.albumID, completedAt: Date(),
            info: info, faceID: faceID, nudeSocksID: nudeSocksID, longImageID: nil
        )
        certificates.insert(cert, at: 0)
        try? storage.saveCodable(certificates, as: certsName)
        rounds.removeAll { $0.id == r.id }
        persistRounds()
        return cert
    }

    func updateCertificate(_ cert: CultCertificate) {
        guard let i = certificates.firstIndex(where: { $0.id == cert.id }) else { return }
        certificates[i] = cert
        try? storage.saveCodable(certificates, as: certsName)
    }
}
