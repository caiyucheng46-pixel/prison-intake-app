import Foundation

/// Doctor edits are written back to the Xcode project as `doctor-config.json`
/// by laptop_receiver.py --project-config. When a fresh IPA is installed on a
/// new device, this bundled copy becomes the baseline so those edits survive
/// reinstalls. The encrypted sandbox copy still takes precedence at runtime.
enum BundledConfig {
    static var load: SystemConfig? {
        guard let url = Bundle.main.url(forResource: "doctor-config", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let cfg = try? JSONDecoder().decode(SystemConfig.self, from: data),
              !cfg.items.isEmpty else { return nil }
        return cfg
    }
}
