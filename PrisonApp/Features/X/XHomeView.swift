import SwiftUI
import AVKit

/// X 主容器：推特式底部 TabBar（首页 / 搜索 / 通知 / 我）。
struct XHomeView: View {
    @StateObject private var x = XManager.shared
    @StateObject private var ag = AgencyManager.shared
    @Environment(\.moduleExit) private var exit
    @State private var tab = 0
    @State private var showAccountSwitcher = false
    @State private var navigateProfile: XAccount? = nil

    var body: some View {
        Group {
            if x.isLoggedIn {
                mainTabs
            } else {
                XLoginView()
            }
        }
    }

    private var mainTabs: some View {
        NavigationStack {
            ZStack {
                XTheme.bg.ignoresSafeArea()
                TabView(selection: $tab) {
                    XTimelineView(onProfile: { navigateProfile = $0 })
                        .tabItem { Label("首页", systemImage: "house.fill") }.tag(0)
                    XSearchView(onProfile: { navigateProfile = $0 })
                        .tabItem { Label("搜索", systemImage: "magnifyingglass") }.tag(1)
                    XNotificationsView()
                        .tabItem { Label("通知", systemImage: "bell.fill") }.tag(2)
                    XProfileView(account: x.current ?? XAccount(id: "", handle: "", displayName: "未登录"),
                                 onProfile: { navigateProfile = $0 })
                        .tabItem { Label("我", systemImage: "person.fill") }.tag(3)
                }
                .accentColor(XTheme.blue)
            }
            .navigationTitle("X")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: exit) {
                        Image(systemName: "chevron.left").foregroundColor(XTheme.text)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showAccountSwitcher = true } label: {
                        if let a = x.current { XAvatar(account: a, size: 30) }
                        else { Image(systemName: "person.crop.circle").foregroundColor(XTheme.text) }
                    }.accessibilityLabel("切换账号")
                }
            }
            .sheet(isPresented: $showAccountSwitcher) { XAccountSwitcherView() }
            .navigationDestination(item: $navigateProfile) { account in
                XProfileView(account: account, onProfile: { navigateProfile = $0 })
            }
        }
    }
}

/// 信息流：作品来自星寰娱乐公开发行区，作者为官方账号。
struct XTimelineView: View {
    @StateObject private var ag = AgencyManager.shared
    @StateObject private var x = XManager.shared
    let onProfile: (XAccount) -> Void

    var body: some View {
        ScrollView {
            // 推特式「正在关注」头部：列出已关注的博主头像
            let followed = x.followingAccounts
            if !followed.isEmpty {
                HStack(spacing: 10) {
                    ForEach(followed.prefix(6)) { a in
                        XAvatar(account: a, size: 32, onTap: { onProfile(a) })
                    }
                    Text("正在关注").font(.headline).foregroundColor(XTheme.text)
                    Spacer()
                }.padding(.horizontal, 16).padding(.top, 8)
            }
            Divider().background(XTheme.border)
            LazyVStack(spacing: 0) {
                ForEach(x.feedItems()) { item in
                    switch item {
                    case .agency(let set):
                        XTweetCard(set: set, onProfile: onProfile)
                    case .spolia(let post):
                        XSpoliaTweetCard(post: post, onProfile: onProfile)
                    case .cultPost(let post):
                        XCultPostCard(post: post, onProfile: onProfile)
                    }
                    Divider().background(XTheme.border)
                }
                if x.feedItems().isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "person.badge.plus").font(.system(size: 40)).foregroundColor(XTheme.text2)
                        Text("关注博主后，这里会显示 TA 发布的动态").foregroundColor(XTheme.text2)
                        Text("去「搜索」找到星寰娱乐或天体教圣地，点关注即可。")
                            .font(.caption).foregroundColor(XTheme.text2).multilineTextAlignment(.center)
                    }.padding(40)
                }
            }
        }
        .background(XTheme.bg)
        .onAppear {
            x.ensureOfficialFresh()
            x.syncSpoliaFromRegistry()
        }
    }
}

/// 单条推文卡片：推特式排版与互动栏。
struct XTweetCard: View {
    @StateObject private var ag = AgencyManager.shared
    @StateObject private var x = XManager.shared
    let set: AgencyPublishSet
    let onProfile: (XAccount) -> Void
    @State private var showMedia = false
    @State private var showPaywall = false
    @State private var showShare = false
    @State private var showComments = false

    private var author: XAccount? { x.official }
    private var assets: [MediaAsset] { ag.publishAssets(set) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                if let a = author { XAvatar(account: a, size: 42, onTap: { onProfile(a) }) }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if let a = author {
                            Text(a.displayName).font(.subheadline.bold()).foregroundColor(XTheme.text)
                                .onTapGesture { onProfile(a) }
                            if a.isOfficial {
                                Image(systemName: "checkmark.seal.fill").foregroundColor(XTheme.blue).font(.caption)
                            }
                            Text("@\(a.handle)").font(.subheadline).foregroundColor(XTheme.text2)
                                .onTapGesture { onProfile(a) }
                        }
                        Text("·").foregroundColor(XTheme.text2)
                        Text(set.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.subheadline).foregroundColor(XTheme.text2)
                    }
                    // 正文：标题 + 选填介绍
                    Text(set.title).font(.body).foregroundColor(XTheme.text)
                    if !set.intro.isEmpty {
                        Text(set.intro).font(.body).foregroundColor(XTheme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // 媒体网格（付费未买断则打码）
            if !assets.isEmpty {
                ZStack {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 2), GridItem(.flexible(), spacing: 2)], spacing: 2) {
                        ForEach(assets) { asset in XMediaThumb(asset: asset) }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(XTheme.border, lineWidth: 1))
                    if set.isPaid && !x.canView(set: set) {
                        VStack(spacing: 8) {
                            Image(systemName: "lock.circle.fill").font(.system(size: 36)).foregroundColor(.white)
                            Text("付费作品 · \(String(format: "%.0f", set.price)) USDT")
                                .font(.caption.bold()).foregroundColor(.white)
                            Text("买断后永久解锁").font(.caption2).foregroundColor(.white.opacity(0.85))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 30)
                        .background(Color.black.opacity(0.72))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .onTapGesture { showPaywall = true }
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { if x.canView(set: set) { showMedia = true } }
            }

            // 互动栏
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Button { showComments = true } label: {
                    Label("\(XCount(x.comments(for: set.id).count))", systemImage: "bubble.left")
                        .foregroundColor(XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { showShare = true } label: {
                    Label("\(XCount(set.likes / 3))", systemImage: "arrow.2.squarepath")
                        .foregroundColor(XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { x.toggleLike(set.id) } label: {
                    Label("\(XCount(set.likes + (x.isLiked(set.id) ? 1 : 0)))",
                          systemImage: x.isLiked(set.id) ? "heart.fill" : "heart")
                        .foregroundColor(x.isLiked(set.id) ? XTheme.red : XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { } label: {
                    Label("\(XCount(set.likes * 7 + 12))", systemImage: "chart.bar.xaxis")
                        .foregroundColor(XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { x.toggleBookmark(set.id) } label: {
                    Image(systemName: x.isBookmarked(set.id) ? "bookmark.fill" : "bookmark")
                        .foregroundColor(x.isBookmarked(set.id) ? XTheme.blue : XTheme.text2)
                }
            }
            .font(.caption)
            .padding(.top, 2)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .onAppear { x.markViewed(set.id) }
        .sheet(isPresented: $showMedia) { XMediaViewer(set: set) }
        .sheet(isPresented: $showPaywall) { XPaywallView(set: set) }
        .sheet(isPresented: $showComments) { XCommentsView(set: set) }
        .sheet(isPresented: $showShare) {
            ShareSheetBridge(items: ["\(set.title) — \(set.intro)"], onFinish: { showShare = false })
        }
    }
}

/// 媒体查看器：可左右翻页看该套所有影像；视频用加密流式播放。
struct XMediaViewer: View {
    @StateObject private var ag = AgencyManager.shared
    let set: AgencyPublishSet
    @Environment(\.dismiss) private var dismiss
    private var assets: [MediaAsset] { ag.publishAssets(set) }
    var body: some View {
        NavigationStack {
            TabView {
                ForEach(assets) { asset in
                    ZStack {
                        if asset.kind == .video {
                            if let item = EncryptedResourceLoader.playerItem(for: asset) {
                                VideoPlayer(player: AVPlayer(playerItem: item))
                            } else {
                                XMediaThumb(asset: asset).padding()
                            }
                        } else {
                            XMediaThumb(asset: asset).padding()
                        }
                    }
                }
            }
            .tabViewStyle(.page)
            .background(XTheme.bg)
            .navigationTitle(set.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) {
                Button("完成") { dismiss() }.foregroundColor(XTheme.blue)
            } }
        }
    }
}
