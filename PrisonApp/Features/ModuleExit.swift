import SwiftUI

/// Injected by RootView so each of the four independent modules can offer
/// its own exit control without knowing how authentication is handled.
struct ModuleExitKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var moduleExit: () -> Void {
        get { self[ModuleExitKey.self] }
        set { self[ModuleExitKey.self] = newValue }
    }
}

struct ModuleExitButton: View {
    @Environment(\.moduleExit) private var exit
    var body: some View {
        Button(action: exit) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left")
                Text("退出")
            }
            .foregroundColor(Theme.accent)
        }
        .accessibilityLabel("退出当前模块")
    }
}
