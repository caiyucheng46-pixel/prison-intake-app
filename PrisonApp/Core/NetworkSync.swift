import Foundation

enum SyncError: Error {
    case noEndpoint
    case invalidResponse
    case serverError(Int)
}

/// Backs up doctor-side configuration and report metadata to the operator's
/// laptop. STRICT RULE: no media bytes, no thumbnails, no decryption keys and
/// no wrapped keys ever leave the device. Only config steps, counts, IDs and
/// free-text findings are transmitted. Even the album keys are excluded, so
/// the laptop can never decrypt any image even if it wanted to.
final class NetworkSync: ObservableObject {

    static let shared = NetworkSync()
    private let albums = AlbumManager.shared

    @Published var isSyncing = false
    @Published var lastSync: Date?
    @Published var lastError: String?

    private let endpointKey = "sync.endpoint"
    private let deviceKey = "sync.deviceID"

    var endpoint: String {
        get { UserDefaults.standard.string(forKey: endpointKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: endpointKey) }
    }

    var deviceID: String {
        if let id = UserDefaults.standard.string(forKey: deviceKey) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: deviceKey)
        return id
    }

    /// Deliberately sanitised: drop every media reference and all key material.
    /// We rebuild lightweight copies with only IDs/text, never the raw models
    /// that could later gain a Data field.
    private struct SanitizedAsset: Codable {
        let id: String
        let kind: String
        let checkItemID: String?
        let duration: TimeInterval?
        let createdAt: Date
        // NOTE: encryptedFileName / thumbFileName intentionally omitted.
    }

    private struct SanitizedAlbum: Codable {
        let id: String
        let name: String
        let startTime: Date
        let sessionCount: Int
        let assetCount: Int
        let reportCount: Int
        let assets: [SanitizedAsset]
    }

    private struct SanitizedSession: Codable {
        let id: String
        let albumID: String
        let startTime: Date
        let status: String
        let selectedItemIDs: [String]
        let doctorConfirmed: Bool
        let hasConsent: Bool
        let hasFacePhoto: Bool
        let hasDressedVideo: Bool
        let hasVerificationVideo: Bool
        // NOTE: personal identity strings (name/id/phone) intentionally omitted.
    }

    private struct SanitizedReportEntry: Codable {
        let checkItemID: String
        let itemName: String
        let findings: String
        let recommendation: String
        let frameCount: Int
    }

    private struct SanitizedReport: Codable {
        let id: String
        let albumID: String
        let createdAt: Date
        let author: String
        let summary: String
        let entries: [SanitizedReportEntry]
        let hasLongImage: Bool
        let shortImageCount: Int
    }

    private struct SanitizedPacket: Codable {
        let deviceID: String
        let sentAt: Date
        let config: SystemConfig?   // text steps / instructions only
        let documents: PrisonDocuments? // all editable prison documents
        let courseDocuments: CourseDocuments? // editable sex-ed course documents
        let cultDocuments: CultDocuments? // editable Celestial Church documents
        let albums: [SanitizedAlbum]
        let sessions: [SanitizedSession]
        let reports: [SanitizedReport]
    }

    func sync() async throws {
        guard !endpoint.isEmpty, let url = URL(string: endpoint) else { throw SyncError.noEndpoint }
        await MainActor.run { isSyncing = true }
        defer { Task { @MainActor in self.isSyncing = false } }

        let sanitized = SanitizedPacket(
            deviceID: deviceID,
            sentAt: Date(),
            config: albums.config,
            documents: albums.documents,
            courseDocuments: CourseManager.shared.documents,
            cultDocuments: CultDocuments.load(storage: StorageManager.shared),
            albums: albums.albums.map { a in
                SanitizedAlbum(
                    id: a.id, name: a.name, startTime: a.startTime,
                    sessionCount: a.sessionIDs.count,
                    assetCount: a.assetIDs.count,
                    reportCount: a.reportIDs.count,
                    assets: albums.assets(in: a.id).map { x in
                        SanitizedAsset(
                            id: x.id, kind: x.kind.rawValue,
                            checkItemID: x.checkItemID, duration: x.duration,
                            createdAt: x.createdAt
                        )
                    }
                )
            },
            sessions: Array(albums.sessions.values).map { s in
                SanitizedSession(
                    id: s.id, albumID: s.albumID, startTime: s.startTime,
                    status: s.status.rawValue, selectedItemIDs: s.selectedItemIDs,
                    doctorConfirmed: s.doctorConfirmed,
                    hasConsent: s.consentSignedAt != nil,
                    hasFacePhoto: s.personalInfo?.facePhotoID != nil,
                    hasDressedVideo: s.personalInfo?.dressedVideoID != nil,
                    hasVerificationVideo: s.personalInfo?.verificationVideoID != nil
                )
            },
            reports: Array(albums.reports.values).map { r in
                SanitizedReport(
                    id: r.id, albumID: r.albumID, createdAt: r.createdAt,
                    author: r.author, summary: r.summary,
                    entries: r.entries.map { e in
                        SanitizedReportEntry(
                            checkItemID: e.checkItemID, itemName: e.itemName,
                            findings: e.findings, recommendation: e.recommendation,
                            frameCount: e.frameAssetIDs.count
                        )
                    },
                    hasLongImage: r.longImageID != nil,
                    shortImageCount: r.shortImageIDs.count
                )
            }
        )

        // Only one key in the body: the sanitized packet. No wrappedKeys,
        // no key material, no media, no file names.
        let body: [String: Any] = ["packet": try JSONSerialization.jsonObject(
            with: try JSONEncoder().encode(sanitized), options: []
        )]

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw SyncError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw SyncError.serverError(http.statusCode) }
        await MainActor.run {
            lastSync = Date()
            lastError = nil
        }
    }

    func syncQuietly() {
        Task { try? await sync() }
    }
}
