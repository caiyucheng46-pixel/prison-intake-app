import SwiftUI
import UIKit

enum AppModule: String, CaseIterable, Identifiable {
    case intake, certificate, management, course
    var id: String { rawValue }

    var title: String {
        switch self {
        case .intake: return "服务端"
        case .certificate: return "入狱证明"
        case .management: return "管理端"
        case .course: return "教学"
        }
    }
    var subtitle: String {
        switch self {
        case .intake: return "入监流程 · 全程语音引导"
        case .certificate: return "查看与导出已签发的入狱证明"
        case .management: return "影像核验 · 证明签发 · 文档配置"
        case .course: return "备课 · 上课 · 管理（青春期健康教育）"
        }
    }
    var icon: String {
        switch self {
        case .intake: return "door.left.hand.open"
        case .certificate: return "doc.text.fill"
        case .management: return "building.2.fill"
        case .course: return "book.closed.fill"
        }
    }
    var gradient: [Color] {
        switch self {
        case .intake: return [Theme.accent, Theme.accent2]
        case .certificate: return [Theme.accent2, Theme.danger]
        case .management: return [Theme.success, Theme.accent]
        case .course: return [Theme.accent, Theme.success]
        }
    }
    var needsExitAuth: Bool { self == .intake || self == .certificate || self == .course }
}

enum AppPhase {
    case animation, entryGate, launcher, module
}

struct RootView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var albums: AlbumManager
    @State private var phase: AppPhase = .animation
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
                LauncherView(open: { module in active = module; phase = .module })
            case .module:
                if let module = active {
                    ModuleContainer(module: module, onExit: { requestExit(module) })
                        .environment(\.moduleExit) { requestExit(module) }
                }
            }
        }
        .fullScreenCover(isPresented: $showExitGate) {
            ExitGateView(
                onVerified: { GuidanceManager.shared.stop(); showExitGate = false; active = nil; phase = .launcher; pendingExit = nil },
                onCancel: { showExitGate = false; pendingExit = nil }
            )
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            GuidanceManager.shared.stop()
            if phase != .animation { phase = .entryGate }
        }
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

// MARK: - Launcher (four independent entries)

struct LauncherView: View {
    let open: (AppModule) -> Void
    @State private var guided = UIAccessibility.isGuidedAccessEnabled

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("GSex").font(.largeTitle.bold()).foregroundColor(Theme.text)
                        Text("请选择要进入的模块").font(.subheadline).foregroundColor(Theme.text2)
                    }
                    .padding(.top, 24)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                        ForEach(AppModule.allCases) { m in
                            Button { open(m) } label: { ModuleCard(module: m) }
                                .accessibilityLabel("进入\(m.title)")
                        }
                    }


                    VStack(alignment: .leading, spacing: 8) {
                        Label("全部影像 AES-256-GCM 加密，仅存本机", systemImage: "lock.shield.fill")
                        Label("入监检查与报告模块退出需验证密钥或生物识别", systemImage: "hand.raised.fill")
                        if guided { Label("引导式访问已开启", systemImage: "hand.tap.fill") }
                    }
                    .font(.caption).foregroundColor(Theme.text2)
                    .padding(14).cardBackground()

                    Spacer(minLength: 20)
                }
                .padding(20)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.guidedAccessStatusDidChangeNotification)) { _ in
            guided = UIAccessibility.isGuidedAccessEnabled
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
            case .course: CourseHomeView()
            }
        }
    }
}
