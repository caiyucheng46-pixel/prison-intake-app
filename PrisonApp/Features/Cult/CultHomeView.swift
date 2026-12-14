import SwiftUI

/// Celestial Church home. Pure guidance; no camera except the initial
/// certificate photo. Management keeps only documents and completed records.
struct CultHomeView: View {
    @Environment(\.moduleExit) private var exit
    @StateObject private var cult = CultManager.shared
    @State private var showPilgrimage = false
    @State private var showManagement = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 22) {
                        HStack {
                            Button { exit() } label: {
                                HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("桌面") }
                                    .foregroundColor(Theme.accent)
                            }
                            Spacer()
                        }
                        VStack(spacing: 8) {
                            Image(systemName: "moon.stars.fill").font(.system(size: 60)).foregroundColor(Theme.accent)
                            Text("天体教").font(.largeTitle.bold()).foregroundColor(Theme.text)
                            Text("Ordo Caelestis").font(.caption).foregroundColor(Theme.text2)
                        }
                        Button { showPilgrimage = true } label: {
                            VStack(spacing: 8) {
                                Image(systemName: "figure.walk").font(.title)
                                Text("开始参拜").font(.headline)
                                Text("净土 → 祠堂 → 还愿长廊 → 圣殿")
                                    .font(.caption).foregroundColor(Theme.text2)
                            }
                            .frame(maxWidth: .infinity, minHeight: 120)
                        }.primaryButton()
                        Button { showManagement = true } label: {
                            Label("管理（文档 · 历史证书）", systemImage: "doc.text.magnifyingglass")
                                .foregroundColor(Theme.accent)
                        }
                    }
                    .padding(24)
                }
            }
            .fullScreenCover(isPresented: $showPilgrimage) { CultPilgrimageView(onExit: { showPilgrimage = false }) }
            .fullScreenCover(isPresented: $showManagement) { CultManagementView(onExit: { showManagement = false }) }
        }
    }
}
