import SwiftUI

/// 星寰娱乐 Stellaris Entertainment — 五个入口。纯模拟成人游戏。
struct AgencyHomeView: View {
    @Environment(\.moduleExit) private var exit
    @StateObject private var ag = AgencyManager.shared
    @State private var current: AgencyEntry? = nil
    @State private var showProfile = false

    private let entries = [
        AgencyEntry(index: 0, title: "才艺区", sub: "穿衣服 · 极低报酬", icon: "sparkles"),
        AgencyEntry(index: 1, title: "私密区", sub: "滚动订单 · 抢单", icon: "bolt.shield"),
        AgencyEntry(index: 2, title: "余额", sub: "模拟 USDT 报酬", icon: "dollarsign.circle.fill"),
        AgencyEntry(index: 3, title: "管理端", sub: "相册 · 文档 · 艺名", icon: "doc.text.magnifyingglass"),
        AgencyEntry(index: 4, title: "个人中心", sub: "艺名主页 · 认证展示", icon: "person.crop.circle.fill"),
        AgencyEntry(index: 5, title: "公开发行区", sub: "无偿创作 · 按套发行", icon: "rectangle.on.rectangle.angled.fill"),
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 20) {
                        HStack {
                            Button { exit() } label: {
                                HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("桌面") }
                                    .foregroundColor(Theme.accent)
                            }
                            Spacer()
                        }
                        VStack(spacing: 6) {
                            Image(systemName: "sparkles.rectangle.stack.fill").font(.system(size: 56)).foregroundColor(Theme.danger)
                            Text("星寰娱乐").font(.largeTitle.bold()).foregroundColor(Theme.text)
                            Text(ag.displayName).font(.subheadline).foregroundColor(Theme.accent)
                            Text("STELLARIS ENTERTAINMENT · 纯模拟 · 仅限成人").font(.caption).foregroundColor(Theme.text2)
                        }
                        HStack {
                            Image(systemName: "dollarsign.circle.fill").foregroundColor(Theme.success)
                            Text("余额").font(.caption).foregroundColor(Theme.text2)
                            Spacer()
                            Text(String(format: "%.0f USDT", ag.balance)).font(.title3.bold()).foregroundColor(Theme.success)
                        }
                        .padding(14).background(Theme.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                        ForEach(entries) { e in
                            Button {
                                if e.index == 4 { showProfile = true } else { current = e }
                            } label: {
                                HStack(spacing: 14) {
                                    Image(systemName: e.icon).font(.title2).foregroundColor(Theme.accent)
                                        .frame(width: 44)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(e.title).font(.headline).foregroundColor(Theme.text)
                                        Text(e.sub).font(.caption).foregroundColor(Theme.text2)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundColor(Theme.text2)
                                }
                                .padding(16).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }.padding(24)
                }
            }
            .navigationTitle("")
            .navigationBarHidden(true)
            .fullScreenCover(item: $current) { entry in
                AgencyEntryView(index: entry.index, onClose: { current = nil })
                    .environment(\.openProfile) { current = nil; showProfile = true }
            }
            .fullScreenCover(isPresented: $showProfile) {
                NavigationStack {
                    AgencyProfileView()
                        .navigationTitle("个人中心")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .navigationBarTrailing) {
                                Button("关闭") { showProfile = false }
                            }
                        }
                }
            }
        }
    }
}

/// Environment hook so any module (e.g. 抢单页头像) can open 个人中心.
struct OpenProfileKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}
extension EnvironmentValues {
    var openProfile: () -> Void {
        get { self[OpenProfileKey.self] }
        set { self[OpenProfileKey.self] = newValue }
    }
}

struct AgencyEntry: Identifiable {
    let index: Int
    let title: String
    let sub: String
    let icon: String
    var id: Int { index }
}

struct AgencyEntryView: View {
    let index: Int
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                switch index {
                case 0: AgencyTalentView()
                case 1: AgencyPrivateView()
                case 2: AgencyBalanceView()
                case 5: AgencyPublishView()
                default: AgencyManagementView()
                }
            }
            .navigationTitle(["才艺区", "私密区", "余额明细", "管理端", "", "公开发行区"][index])
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { onClose() } } }
        }
    }
}
