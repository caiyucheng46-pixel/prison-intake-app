import Foundation

/// X（互动式相册 / 高仿推特）数据层。
/// 与星寰娱乐联动：作品来自 AgencyManager.publishes，作者是星寰实名账号；
/// 付费买断后经 AgencyManager.creditFromX 抽成入账到星寰余额。
/// 所有互动与账号仅存本机。
struct XAccount: Codable, Identifiable, Hashable {
    var id: String
    var handle: String              // @handle，唯一
    var displayName: String
    var bio: String = ""
    var avatarAssetID: String? = nil   // 星寰相册里的图片 asset id
    var bannerAssetID: String? = nil
    var isOfficial: Bool = false       // 星寰实名官方账号
    var joinedAt: Date = Date()
    var followingHandles: [String] = []
    var likedSetIDs: [String] = []
    var bookmarkedSetIDs: [String] = []
    var viewedSetIDs: [String] = []
    var purchasedSetIDs: [String] = []  // 已买断的发行集
}

/// 搜索结果：创作者或发行作品
struct XSearchHit: Identifiable {
    enum Kind { case account, set }
    let id: String
    let kind: Kind
    let account: XAccount?
    let set: AgencyPublishSet?
}

final class XManager: ObservableObject {
    static let shared = XManager()
    private let storage = StorageManager.shared
    private let accountsName = "x-accounts"
    private let currentName = "x-current-account"

    @Published var accounts: [XAccount] = []
    @Published var currentAccountID: String = ""

    private init() {
        accounts = (try? storage.loadCodable([XAccount].self, name: accountsName)) ?? []
        currentAccountID = (try? storage.loadCodable(String.self, name: currentName)) ?? ""
        syncOfficialAccount()
        if accounts.isEmpty {
            createAccount(handle: "stellar_official", displayName: "星寰娱乐",
                          bio: "星寰娱乐官方账号 · 发行作品请见主页", isOfficial: true)
        }
        if currentAccountID.isEmpty || !accounts.contains(where: { $0.id == currentAccountID }) {
            currentAccountID = accounts.first?.id ?? ""
        }
    }

    var current: XAccount? { accounts.first { $0.id == currentAccountID } }
    var official: XAccount? { accounts.first { $0.isOfficial } }

    // MARK: - Account persistence

    private func persistAccounts() {
        try? storage.saveCodable(accounts, as: accountsName)
        try? storage.saveCodable(currentAccountID, as: currentName)
    }

    /// 让官方账号始终跟随星寰实名档案（艺名 / 简介 / 头像）。
    func syncOfficialAccount() {
        let p = AgencyManager.shared.profile
        guard let i = accounts.firstIndex(where: { $0.isOfficial }) else { return }
        if !p.stageName.isEmpty { accounts[i].displayName = p.stageName }
        if !p.tagline.isEmpty { accounts[i].bio = p.tagline }
        if let av = p.avatarID { accounts[i].avatarAssetID = av }
        persistAccounts()
    }

    @discardableResult
    func createAccount(handle: String, displayName: String, bio: String = "",
                       isOfficial: Bool = false) -> XAccount {
        let clean = String(handle.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased().filter { $0.isLetter || $0.isNumber || $0 == "_" })
        let a = XAccount(id: UUID().uuidString,
                         handle: clean.isEmpty ? "user\(Int.random(in: 1000...9999))" : clean,
                         displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                             ? "新用户" : displayName,
                         bio: bio, isOfficial: isOfficial)
        accounts.append(a)
        currentAccountID = a.id
        persistAccounts()
        return a
    }

    func switchAccount(_ id: String) {
        guard accounts.contains(where: { $0.id == id }) else { return }
        currentAccountID = id
        persistAccounts()
    }

    func deleteAccount(_ id: String) {
        guard let a = accounts.first(where: { $0.id == id }), !a.isOfficial else { return }
        accounts.removeAll { $0.id == id }
        if currentAccountID == id { currentAccountID = accounts.first?.id ?? "" }
        persistAccounts()
    }

    func updateProfile(handle: String, displayName: String, bio: String) {
        guard let i = accounts.firstIndex(where: { $0.id == currentAccountID }) else { return }
        let clean = String(handle.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased().filter { $0.isLetter || $0.isNumber || $0 == "_" })
        accounts[i].displayName = displayName
        if !clean.isEmpty { accounts[i].handle = clean }
        accounts[i].bio = bio
        persistAccounts()
    }

    // MARK: - Interactions (per current account)

    private func mutateCurrent(_ block: (inout XAccount) -> Void) {
        guard let i = accounts.firstIndex(where: { $0.id == currentAccountID }) else { return }
        block(&accounts[i])
        persistAccounts()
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

    /// 付费买断：一个账号对同一套作品只付一次。成功后经星寰抽成入账。
    /// 返回实际分给星寰的金额；若已买断返回 0。
    @discardableResult
    func purchase(set: AgencyPublishSet) -> Double {
        guard set.isPaid, let a = current, !a.purchasedSetIDs.contains(set.id) else { return 0 }
        mutateCurrent { $0.purchasedSetIDs.append(set.id) }
        return AgencyManager.shared.creditFromX(setID: set.id, price: set.price)
    }

    func canView(set: AgencyPublishSet) -> Bool { !set.isPaid || isPurchased(set.id) }

    // MARK: - Search
    // 创作者范围：官方账号 + 用户自建账号（不凭空生成其他创作者）。
    func searchAccounts(_ q: String) -> [XAccount] {
        let key = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return accounts }
        return accounts.filter {
            $0.displayName.lowercased().contains(key) || $0.handle.lowercased().contains(key)
        }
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
