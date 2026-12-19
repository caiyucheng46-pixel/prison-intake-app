import SwiftUI
import UIKit

enum AppModule: String, CaseIterable, Identifiable {
    case intake, certificate, management
    var id: String { rawValue }

    var title: String {
        switch self {
        case .intake: return "服务端"
        case .certificate: return "入狱证明"
        case .management: return "管理端"
        }
    }
    var subtitle: String {
        switch self {
        case .intake: return "入监流程 · 全程语音引导"
        case .certificate: return "查看与导出已签发的入狱证明"
        case .management: return "影像核验 · 证明签发 · 文档配置"
        }
    }
    var icon: String {
        switch self {
        case .intake: return "door.left.hand.open"
        case .certificate: return "doc.text.fill"
        case .management: return "building.2.fill"
        }
    }
    var gradient: [Color] {
        switch self {
        case .intake: return [Theme.accent, Theme.accent2]
        case .certificate: return [Theme.accent2, Theme.danger]
        case .management: return [Theme.success, Theme.accent]
        }
    }
    var needsExitAuth: Bool { self == .intake || self == .certificate }
}


/// Top-level apps shown as icons on the home desktop. Each opens its own
/// module grid, mirroring a real app launcher.
enum AppGroup: String, CaseIterable, Identifiable {
    case prison, course, cult, agency, x
    var id: String { rawValue }
    var title: String {
        switch self {
        case .prison: return "监狱"
        case .course: return "公开课"
        case .cult: return "天体教"
        case .agency: return "星寰娱乐"
        case .x: return "X"
        }
    }
    var subtitle: String {
        switch self {
        case .prison: return "入监流程 · 证明 · 管理"
        case .course: return "备课 · 上课 · 管理"
        case .cult: return "圣地参拜 · 牌位 · 经书"
        case .agency: return "才艺 · 私密接单 · 报酬 · 管理"
        case .x: return "互动式相册 · 推特信息流"
        }
    }
    var icon: String {
        switch self {
        case .prison: return "building.2.fill"
        case .course: return "book.closed.fill"
        case .cult: return "moon.stars.fill"
        case .agency: return "sparkles.rectangle.stack.fill"
        case .x: return "x.circle.fill"
        }
    }
    var gradient: [Color] {
        switch self {
        case .prison: return [Theme.accent, Theme.accent2]
        case .course: return [Theme.accent, Theme.success]
        case .cult: return [Theme.accent2, Theme.danger]
        case .agency: return [Theme.danger, Theme.accent]
        case .x: return [.black, Theme.accent2]
        }
    }
    /// Modules shown inside this app. Course has its own dedicated home.
    var modules: [AppModule] {
        switch self {
        case .prison: return [.intake, .certificate, .management]
        case .course: return []
        case .cult: return []
        case .agency: return []
        case .x: return []
        }
    }
}

enum AppPhase {
    case animation, entryGate, launcher, appDesktop, module
}

struct RootView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var albums: AlbumManager
    @State private var phase: AppPhase = .animation
    @State private var activeGroup: AppGroup?
    @State private var active: AppModule?
    @State private var pendingExit: AppModule?
    @State private var showExitGate = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            switch phase {
            case .animation:
                LaunchAnimationView { withAnimation { phase = .entryGate } }
            case .entryGate:
                AppEntryGateView { withAnimation { phase = .launcher } }
            case .launcher:
                LauncherView(openGroup: { g in
                    activeGroup = g
                    if g == .prison { phase = .appDesktop } else { phase = .module }
                })
            case .appDesktop:
                if let g = activeGroup {
                    AppDesktopView(group: g, open: { module in active = module; phase = .module }, onBack: {
                        GuidanceManager.shared.stop(); activeGroup = nil; phase = .launcher
                    })
                }
            case .module:
                if activeGroup == .agency {
                    AgencyHomeView()
                        .environment(\.moduleExit) { leaveModule() }
                } else if activeGroup == .x {
                    XHomeView()
                        .environment(\.moduleExit) { leaveModule() }
                } else if activeGroup == .cult {
                    CultHomeView()
                        .environment(\.moduleExit) { leaveModule() }
                } else if activeGroup == .course {
                    CourseHomeView()
                        .environment(\.moduleExit) { leaveModule() }
                } else if let module = active {
                    ModuleContainer(module: module, onExit: { requestExit(module) })
                        .environment(\.moduleExit) { requestExit(module) }
                }
            }
        }
        .fullScreenCover(isPresented: $showExitGate) {
            ExitGateView(
                onVerified: {
                    GuidanceManager.shared.stop()
                    showExitGate = false
                    active = nil
                    phase = (activeGroup != .prison) ? .launcher : .appDesktop
                    if activeGroup != .prison { activeGroup = nil }
                    pendingExit = nil
                },
                onCancel: { showExitGate = false; pendingExit = nil }
            )
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            GuidanceManager.shared.stop()
            if phase != .animation { phase = .entryGate }
        }
    }

    private func leaveModule() {
        GuidanceManager.shared.stop()
        active = nil
        activeGroup = nil
        phase = .launcher
    }

    private func requestExit(_ module: AppModule) {
        // Never let narration continue after the user leaves a module.
        GuidanceManager.shared.stop()
        if module.needsExitAuth {
            pendingExit = module
            showExitGate = true
        } else {
            active = nil
            phase = .launcher
        }
    }
}

// MARK: - Home desktop: top-level apps (same level)

struct LauncherView: View {
    let openGroup: (AppGroup) -> Void
    @State private var guided = UIAccessibility.isGuidedAccessEnabled

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("GSex").font(.largeTitle.bold()).foregroundColor(Theme.text)
                        Text("选择一个应用").font(.subheadline).foregroundColor(Theme.text2)
                    }
                    .padding(.top, 30)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 20), GridItem(.flexible(), spacing: 20)], spacing: 20) {
                        ForEach(AppGroup.allCases) { g in
                            Button { openGroup(g) } label: { AppIconCard(group: g) }
                                .accessibilityLabel("打开\(g.title)")
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Label("全部影像 AES-256-GCM 加密，仅存本机", systemImage: "lock.shield.fill")
                        if guided { Label("引导式访问已开启", systemImage: "hand.tap.fill") }
                    }
                    .font(.caption).foregroundColor(Theme.text2)
                    .padding(14).cardBackground()

                    Spacer(minLength: 20)
                }
                .padding(24)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.guidedAccessStatusDidChangeNotification)) { _ in
            guided = UIAccessibility.isGuidedAccessEnabled
        }
    }
}

struct AppIconCard: View {
    let group: AppGroup
    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 26)
                    .fill(LinearGradient(colors: group.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 92, height: 92)
                    .shadow(color: group.gradient[0].opacity(0.35), radius: 18)
                Image(systemName: group.icon).font(.system(size: 42, weight: .semibold)).foregroundColor(.white)
            }
            Text(group.title).font(.headline).foregroundColor(Theme.text)
            Text(group.subtitle).font(.caption).foregroundColor(Theme.text2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 210)
        .padding(16).background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.surface2, lineWidth: 1))
    }
}

/// Inside an app: its own module grid (prison), like opening an app's home.
struct AppDesktopView: View {
    let group: AppGroup
    let open: (AppModule) -> Void
    let onBack: () -> Void

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Button(action: onBack) {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                Text("桌面")
                            }.foregroundColor(Theme.accent)
                        }
                        Spacer()
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(group.title).font(.largeTitle.bold()).foregroundColor(Theme.text)
                        Text("请选择功能").font(.subheadline).foregroundColor(Theme.text2)
                    }

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                        ForEach(group.modules) { m in
                            Button { open(m) } label: { ModuleCard(module: m) }
                                .accessibilityLabel("进入\(m.title)")
                        }
                    }
                    Spacer(minLength: 20)
                }
                .padding(20)
            }
        }
    }
}

struct ModuleCard: View {
    let module: AppModule
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(colors: module.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 52, height: 52)
                Image(systemName: module.icon).font(.title2).foregroundColor(.white)
            }
            Text(module.title).font(.headline).foregroundColor(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(module.subtitle).font(.caption).foregroundColor(Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                Image(systemName: module.needsExitAuth ? "lock.fill" : "lock.open.fill")
                Text(module.needsExitAuth ? "退出需验证" : "自由进出")
            }
            .font(.caption2).foregroundColor(module.needsExitAuth ? Theme.accent2 : Theme.text2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 168, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.surface2, lineWidth: 1))
    }
}

struct ModuleContainer: View {
    let module: AppModule
    let onExit: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                ModuleExitButton()
                Spacer()
                if module.needsExitAuth {
                    Label("退出需验证", systemImage: "lock.fill")
                        .font(.caption2).foregroundColor(Theme.text2)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Theme.surface.opacity(0.6))

            switch module {
            case .intake: IntakeCoordinatorView()
            case .management: DoctorHomeView()
            case .certificate: ReportBrowserView()
            }
        }
    }
}
