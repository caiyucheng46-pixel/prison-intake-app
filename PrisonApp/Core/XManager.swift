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

final class XManager: ObservableObject {
    static let shared = XManager()
    private let storage = StorageManager.shared
    private let accountsName = "x-accounts"
    private let currentName = "x-current-account"
    private let loggedInName = "x-logged-in"
    private let commentsName = "x-comments"

    @Published var accounts: [XAccount] = []
    @Published var currentAccountID: String = ""
    @Published var isLoggedIn: Bool = false
    @Published var comments: [XComment] = []

    private init() {
        accounts = (try? storage.loadCodable([XAccount].self, name: accountsName)) ?? []
        currentAccountID = (try? storage.loadCodable(String.self, name: currentName)) ?? ""
        isLoggedIn = (try? storage.loadCodable(Bool.self, name: loggedInName)) ?? false
        comments = (try? storage.loadCodable([XComment].self, name: commentsName)) ?? []
        // 系统预置星寰博主账号（不自动登录，需搜索关注）
        if !accounts.contains(where: { $0.isOfficial }) {
            accounts.insert(XAccount(id: UUID().uuidString, handle: "stellar_official",
                                     displayName: "星寰娱乐",
                                     bio: "星寰娱乐官方账号 · 发行作品请见主页",
                                     isOfficial: true), at: 0)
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
    var official: XAccount? { accounts.first { $0.isOfficial } }

    // MARK: - Persistence

    private func persist() {
        try? storage.saveCodable(accounts, as: accountsName)
        try? storage.saveCodable(currentAccountID, as: currentName)
        try? storage.saveCodable(isLoggedIn, as: loggedInName)
        try? storage.saveCodable(comments, as: commentsName)
    }

    /// 博主账号资料跟随星寰实名档案（艺名 / 简介 / 头像）。
    func ensureOfficialFresh() {
        let p = AgencyManager.shared.profile
        guard let i = accounts.firstIndex(where: { $0.isOfficial }) else { return }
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

    func searchSets(_ q: String) -> [AgencyPublishSet] {
        let key = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = AgencyManager.shared.publishes
        guard !key.isEmpty else { return all }
        return all.filter {
            $0.title.lowercased().contains(key) || $0.intro.lowercased().contains(key)
        }
    }
}
