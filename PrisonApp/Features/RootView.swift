import SwiftUI
import UIKit

enum AppModule: String, CaseIterable, Identifiable {
    case exam, doctor, report, library
    var id: String { rawValue }

    var title: String {
        switch self {
        case .exam: return "体检中心"
        case .doctor: return "医生工作站"
        case .report: return "报告中心"
        case .library: return "影像资料库"
        }
    }
    var subtitle: String {
        switch self {
        case .exam: return "独立引导式体检流程"
        case .doctor: return "检查相册与报告撰写"
        case .report: return "查看与导出体检报告"
        case .library: return "按时间戳归档的全部影像"
        }
    }
    var icon: String {
        switch self {
        case .exam: return "stethoscope"
        case .doctor: return "cross.case.fill"
        case .report: return "doc.text.magnifyingglass"
        case .library: return "photo.stack"
        }
    }
    var gradient: [Color] {
        switch self {
        case .exam: return [Theme.accent, Theme.accent2]
        case .doctor: return [Theme.success, Theme.accent]
        case .report: return [Theme.accent2, Theme.danger]
        case .library: return [Color(UIColor(red: 0.17, green: 0.48, blue: 0.48, alpha: 1)), Theme.accent]
        }
    }
    var needsExitAuth: Bool { self == .exam || self == .report }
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
    @State private var bridgeRequest: BridgePort.ImportRequest?

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            switch phase {
            case .animation:
                LaunchAnimationView { withAnimation { phase = .entryGate } }
            case .entryGate:
                AppEntryGateView { withAnimation { phase = .launcher } }
            case .launcher:
                LauncherView(
                    open: { module in active = module; phase = .module },
                    onBridge: { bridgeRequest = BridgePort.ImportRequest(source: "manual", albumID: nil, nonce: nil) }
                )
            case .module:
                if let module = active {
                    ModuleContainer(module: module, onExit: { requestExit(module) })
                        .environment(\.moduleExit) { requestExit(module) }
                }
            }
        }
        .fullScreenCover(isPresented: $showExitGate) {
            ExitGateView(
                onVerified: { showExitGate = false; active = nil; phase = .launcher; pendingExit = nil },
                onCancel: { showExitGate = false; pendingExit = nil }
            )
        }
        .sheet(item: $bridgeRequest) { req in
            BridgeImportView(request: req) { bridgeRequest = nil }
        }
        .onOpenURL { url in
            if let req = BridgePort.parse(url) { bridgeRequest = req }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            if phase != .animation { phase = .entryGate }
        }
    }

    private func requestExit(_ module: AppModule) {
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
    let onBridge: () -> Void
    @State private var guided = UIAccessibility.isGuidedAccessEnabled

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("健康体检中心").font(.largeTitle.bold()).foregroundColor(Theme.text)
                        Text("请选择要进入的模块").font(.subheadline).foregroundColor(Theme.text2)
                    }
                    .padding(.top, 24)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                        ForEach(AppModule.allCases) { m in
                            Button { open(m) } label: { ModuleCard(module: m) }
                                .accessibilityLabel("进入\(m.title)")
                        }
                    }

                    Button(action: onBridge) {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                                .font(.title2).foregroundColor(Theme.accent2)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("跨应用影像导入").font(.subheadline.bold()).foregroundColor(Theme.text)
                                Text("接收维兰德公国等合作 App 共享的照片（需手动确认）")
                                    .font(.caption).foregroundColor(Theme.text2)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(Theme.text2)
                        }
                        .padding(14).background(Theme.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityLabel("跨应用影像导入")

                    VStack(alignment: .leading, spacing: 8) {
                        Label("全部影像 AES-256-GCM 加密，仅存本机", systemImage: "lock.shield.fill")
                        Label("体检与报告模块退出需验证密钥或生物识别", systemImage: "hand.raised.fill")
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
            case .exam: ExamCoordinatorView()
            case .doctor: DoctorHomeView()
            case .report: ReportBrowserView()
            case .library: LibraryView()
            }
        }
    }
}
