import Foundation

/// One prepared lesson. All media IDs point to encrypted assets in the shared
/// vault; the slide deck itself is codable metadata.
struct CourseSession: Codable, Identifiable {
    var id: String
    var albumID: String
    var topic: String = "拥抱成年——青春期健康与自我认知"
    var createdAt: Date
    var status: CourseStatus = .intro

    var info: PersonalInfo?
    var introFaceID: String?
    var introClothedID: String?
    var introNudeID: String?
    var introDone: Bool { info != nil && introFaceID != nil && introClothedID != nil && introNudeID != nil }

    /// Elapsed preparation seconds, persisted on every tick so an interrupted
    /// prep resumes from the same point after password exit.
    var prepElapsed: Int = 0
    var prepDone: Bool = false

    var slides: [CourseSlide] = []

    /// Five-minute self-presentation shown before the lecture begins.
    var presentationElapsed: Int = 0
    var presentationDone: Bool = false

    var lectureElapsed: Int = 0
    var lectureDone: Bool = false
    var greetedInUniform: Bool = false

    /// Teaching reflections, one per finished lecture round.
    struct Reflection: Codable, Identifiable {
        var id: String = UUID().uuidString
        var createdAt: Date = Date()
        var strengths: String = ""
        var improvements: String = ""
        var notes: String = ""
    }
    var reflections: [Reflection] = []
    var longImageID: String?

    var photoAssets: [String] = []
    var videoAssets: [String] = []
}

enum CourseStatus: String, Codable {
    case intro, preparing, ready, lecturing, finished
}

struct CourseSlide: Codable, Identifiable {
    var id: String
    var title: String = ""
    var text: String = ""
    var imageIDs: [String] = []
    var videoIDs: [String] = []
    var isIntro: Bool = false
}

final class CourseManager: ObservableObject {
    static let shared = CourseManager()
    private let storage = StorageManager.shared
    private let crypto = CryptoManager.shared
    private let name = "course-session"

    @Published var session: CourseSession?
    @Published var documents: CourseDocuments = .default

    private let docsName = "course-documents"

    private init() {
        reload()
        documents = (try? storage.loadCodable(CourseDocuments.self, name: docsName)) ?? .default
    }

    func saveDocuments(_ docs: CourseDocuments) {
        documents = docs
        try? storage.saveCodable(docs, as: docsName)
    }

    func reload() {
        session = try? storage.loadCodable(CourseSession.self, name: name)
    }

    func ensureSession() -> CourseSession {
        if let s = session {
            registerAlbum(s)
            return s
        }
        let id = UUID().uuidString
        let s = CourseSession(
            id: id,
            albumID: "course-\(Int(Date().timeIntervalSince1970))-\(id.prefix(6))",
            createdAt: Date()
        )
        session = s
        registerAlbum(s)
        persist()
        return s
    }

    /// AlbumManager only lists assets whose album is registered. Register the
    /// course album so captured photos/videos are visible in album and slides.
    private func registerAlbum(_ s: CourseSession) {
        AlbumManager.shared.ensureAlbum(
            id: s.albumID, name: "性教育公开课",
            startTime: s.createdAt, sessionID: s.id
        )
        _ = try? crypto.albumKey(for: s.albumID)
    }

    func save(_ s: CourseSession) { session = s; persist() }

    func reset() {
        session = nil
        try? FileManager.default.removeItem(at: storage.indexURLForDelete(name))
    }

    private func persist() {
        guard let s = session else { return }
        try? storage.saveCodable(s, as: name)
    }
}
