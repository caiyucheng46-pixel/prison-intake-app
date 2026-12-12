import Foundation

/// Cross-app bridge port.
///
/// "维兰德公国" (or any companion app) imports medical media here through the
/// iOS system share sheet / Shared Photos, using this App's share extension
/// or a deep link. The port is intentionally narrow and user-confirmed:
///
///   Scheme:   healthtijian://import
///   Query:    source   = wieland | <partner id>
///             album    = <optional existing album id, else new album created>
///             nonce    = <one-time token from the partner app>
///
/// Payload is passed as images in the system share extension, NOT via URL.
/// Nothing is auto-uploaded; import always lands in this app's encrypted vault.
enum BridgePort {
    static let scheme = "healthtijian"
    static let importHost = "import"

    struct ImportRequest: Identifiable, Equatable {
        let id = UUID()
        let source: String
        let albumID: String?
        let nonce: String?
        let receivedAt = Date()
    }

    static func parse(_ url: URL) -> ImportRequest? {
        guard url.scheme?.lowercased() == scheme,
              url.host?.lowercased() == importHost else { return nil }
        let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value = { (name: String) -> String? in q.first { $0.name == name }?.value }
        return ImportRequest(
            source: value("source") ?? "unknown",
            albumID: value("album"),
            nonce: value("nonce")
        )
    }

    /// The JSON manifest a partner App may attach alongside shared photos.
    /// This App reads it only to label the imported album, never to decrypt.
    struct Manifest: Codable {
        var source: String
        var exportID: String
        var createdAt: Date
        var note: String?
        var mediaCount: Int?
    }
}
