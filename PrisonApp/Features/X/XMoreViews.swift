import SwiftUI

/// X 登录/注册门禁：账号独立于星寰实名。可无限注册、保留登录凭证、删除账号。
struct XLoginView: View {
    @StateObject private var x = XManager.shared
    @Environment(\.moduleExit) private var exit
    @State private var mode = 0   // 0 登录, 1 注册
    @State private var handle = ""
    @State private var name = ""
    @State private var bio = ""

    var body: some View {
        NavigationStack {
            ZStack {
                XTheme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 22) {
                        HStack {
                            Button(action: exit) {
                                Image(systemName: "chevron.left").foregroundColor(XTheme.text)
                            }
                            Spacer()
                        }.padding(.horizontal, 4)

                        Image(systemName: "x.circle.fill").font(.system(size: 70)).foregroundColor(XTheme.text)
                        Text("X").font(.largeTitle.bold()).foregroundColor(XTheme.text)
                        Text("登录到你的 X 账号").font(.subheadline).foregroundColor(XTheme.text2)

                        Picker("", selection: $mode) {
                            Text("登录").tag(0)
                            Text("注册").tag(1)
                        }.pickerStyle(.segmented)

                        if mode == 0 {
                            if x.loginAccounts.isEmpty {
                                Text("本机还没有 X 账号，请先注册。")
                                    .font(.caption).foregroundColor(XTheme.text2).padding(.vertical, 20)
                            } else {
                                VStack(spacing: 10) {
                                    ForEach(x.loginAccounts) { a in
                                        HStack(spacing: 12) {
                                            XAvatar(account: a, size: 44)
                                            VStack(alignment: .leading) {
                                                Text(a.displayName).font(.subheadline.bold()).foregroundColor(XTheme.text)
                                                Text("@\(a.handle)").font(.caption).foregroundColor(XTheme.text2)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right").foregroundColor(XTheme.text2)
                                        }
                                        .padding(12).background(XTheme.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                        .contentShape(Rectangle())
                                        .onTapGesture { x.login(a.id) }
                                        .swipeActions(edge: .trailing) {
                                            Button(role: .destructive) { x.deleteAccount(a.id) } label: {
                                                Label("删除", systemImage: "trash")
                                            }
                                        }
                                    }
                                }
                            }
                        } else {
                            VStack(spacing: 12) {
                                TextField("用户名 @（字母数字下划线）", text: $handle)
                                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                                TextField("显示名字", text: $name)
                                TextField("简介（选填）", text: $bio)
                            }
                            .textFieldStyle(.plain).foregroundColor(XTheme.text)
                            .padding(12).background(XTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            Button("注册并登录") {
                                x.register(handle: handle, displayName: name, bio: bio)
                                handle = ""; name = ""; bio = ""
                            }
                            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                            .primaryButton()
                        }

                        if mode == 0 && !x.loginAccounts.isEmpty {
                            Text("左右滑动账号行可删除（博主账号不可删）")
                                .font(.caption2).foregroundColor(XTheme.text2)
                        }
                        Spacer(minLength: 20)
                    }.padding(24)
                }
            }
        }
    }
}

/// 评论页：X 用户发表评论，星寰博主回复在星寰发行作品卡片上完成，这里也能看到回复。
struct XCommentsView: View {
    @StateObject private var x = XManager.shared
    let set: AgencyPublishSet
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    private var tops: [XComment] { x.comments(for: set.id).filter { $0.replyTo == nil } }

    var body: some View {
        NavigationStack {
            ZStack {
                XTheme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            if tops.isEmpty {
                                Text("还没有评论，来说点什么吧").foregroundColor(XTheme.text2).padding(30)
                            }
                            ForEach(tops) { c in
                                XCommentRow(comment: c, setID: set.id)
                            }
                        }.padding(16)
                    }
                    HStack {
                        TextField("发表评论…", text: $text)
                            .textFieldStyle(.plain).foregroundColor(XTheme.text)
                            .padding(10).background(XTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                        Button("发送") {
                            let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !t.isEmpty else { return }
                            x.addComment(setID: set.id, text: t)
                            text = ""
                        }.foregroundColor(XTheme.blue).disabled(text.isEmpty)
                    }.padding(12).background(XTheme.surface)
                }
            }
            .navigationTitle("评论")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) {
                Button("完成") { dismiss() }.foregroundColor(XTheme.blue)
            } }
        }
    }
}

struct XCommentRow: View {
    @StateObject private var x = XManager.shared
    let comment: XComment
    let setID: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(comment.authorName).font(.subheadline.bold()).foregroundColor(XTheme.text)
                if comment.isAuthorReply {
                    Text("作者").font(.caption2.bold()).foregroundColor(.white)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(XTheme.blue).clipShape(Capsule())
                }
                Text("@\(comment.authorHandle)").font(.caption).foregroundColor(XTheme.text2)
                Spacer()
                Text(comment.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2).foregroundColor(XTheme.text2)
            }
            Text(comment.text).font(.body).foregroundColor(XTheme.text)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(x.replies(to: comment.id)) { r in
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "arrow.turn.down.right").foregroundColor(XTheme.text2).font(.caption)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(r.authorName)（作者）").font(.caption.bold()).foregroundColor(XTheme.blue)
                        Text(r.text).font(.caption).foregroundColor(XTheme.text)
                    }
                }
                .padding(.leading, 8)
            }
        }
    }
}

/// 实时个人主页：点头像/名字进入。数据直接来自 XManager + 星寰发行区，实时刷新。
struct XProfileView: View {
    @StateObject private var x = XManager.shared
    @StateObject private var ag = AgencyManager.shared
    let account: XAccount
    let onProfile: (XAccount) -> Void

    private var isMe: Bool { account.id == x.current?.id }
    private var isStar: Bool { account.handle == "stellar_official" }
    private var isCult: Bool { account.handle == "cult_official" }
    private var feed: [XFeedItem] {
        var items: [XFeedItem] = []
        if isStar {
            items.append(contentsOf: ag.publishes.map { XFeedItem.agency($0) })
        } else if isCult {
            items.append(contentsOf: x.spoliaPosts.map { XFeedItem.spolia($0) })
            items.append(contentsOf: x.cultPosts.map { XFeedItem.cultPost($0) })
        } else {
            // 普通账号：展示其点赞/收藏过的作品与动态
            let ids = Set(account.likedSetIDs + account.bookmarkedSetIDs)
            items.append(contentsOf: ag.publishes.filter { ids.contains($0.id) }.map { XFeedItem.agency($0) })
            items.append(contentsOf: x.spoliaPosts.filter { ids.contains($0.id) }.map { XFeedItem.spolia($0) })
            items.append(contentsOf: x.cultPosts.filter { ids.contains($0.id) }.map { XFeedItem.cultPost($0) })
        }
        return items.sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                XBanner(account: account)
                HStack(alignment: .top) {
                    XAvatar(account: account, size: 76)
                    Spacer()
                    if isMe {
                        Button("编辑资料") { }.foregroundColor(XTheme.text2).font(.caption)
                            .padding(.top, 6)
                    } else {
                        Button { x.toggleFollow(account.handle) } label: {
                            Text(x.isFollowing(account.handle) ? "正在关注" : "关注")
                                .font(.caption.bold()).foregroundColor(XTheme.bg)
                                .padding(.horizontal, 18).padding(.vertical, 7)
                                .background(x.isFollowing(account.handle) ? XTheme.text2 : XTheme.blue)
                                .clipShape(Capsule())
                        }.padding(.top, 6)
                    }
                }
                .padding(.horizontal, 16)
                .offset(y: -30)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Text(account.displayName).font(.title3.bold()).foregroundColor(XTheme.text)
                        if account.isOfficial {
                            XVerifiedBadge(account: account, size: 17)
                        }
                    }
                    Text("@\(account.handle)").foregroundColor(XTheme.text2)
                    if !account.bio.isEmpty {
                        Text(account.bio).foregroundColor(XTheme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 16) {
                        Text("\(XCount(account.followingHandles.count)) 正在关注")
                        Text("\(XCount(ag.publishes.count * 120 + account.likedSetIDs.count)) 关注者")
                    }.font(.caption).foregroundColor(XTheme.text2)
                    Text("加入时间 \(account.joinedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption).foregroundColor(XTheme.text2)
                }
                .padding(.horizontal, 16)

                Divider().background(XTheme.border)
                Text(feed.isEmpty ? "还没有推文" : "推文")
                    .font(.headline).foregroundColor(XTheme.text).padding(.horizontal, 16)

                LazyVStack(spacing: 0) {
                    ForEach(feed) { item in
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
                }
            }
        }
        .background(XTheme.bg)
    }
}

/// 搜索：创作者 / 文字内容，两个 tab。
struct XSearchView: View {
    @StateObject private var x = XManager.shared
    let onProfile: (XAccount) -> Void
    @State private var query = ""
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundColor(XTheme.text2)
                TextField("搜索创作者或内容", text: $query)
                    .foregroundColor(XTheme.text)
                    .autocorrectionDisabled()
            }
            .padding(10).background(XTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 16).padding(.top, 8)

            Picker("", selection: $tab) {
                Text("创作者").tag(0)
                Text("内容").tag(1)
            }.pickerStyle(.segmented).padding(.horizontal, 16).padding(.vertical, 10)

            ScrollView {
                if tab == 0 {
                    let hits = x.searchAccounts(query)
                    if hits.isEmpty {
                        Text("没有匹配的创作者").foregroundColor(XTheme.text2).padding(40)
                    } else {
                        ForEach(hits) { a in
                            XAccountRow(account: a, onProfile: onProfile)
                            Divider().background(XTheme.border)
                        }
                    }
                } else {
                    let starHits = x.searchSets(query)
                    let spoliaHits = x.searchSpoliaPosts(query)
                    let cultHits = x.searchCultPosts(query)
                    if starHits.isEmpty && spoliaHits.isEmpty && cultHits.isEmpty {
                        Text("没有匹配的内容").foregroundColor(XTheme.text2).padding(40)
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(starHits) { set in
                                Text(set.title).font(.subheadline.bold()).foregroundColor(XTheme.text)
                                if !set.intro.isEmpty {
                                    Text(set.intro).font(.caption).foregroundColor(XTheme.text2)
                                }
                                Divider().background(XTheme.border)
                            }
                            ForEach(cultHits) { p in
                                HStack(spacing: 4) {
                                    XVerifiedBadge(account: x.cultOfficial ?? XAccount(id: "", handle: "", displayName: ""), size: 12)
                                    Text("天体教圣地").font(.caption2).foregroundColor(XTheme.gold)
                                }
                                Text(p.text).font(.subheadline).foregroundColor(XTheme.text)
                                Divider().background(XTheme.border)
                            }
                            ForEach(spoliaHits) { p in
                                Text("战利品证书 · \(p.tier)").font(.subheadline.bold()).foregroundColor(XTheme.text)
                                Text("凭证 \(p.token)").font(.caption).foregroundColor(XTheme.gold)
                                Divider().background(XTheme.border)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                    }
                }
            }
        }
        .background(XTheme.bg)
    }
}

struct XAccountRow: View {
    let account: XAccount
    let onProfile: (XAccount) -> Void
    var body: some View {
        HStack(spacing: 12) {
            XAvatar(account: account, size: 46, onTap: { onProfile(account) })
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(account.displayName).font(.subheadline.bold()).foregroundColor(XTheme.text)
                    if account.isOfficial {
                        XVerifiedBadge(account: account, size: 14)
                    }
                }
                Text("@\(account.handle)").font(.subheadline).foregroundColor(XTheme.text2)
                if !account.bio.isEmpty {
                    Text(account.bio).font(.caption).foregroundColor(XTheme.text2).lineLimit(2)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture { onProfile(account) }
    }
}

/// 通知：展示互动提示（本机模拟）。
struct XNotificationsView: View {
    @StateObject private var x = XManager.shared
    var body: some View {
        ScrollView {
            if let a = x.current, !a.likedSetIDs.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("你点赞了 \(a.likedSetIDs.count) 条作品", systemImage: "heart.fill")
                    Label("你收藏了 \(a.bookmarkedSetIDs.count) 条作品", systemImage: "bookmark.fill")
                    Label("你浏览过 \(a.viewedSetIDs.count) 条作品", systemImage: "eye.fill")
                }
                .foregroundColor(XTheme.text).padding(16).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("暂无通知").foregroundColor(XTheme.text2).padding(40)
            }
        }
        .background(XTheme.bg)
    }
}

/// 账号切换：列出所有账号，可新建 / 删除（官方账号不可删）。
struct XAccountSwitcherView: View {
    @StateObject private var x = XManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showNew = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(x.loginAccounts) { a in
                    HStack(spacing: 12) {
                        XAvatar(account: a, size: 44)
                        VStack(alignment: .leading) {
                            Text(a.displayName).font(.subheadline.bold())
                            Text("@\(a.handle)").font(.caption).foregroundColor(.secondary)
                        }
                        Spacer()
                        if a.id == x.current?.id {
                            Image(systemName: "checkmark").foregroundColor(.blue)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { x.switchAccount(a.id); dismiss() }
                }
                .onDelete { idx in
                    for i in idx { x.deleteAccount(x.accounts[i].id) }
                }
                Section {
                    Button { showNew = true } label: {
                        Label("新建账号", systemImage: "plus.circle.fill")
                    }
                    Button { x.logout(); dismiss() } label: {
                        Label("退出登录", systemImage: "rectangle.portrait.and.arrow.right")
                    }.foregroundColor(.red)
                }
            }
            .navigationTitle("切换账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) {
                Button("完成") { dismiss() }
            } }
            .sheet(isPresented: $showNew) { XNewAccountView() }
        }
    }
}

struct XNewAccountView: View {
    @StateObject private var x = XManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var handle = ""
    @State private var name = ""
    @State private var bio = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("新账号") {
                    TextField("用户名 @（字母数字下划线）", text: $handle).autocorrectionDisabled()
                    TextField("显示名字", text: $name)
                    TextField("简介（选填）", text: $bio)
                }
                Section {
                    Button("创建并切换") {
                        x.register(handle: handle, displayName: name, bio: bio)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .navigationTitle("新建账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) {
                Button("取消") { dismiss() }
            } }
        }
    }
}

/// 付费墙：确认后由 XManager 买断，抽成入账星寰余额。
struct XPaywallView: View {
    @StateObject private var x = XManager.shared
    @StateObject private var ag = AgencyManager.shared
    let set: AgencyPublishSet
    @Environment(\.dismiss) private var dismiss
    @State private var credited: Double? = nil

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.circle.fill").font(.system(size: 56)).foregroundColor(XTheme.blue)
            Text("解锁付费作品").font(.title2.bold()).foregroundColor(XTheme.text)
            Text(set.title).font(.subheadline).foregroundColor(XTheme.text2)
            Text("买断价 \(String(format: "%.0f", set.price)) USDT · 一个账号一次买断，永久解锁")
                .font(.caption).foregroundColor(XTheme.text2).multilineTextAlignment(.center)

            if let net = credited {
                Text("支付成功，\(String(format: "%.2f", net)) USDT 已分成计入星寰余额")
                    .font(.caption).foregroundColor(XTheme.green).multilineTextAlignment(.center)
                Button("完成") { dismiss() }.primaryButton()
            } else {
                Button { confirm() } label: {
                    Text("确认支付 \(String(format: "%.0f", set.price)) USDT").primaryButton()
                }
                Button("取消") { dismiss() }.foregroundColor(XTheme.text2)
            }
        }
        .padding(24)
        .background(XTheme.bg)
    }

    private func confirm() {
        credited = x.purchase(set: set)
    }
}
