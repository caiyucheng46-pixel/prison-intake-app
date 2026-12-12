import Foundation

/// All textual documents used by the prison intake flow. The management
/// console can edit every field; edits persist in the sandbox and are written
/// back to the bundled source file by the laptop receiver, so a rebuilt IPA
/// carries the latest edits.
struct PrisonDocuments: Codable {
    var version: Int = 1
    var updatedAt: Date = Date()

    /// Prison rules shown and read aloud before the intake begins.
    var rules: [String] = []
    /// Scripted guidance lines, keyed by stage id.
    var stages: [String: [String]] = [:]
    /// Defense (答辩) prompts — read aloud one by one, no free speech required.
    var defensePrompts: [String] = []
    /// Personal-item registration form rows.
    var inventoryFields: [String] = []
    /// Final notice shown when the procedure completes.
    var completionNotice: String = ""
    /// Certificate header/footer text used by the management console.
    var certificateTitle: String = ""
    var certificateFooter: String = ""
}
