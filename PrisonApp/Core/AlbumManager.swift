import Foundation
import Combine

final class AlbumManager: ObservableObject {

    static let shared = AlbumManager()
    private let storage = StorageManager.shared
    private let crypto = CryptoManager.shared

    @Published var albums: [ExamAlbum] = []
    @Published var sessions: [String: ExamSession] = [:]
    @Published var reports: [String: ExamReport] = [:]
    @Published var config: SystemConfig = .default
    @Published var documents: PrisonDocuments = .default

    private let albumsName = "albums"
    private let sessionsName = "sessions"
    private let reportsName = "reports"
    private let configName = "config"
    private let documentsName = "prison-documents"

    private init() { reload() }

    func reload() {
        albums = (try? storage.loadCodable([ExamAlbum].self, name: albumsName)) ?? []
        let s = (try? storage.loadCodable([String: ExamSession].self, name: sessionsName)) ?? [:]
        sessions = s
        reports = (try? storage.loadCodable([String: ExamReport].self, name: reportsName)) ?? [:]
        let stored = try? storage.loadCodable(SystemConfig.self, name: configName)
        if let stored, !stored.items.isEmpty {
            config = stored
        } else {
            config = BundledConfig.load ?? .default
        }
        let storedDocs = try? storage.loadCodable(PrisonDocuments.self, name: documentsName)
        if let storedDocs, !storedDocs.rules.isEmpty {
            documents = storedDocs
        } else {
            documents = BundledDocuments.load() ?? .default
        }

        for album in albums {
            for sid in album.sessionIDs {
                if s[sid] == nil { sessions[sid] = (try? storage.loadCodable(ExamSession.self, name: "session.\(sid)", albumID: album.id)) }
            }
        }
        for album in albums {
            for rid in album.reportIDs {
                if reports[rid] == nil { reports[rid] = (try? storage.loadCodable(ExamReport.self, name: "report.\(rid)", albumID: album.id)) }
            }
        }
    }

    // MARK: - Create

    @discardableResult
    func createSession(selectedItemIDs: [String]) throws -> ExamSession {
        let now = Date()
        let albumID = "album-\(Int(now.timeIntervalSince1970))-\(UUID().uuidString.prefix(6))"
        _ = try crypto.albumKey(for: albumID)
        let session = ExamSession(
            id: UUID().uuidString,
            albumID: albumID,
            startTime: now,
            status: .itemSelection,
            selectedItemIDs: selectedItemIDs,
            personalInfo: nil,
            consentSignedAt: nil,
            signatureAssetID: nil,
            doctorConfirmed: false,
            reportID: nil
        )
        let album = ExamAlbum(
            id: albumID,
            name: session.displayName,
            startTime: now,
            sessionIDs: [session.id],
            assetIDs: [],
            reportIDs: []
        )
        albums.insert(album, at: 0)
        sessions[session.id] = session
        persist()
        return session
    }

    // MARK: - Update

    func updateSession(_ session: ExamSession) {
        sessions[session.id] = session
        persist()
        guard var album = albums.first(where: { $0.id == session.albumID }) else { return }
        if !album.sessionIDs.contains(session.id) { album.sessionIDs.append(session.id) }
        albums[albums.firstIndex(where: { $0.id == album.id })!] = album
        persist()
    }

    /// Register an album (e.g. the course's own album) so its assets are
    /// visible to assets(in:) and the management views.
    func ensureAlbum(id: String, name: String, startTime: Date, sessionID: String, owner: AlbumOwner = .prison) {
        if let i = albums.firstIndex(where: { $0.id == id }) {
            // Migrate old course albums created before ownership existed.
            if albums[i].owner != owner {
                albums[i].owner = owner
                albums[i].name = name
                persist()
            }
            return
        }
        albums.append(ExamAlbum(
            id: id, name: name, startTime: startTime,
            sessionIDs: [sessionID], assetIDs: [], reportIDs: [], owner: owner
        ))
        persist()
    }

    /// 推断相册归属（用于拍摄时自动注册尚未建立的临时/草稿相册）。
    private func inferredOwner(for albumID: String) -> AlbumOwner {
        if albumID.hasPrefix("agency") { return .agency }
        if albumID.hasPrefix("course") { return .course }
        if albumID.hasPrefix("spolia") { return .spolia }
        if albumID.hasPrefix("cult") { return .cult }
        return .prison
    }

    /// 拍摄落库前确保相册在 roster 中。任何临时草稿相册（发行/才艺创作的
    /// draftAlbumID、义务拍摄、个人图库补拍等）此前没有提前 ensureAlbum，
    /// 导致密文写盘但 assetID 不进任何 album.assetIDs，草稿相册与管理端都
    /// 看不到。这里在写索引时兜底注册，一次性覆盖全部拍摄入口。
    @discardableResult
    func ensureAlbumForWrite(id: String) -> Int {
        if let i = albums.firstIndex(where: { $0.id == id }) { return i }
        albums.append(ExamAlbum(
            id: id,
            name: "临时相册 \(id.suffix(8))",
            startTime: Date(),
            sessionIDs: [], assetIDs: [], reportIDs: [],
            owner: inferredOwner(for: id)
        ))
        // 加密写索引依赖该相册的 key 存在
        _ = try? crypto.albumKey(for: id)
        persist()
        return albums.count - 1
    }

    func addAsset(_ asset: MediaAsset, to albumID: String) {
        let i = ensureAlbumForWrite(id: albumID)
        if !albums[i].assetIDs.contains(asset.id) { albums[i].assetIDs.append(asset.id) }
        persist()
    }

    func removeAsset(id: String, from albumID: String) {
        guard let i = albums.firstIndex(where: { $0.id == albumID }) else { return }
        albums[i].assetIDs.removeAll { $0 == id }
        persist()
    }

    func addReport(_ report: ExamReport) {
        reports[report.id] = report
        guard let i = albums.firstIndex(where: { $0.id == report.albumID }) else { return }
        if !albums[i].reportIDs.contains(report.id) { albums[i].reportIDs.append(report.id) }
        if let s = sessions.values.first(where: { $0.albumID == report.albumID }),
           var updated = sessions[s.id] {
            updated.reportID = report.id
            updated.status = .completed
            sessions[s.id] = updated
        }
        persist()
    }

    func assets(in albumID: String) -> [MediaAsset] {
        guard let album = albums.first(where: { $0.id == albumID }) else { return [] }
        return album.assetIDs.compactMap { id in
            try? storage.loadCodable(MediaAsset.self, name: "asset.\(id)", albumID: albumID)
        }.sorted { $0.createdAt < $1.createdAt }
    }

    func asset(id: String, albumID: String) -> MediaAsset? {
        try? storage.loadCodable(MediaAsset.self, name: "asset.\(id)", albumID: albumID)
    }

    /// 找回历史上"拍了但没进 roster"的影像。
    /// 索引文件用 albumKey 加密、文件名不含 albumID，因此遍历所有已知相册的
    /// key 去试解每个 asset 索引；解出 MediaAsset 后若它的 id 不在任何相册的
    /// assetIDs，就补登到它自己 albumID 对应的相册（临时相册会自动注册）。
    /// 返回补登数量。密文/索引/key 都在，所以历史拍摄可以完整找回。
    @discardableResult
    func recoverOrphanAssets() -> Int {
        let names = storage.allAssetIndexNames()
        guard !names.isEmpty else { return 0 }
        // 用全部曾生成过 key 的 albumID 试解：包含那些相册从未登记过的草稿相册。
        var knownAlbumIDs = Set(albums.map { $0.id })
        knownAlbumIDs.formUnion(KeychainManager.shared.allAlbumKeyIDs())
        // 已登记的 asset id，避免重复扫描
        var registered = Set(albums.flatMap { $0.assetIDs })
        var recovered = 0

        for name in names {
            if registered.contains(name) { continue }
            var found: MediaAsset?
            // 优先用已知相册 key 试解
            for aid in knownAlbumIDs {
                if let a = try? storage.loadCodable(MediaAsset.self, name: "asset.\(name)", albumID: aid),
                   a.id == name {
                    found = a
                    break
                }
            }
            // 兜底：masterKey（极早期用 master 加密的索引）
            if found == nil, let a = try? storage.loadCodable(MediaAsset.self, name: "asset.\(name)") {
                found = a
            }
            guard let asset = found else { continue }
            // 密文文件还在才算可恢复
            guard fmFileExists(storage.mediaURL(for: asset.encryptedFileName)) else { continue }
            let idx = ensureAlbumForWrite(id: asset.albumID)
            if !albums[idx].assetIDs.contains(asset.id) {
                albums[idx].assetIDs.append(asset.id)
                recovered += 1
            }
            registered.insert(asset.id)
        }
        if recovered > 0 { persist() }
        return recovered
    }

    private func fmFileExists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    /// One-call commit: writes the encrypted metadata index AND registers the
    /// id in the album. VideoPipeline already writes the index, so this mainly
    /// guarantees the album roster stays in sync.
    func commitAsset(_ asset: MediaAsset) {
        saveAsset(asset)
        addAsset(asset, to: asset.albumID)
    }

    func saveAsset(_ asset: MediaAsset) {
        // 先确保相册和 key 存在，否则下面的加密索引会写入一个没有 roster 的相册。
        let i = ensureAlbumForWrite(id: asset.albumID)
        try? storage.saveCodable(asset, as: "asset.\(asset.id)", albumID: asset.albumID)
        // Keep the album index in sync: an asset that is saved must be countable.
        if !albums[i].assetIDs.contains(asset.id) {
            albums[i].assetIDs.append(asset.id)
            persist()
        }
    }

    func sessions(in albumID: String) -> [ExamSession] {
        guard let album = albums.first(where: { $0.id == albumID }) else { return [] }
        return album.sessionIDs.compactMap { sessions[$0] }
    }

    // MARK: - Delete: crypto-shred + cascade cancel

    /// Deleting an album from the library destroys its data key first. Every
    /// file becomes unreadable immediately, then files are wiped, then all
    /// references (including any in-progress exam) are removed across tabs.
    func deleteAlbum(id: String) {
        guard let album = albums.first(where: { $0.id == id }) else { return }

        for session in sessions(in: id) {
            var cancelled = session
            cancelled.status = .cancelled
            sessions[session.id] = cancelled
        }

        // 数据级删除：在销毁 key 之前，用该相册 key 试解所有 asset 索引，
        // 把所有属于本相册的影像（含从未登记进 roster 的孤儿）全部擦除，
        // 确保删除后磁盘上不留任何本相册的密文/索引/缩略图。
        var toWipe: [MediaAsset] = assets(in: id)
        var seenIDs = Set(toWipe.map { $0.id })
        for name in storage.allAssetIndexNames() where !seenIDs.contains(name) {
            if let a = try? storage.loadCodable(MediaAsset.self, name: "asset.\(name)", albumID: id),
               a.albumID == id {
                toWipe.append(a)
                seenIDs.insert(name)
            }
        }
        for asset in toWipe {
            storage.secureDelete(asset: asset)
            storage.deleteIndex("asset.\(asset.id)")
        }
        for rid in album.reportIDs {
            reports.removeValue(forKey: rid)
            storage.deleteIndex("report.\(rid)")
        }
        for sid in album.sessionIDs {
            sessions.removeValue(forKey: sid)
            storage.deleteIndex("session.\(sid)")
        }

        // Crypto-shred the album key, wipe any decrypted temp files, then drop
        // the in-memory/merged indexes.
        try? crypto.destroyAlbumKey(id)
        storage.purgeTempDirectory()
        storage.deleteIndex(albumsName)
        storage.deleteIndex(sessionsName)
        storage.deleteIndex(reportsName)
        albums.removeAll { $0.id == id }

        persist()
        NotificationCenter.default.post(name: .albumDeleted, object: id)
    }

    // MARK: - Config (doctor edits)

    func saveConfig(_ config: SystemConfig) {
        self.config = config
        try? storage.saveCodable(config, as: configName)
        NotificationCenter.default.post(name: .configChanged, object: nil)
    }

    func saveDocuments(_ docs: PrisonDocuments) {
        self.documents = docs
        try? storage.saveCodable(docs, as: documentsName)
        NotificationCenter.default.post(name: .documentsChanged, object: nil)
    }

    // MARK: - Persistence

    private func persist() {
        try? storage.saveCodable(albums, as: albumsName)
        try? storage.saveCodable(sessions, as: sessionsName)
        try? storage.saveCodable(reports, as: reportsName)
        for (id, session) in sessions {
            try? storage.saveCodable(session, as: "session.\(id)", albumID: session.albumID)
        }
        for (id, report) in reports {
            try? storage.saveCodable(report, as: "report.\(id)", albumID: report.albumID)
        }
    }
}

extension Notification.Name {
    static let albumDeleted = Notification.Name("albumDeleted")
    static let configChanged = Notification.Name("configChanged")
    static let documentsChanged = Notification.Name("documentsChanged")
    static let examCancelled = Notification.Name("examCancelled")
}
