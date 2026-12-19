import Foundation

/// X（互动式相册 / 高仿推特）数据层。
/// X 账号独立于星寰实名：用户自己注册/登录；星寰在 X 里是一个「博主」账号，
/// 需被搜索关注后才出现在关注和信息流里。作品来自星寰公开发行区；
/// 付费买断后经 AgencyManager.creditFromX 抽成入账到星寰余额。全部仅存本机。
struct XAccount: Codable, Identifiable, Hashable {
    var id: String
    var handle: String              // @handle，唯一
    var displayName: String
    var bio: String = ""
    var avatarAssetID: String? = nil   // 星寰相册里的图片 asset id
    var bannerAssetID: String? = nil
    var isOfficial: Bool = false       // 星寰娱乐博主账号（系统预置，不可删）
    var joinedAt: Date = Date()
    var followingHandles: [String] = []
    var likedSetIDs: [String] = []
    var bookmarkedSetIDs: [String] = []
    var viewedSetIDs: [String] = []
    var purchasedSetIDs: [String] = []  // 已买断的发行集
}

/// 评论：X 里对某套作品的评论；星寰发行作品卡片上可回复（replyTo 指向被回复评论 id）。
struct XComment: Codable, Identifiable, Hashable {
    var id: String
    var setID: String
    var authorID: String
    var authorHandle: String
    var authorName: String
    var text: String
    var createdAt: Date
    var replyTo: String? = nil          // 被回复的评论 id；nil 表示顶层评论
    var isAuthorReply: Bool = false     // 星寰博主（作品作者）的回复
}

/// 天体教战利品证书推文（X 里的一种特殊推文）。
/// 每次生成新的战利品箱（含二维码证书）时自动发一条，展示证书二维码，
/// 并提供「进入只读战利品相册」入口——X 内只读，无需再上供。
/// token 即二维码内容，是本 App 内的不透明随机串（不含隐私/哈希/加密）。
struct XSpoliaPost: Codable, Identifiable, Hashable {
    var id: String            // 推文 id
    var token: String         // 战利品二维码 token（CultSpolia.id）
    var spoliaID: String      // 战利品相册 albumID
    var certID: String        // 来源证书 id
    var tier: String          // 证书等级
    var offeredCount: Int     // 上供张数
    var createdAt: Date
}

/// 天体教金标博主发布的文字动态（在天体教管理端发布）。
struct XCultPost: Codable, Identifiable, Hashable {
    var id: String
    var text: String
    var createdAt: Date
}

/// 信息流条目：星寰发行作品 或 天体教战利品证书推文。
enum XFeedItem: Identifiable {
    case agency(AgencyPublishSet)
    case spolia(XSpoliaPost)
    case cultPost(XCultPost)

    var id: String {
        switch self {
        case .agency(let s): return "agency-\(s.id)"
        case .spolia(let p): return "spolia-\(p.id)"
        case .cultPost(let p): return "cultpost-\(p.id)"
        }
    }
    var createdAt: Date {
        switch self {
        case .agency(let s): return s.createdAt
        case .spolia(let p): return p.createdAt
        case .cultPost(let p): return p.createdAt
        }
    }
}

final class XManager: ObservableObject {
    static let shared = XManager()
    private let storage = StorageManager.shared
    private let accountsName = "x-accounts"
    private let currentName = "x-current-account"
    private let loggedInName = "x-logged-in"
    private let commentsName = "x-comments"
    private let spoliaPostsName = "x-spolia-posts"
    private let cultPostsName = "x-cult-posts"

    @Published var accounts: [XAccount] = []
    @Published var currentAccountID: String = ""
    @Published var isLoggedIn: Bool = false
    @Published var comments: [XComment] = []
    @Published var spoliaPosts: [XSpoliaPost] = []
    @Published var cultPosts: [XCultPost] = []

    private init() {
        accounts = (try? storage.loadCodable([XAccount].self, name: accountsName)) ?? []
        currentAccountID = (try? storage.loadCodable(String.self, name: currentName)) ?? ""
        isLoggedIn = (try? storage.loadCodable(Bool.self, name: loggedInName)) ?? false
        comments = (try? storage.loadCodable([XComment].self, name: commentsName)) ?? []
        spoliaPosts = (try? storage.loadCodable([XSpoliaPost].self, name: spoliaPostsName)) ?? []
        cultPosts = (try? storage.loadCodable([XCultPost].self, name: cultPostsName)) ?? []
        // 系统预置星寰博主账号（不自动登录，需搜索关注）
        if !accounts.contains(where: { $0.handle == "stellar_official" }) {
            accounts.insert(XAccount(id: UUID().uuidString, handle: "stellar_official",
                                     displayName: "星寰娱乐",
                                     bio: "星寰娱乐官方账号 · 发行作品请见主页",
                                     isOfficial: true), at: 0)
        }
        // 系统预置天体教金标博主（不自动登录，需搜索关注，带认证金标）
        if !accounts.contains(where: { $0.handle == "cult_official" }) {
            accounts.insert(XAccount(id: UUID().uuidString, handle: "cult_official",
                                     displayName: "天体教圣地",
                                     bio: "天体教官方认证账号 · 斯波莉娅战利品证书与二维码",
                                     isOfficial: true), at: 1)
        }
        ensureOfficialFresh()
        // 登录凭证只在本机有对应账号时有效
        if isLoggedIn && !accounts.contains(where: { $0.id == currentAccountID }) {
            isLoggedIn = false
        }
        if isLoggedIn && !accounts.contains(where: { $0.id == currentAccountID && !$0.isOfficial }) {
            isLoggedIn = false
        }
        persist()
    }

    var current: XAccount? { isLoggedIn ? accounts.first { $0.id == currentAccountID } : nil }
    /// 星寰博主（蓝标）
    var official: XAccount? { accounts.first { $0.handle == "stellar_official" } }
    /// 天体教博主（金标认证）
    var cultOfficial: XAccount? { accounts.first { $0.handle == "cult_official" } }
    /// 金标判定：天体教官方账号带认证金标
    func isVerified(_ account: XAccount) -> Bool { account.handle == "cult_official" }
    func isBlog(_ account: XAccount) -> Bool { account.isOfficial }

    // MARK: - Persistence

    private func persist() {
        try? storage.saveCodable(accounts, as: accountsName)
        try? storage.saveCodable(currentAccountID, as: currentName)
        try? storage.saveCodable(isLoggedIn, as: loggedInName)
        try? storage.saveCodable(comments, as: commentsName)
        try? storage.saveCodable(spoliaPosts, as: spoliaPostsName)
        try? storage.saveCodable(cultPosts, as: cultPostsName)
    }

    /// 博主账号资料跟随星寰实名档案（艺名 / 简介 / 头像）。
    func ensureOfficialFresh() {
        let p = AgencyManager.shared.profile
        guard let i = accounts.firstIndex(where: { $0.handle == "stellar_official" }) else { return }
        if !p.stageName.isEmpty { accounts[i].displayName = p.stageName }
        if !p.tagline.isEmpty { accounts[i].bio = p.tagline }
        if let av = p.avatarID { accounts[i].avatarAssetID = av }
    }

    // MARK: - Login / accounts

    /// 注册：无限注册，注册完自动登录并成为当前账号。
    @discardableResult
    func register(handle: String, displayName: String, bio: String = "") -> XAccount {
        let clean = String(handle.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased().filter { $0.isLetter || $0.isNumber || $0 == "_" })
        let a = XAccount(id: UUID().uuidString,
                         handle: clean.isEmpty ? "user\(Int.random(in: 1000...9999))" : clean,
                         displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                             ? "新用户" : displayName,
                         bio: bio)
        accounts.append(a)
        currentAccountID = a.id
        isLoggedIn = true
        persist()
        return a
    }

    /// 登录本机已有账号（不含博主账号）。
    func login(_ id: String) {
        guard let a = accounts.first(where: { $0.id == id }), !a.isOfficial else { return }
        currentAccountID = id
        isLoggedIn = true
        persist()
    }

    func logout() {
        isLoggedIn = false
        persist()
    }

    /// 删除账号（博主账号不可删）；删掉当前账号后回登录页。
    func deleteAccount(_ id: String) {
        guard let a = accounts.first(where: { $0.id == id }), !a.isOfficial else { return }
        accounts.removeAll { $0.id == id }
        if currentAccountID == id {
            currentAccountID = ""
            isLoggedIn = false
        }
        persist()
    }

    var loginAccounts: [XAccount] { accounts.filter { !$0.isOfficial } }

    func switchAccount(_ id: String) { login(id) }

    func updateProfile(handle: String, displayName: String, bio: String) {
        guard let i = accounts.firstIndex(where: { $0.id == currentAccountID }) else { return }
        let clean = String(handle.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased().filter { $0.isLetter || $0.isNumber || $0 == "_" })
        accounts[i].displayName = displayName
        if !clean.isEmpty { accounts[i].handle = clean }
        accounts[i].bio = bio
        persist()
    }

    // MARK: - Interactions (per current account)

    private func mutateCurrent(_ block: (inout XAccount) -> Void) {
        guard let i = accounts.firstIndex(where: { $0.id == currentAccountID }) else { return }
        block(&accounts[i])
        persist()
    }

    func isLiked(_ setID: String) -> Bool { current?.likedSetIDs.contains(setID) ?? false }
    func isBookmarked(_ setID: String) -> Bool { current?.bookmarkedSetIDs.contains(setID) ?? false }
    func isViewed(_ setID: String) -> Bool { current?.viewedSetIDs.contains(setID) ?? false }
    func isFollowing(_ handle: String) -> Bool { current?.followingHandles.contains(handle) ?? false }
    func isPurchased(_ setID: String) -> Bool { current?.purchasedSetIDs.contains(setID) ?? false }

    func toggleLike(_ setID: String) {
        mutateCurrent { a in
            if let i = a.likedSetIDs.firstIndex(of: setID) { a.likedSetIDs.remove(at: i) }
            else { a.likedSetIDs.append(setID) }
        }
    }
    func toggleBookmark(_ setID: String) {
        mutateCurrent { a in
            if let i = a.bookmarkedSetIDs.firstIndex(of: setID) { a.bookmarkedSetIDs.remove(at: i) }
            else { a.bookmarkedSetIDs.append(setID) }
        }
    }
    func markViewed(_ setID: String) {
        guard let a = current, !a.viewedSetIDs.contains(setID) else { return }
        mutateCurrent { $0.viewedSetIDs.append(setID) }
    }
    func toggleFollow(_ handle: String) {
        mutateCurrent { a in
            if let i = a.followingHandles.firstIndex(of: handle) { a.followingHandles.remove(at: i) }
            else { a.followingHandles.append(handle) }
        }
    }
    /// 我关注的账号（用于信息流与关注列表）
    var followingAccounts: [XAccount] {
        guard let me = current else { return [] }
        return accounts.filter { me.followingHandles.contains($0.handle) }
    }

    // MARK: - Purchase

    @discardableResult
    func purchase(set: AgencyPublishSet) -> Double {
        guard set.isPaid, let a = current, !a.purchasedSetIDs.contains(set.id) else { return 0 }
        mutateCurrent { $0.purchasedSetIDs.append(set.id) }
        return AgencyManager.shared.creditFromX(setID: set.id, price: set.price)
    }
    func canView(set: AgencyPublishSet) -> Bool { !set.isPaid || isPurchased(set.id) }

    // MARK: - Comments

    /// X 用户发表评论（顶层）
    func addComment(setID: String, text: String) {
        guard let me = current else { return }
        let c = XComment(id: UUID().uuidString, setID: setID,
                         authorID: me.id, authorHandle: me.handle, authorName: me.displayName,
                         text: text, createdAt: Date(), replyTo: nil, isAuthorReply: false)
        comments.insert(c, at: 0)
        persist()
    }

    /// 星寰博主在发行作品卡片上回复某条评论
    func replyAsOfficial(setID: String, text: String, to commentID: String?) {
        guard let off = official else { return }
        let c = XComment(id: UUID().uuidString, setID: setID,
                         authorID: off.id, authorHandle: off.handle, authorName: off.displayName,
                         text: text, createdAt: Date(), replyTo: commentID, isAuthorReply: true)
        comments.insert(c, at: 0)
        persist()
    }

    /// 天体教金标博主回复某条战利品推文的评论
    func replyAsCult(postID: String, text: String, to commentID: String?) {
        guard let cult = cultOfficial else { return }
        let c = XComment(id: UUID().uuidString, setID: postID,
                         authorID: cult.id, authorHandle: cult.handle, authorName: cult.displayName,
                         text: text, createdAt: Date(), replyTo: commentID, isAuthorReply: true)
        comments.insert(c, at: 0)
        persist()
    }

    // MARK: - Spolia posts (天体教战利品证书推文)

    /// 新战利品箱生成时自动发一条推文。一个 token 只发一条（幂等）。
    /// 由 CultSpoliaManager.create 调用；这里只接收参数，不回读 registry，
    /// 避免两个单例在初始化阶段互相调用。
    @discardableResult
    func publishSpolia(token: String, spoliaID: String, certID: String,
                       tier: String, offeredCount: Int) -> XSpoliaPost? {
        if let existing = spoliaPosts.first(where: { $0.token == token }) { return existing }
        let post = XSpoliaPost(id: "spolia-post-\(token)", token: token, spoliaID: spoliaID,
                               certID: certID, tier: tier, offeredCount: offeredCount,
                               createdAt: Date())
        spoliaPosts.insert(post, at: 0)
        persist()
        return post
    }

    /// 战利品等级/张数变化后刷新对应推文（重发数据，不新建推文）。
    func refreshSpolia(token: String, tier: String, offeredCount: Int) {
        guard let i = spoliaPosts.firstIndex(where: { $0.token == token }) else { return }
        spoliaPosts[i].tier = tier
        spoliaPosts[i].offeredCount = offeredCount
        persist()
    }

    /// 战利品相册删除时把对应推文一并撤下，避免死链。
    func removeSpolia(token: String) {
        spoliaPosts.removeAll { $0.token == token }
        comments.removeAll { $0.setID == "spolia-post-\(token)" }
        persist()
    }

    /// 冷启动时把已存在的战利品补发成推文（覆盖旧版本没有推文的历史战利品）。
    /// 由 X 首页 onAppear 调用，此时两个单例都已初始化完成。
    func syncSpoliaFromRegistry() {
        let all = CultSpoliaManager.shared.spolia
        var changed = false
        for s in all where !spoliaPosts.contains(where: { $0.token == s.id }) {
            let post = XSpoliaPost(id: "spolia-post-\(s.id)", token: s.id, spoliaID: s.albumID,
                                   certID: "", tier: s.tier, offeredCount: s.offeredCount,
                                   createdAt: s.createdAt)
            spoliaPosts.insert(post, at: 0)
            changed = true
        }
        for s in all {
            guard let i = spoliaPosts.firstIndex(where: { $0.token == s.id }) else { continue }
            if spoliaPosts[i].tier != s.tier || spoliaPosts[i].offeredCount != s.offeredCount {
                spoliaPosts[i].tier = s.tier
                spoliaPosts[i].offeredCount = s.offeredCount
                changed = true
            }
        }
        if changed { persist() }
    }

    /// 信息流里的战利品推文：只有关注了天体教金标博主才显示。
    func feedSpoliaPosts() -> [XSpoliaPost] {
        guard let me = current, let cult = cultOfficial,
              me.followingHandles.contains(cult.handle) else { return [] }
        return spoliaPosts.sorted { $0.createdAt > $1.createdAt }
    }

    /// 天体教管理端发布文字动态（金标博主推文）
    @discardableResult
    func publishCultPost(_ text: String) -> XCultPost? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let p = XCultPost(id: "cult-post-\(UUID().uuidString)", text: t, createdAt: Date())
        cultPosts.insert(p, at: 0)
        persist()
        return p
    }

    func deleteCultPost(_ p: XCultPost) {
        cultPosts.removeAll { $0.id == p.id }
        comments.removeAll { $0.setID == p.id }
        persist()
    }

    /// 信息流里的天体教文字动态：关注了金标博主才显示。
    func feedCultPosts() -> [XCultPost] {
        guard let me = current, let cult = cultOfficial,
              me.followingHandles.contains(cult.handle) else { return [] }
        return cultPosts.sorted { $0.createdAt > $1.createdAt }
    }

    func comments(for setID: String) -> [XComment] {
        comments.filter { $0.setID == setID }.sorted { $0.createdAt < $1.createdAt }
    }
    func replies(to commentID: String) -> [XComment] {
        comments.filter { $0.replyTo == commentID }
    }
    func deleteComment(_ id: String) {
        comments.removeAll { $0.id == id || $0.replyTo == id }
        persist()
    }

    // MARK: - Search

    func searchAccounts(_ q: String) -> [XAccount] {
        let key = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return accounts }
        return accounts.filter {
            $0.displayName.lowercased().contains(key) || $0.handle.lowercased().contains(key)
        }
    }

    /// 信息流：显示我关注的博主的作品（星寰发行区），未关注则空。
    func feedSets() -> [AgencyPublishSet] {
        guard let me = current else { return [] }
        let handles = Set(me.followingHandles)
        let authorHandle = official?.handle ?? ""
        guard handles.contains(authorHandle) else { return [] }
        return AgencyManager.shared.publishes
    }

    /// 混合信息流：关注了哪个博主就显示哪类推文，按时间倒序合并。
    func feedItems() -> [XFeedItem] {
        var items: [XFeedItem] = []
        if !feedSets().isEmpty {
            items.append(contentsOf: feedSets().map { XFeedItem.agency($0) })
        }
        items.append(contentsOf: feedSpoliaPosts().map { XFeedItem.spolia($0) })
        items.append(contentsOf: feedCultPosts().map { XFeedItem.cultPost($0) })
        return items.sorted { $0.createdAt > $1.createdAt }
    }

    func searchSets(_ q: String) -> [AgencyPublishSet] {
        let key = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = AgencyManager.shared.publishes
        guard !key.isEmpty else { return all }
        return all.filter {
            $0.title.lowercased().contains(key) || $0.intro.lowercased().contains(key)
        }
    }

    /// 战利品推文搜索：证书等级 / token / 二维码字符
    func searchSpoliaPosts(_ q: String) -> [XSpoliaPost] {
        let key = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return spoliaPosts }
        return spoliaPosts.filter {
            $0.tier.lowercased().contains(key) || $0.token.lowercased().contains(key)
                || $0.spoliaID.lowercased().contains(key)
        }
    }

    /// 搜索天体教文字动态
    func searchCultPosts(_ q: String) -> [XCultPost] {
        let key = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return cultPosts }
        return cultPosts.filter { $0.text.lowercased().contains(key) }
    }

    /// 当前账号是否已关注某博主（按 handle）
    func isFollowingBlog(_ handle: String) -> Bool { isFollowing(handle) }
}
