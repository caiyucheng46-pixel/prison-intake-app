import Foundation

/// Loads the bundled prison-documents.json written back by the laptop
/// receiver. Used only when the sandbox has no edited copy.
enum BundledDocuments {
    static func load() -> PrisonDocuments? {
        guard let url = Bundle.main.url(forResource: "prison-documents", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let docs = try? JSONDecoder().decode(PrisonDocuments.self, from: data),
              !docs.rules.isEmpty else { return nil }
        return docs
    }
}
