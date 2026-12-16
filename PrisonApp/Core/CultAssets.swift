import Foundation
import UIKit

/// Bundle resources live under CultImages/ (a folder reference), not at the
/// bundle root. Single source of truth so every view resolves them the same way.
enum CultAssets {
    private static func url(for name: String, ext: String) -> URL? {
        let fm = FileManager.default
        let roots = [Bundle.main.resourceURL, Bundle.main.bundleURL].compactMap { $0 }
        let candidates = roots.flatMap { root in
            [
                root.appendingPathComponent("CultImages/\(name).\(ext)"),
                root.appendingPathComponent("\(name).\(ext)"),
            ]
        }
        return candidates.first { fm.fileExists(atPath: $0.path) }
    }

    static func image(_ name: String) -> UIImage? {
        let clean = name.hasSuffix(".png") ? String(name.dropLast(4)) : name
        guard let u = url(for: clean, ext: "png"),
              let d = try? Data(contentsOf: u) else { return nil }
        return UIImage(data: d)
    }

    static func scripture() -> String {
        guard let u = url(for: "scripture", ext: "txt"),
              let s = try? String(contentsOf: u, encoding: .utf8) else {
            return ""
        }
        return s
    }
}
