import Foundation
import UIKit

/// 星寰娱乐 Stellaris Entertainment — pure simulation, adults only.
/// Simulated USDT payments, talent/private orders, rolling order feed with
/// rival bidders. All media goes into per-order albums.

enum DressingTier: String, Codable, CaseIterable {
    case barefoot = "赤脚"
    case nudeHips = "裸臀"          // 下半身一丝不挂（简称）
    case fullNude = "全裸"
    case fullNudeSocks = "全裸穿袜"

    var multiplier: Double {
        switch self {
        case .barefoot: return 1.0
        case .nudeHips: return 2.5
        case .fullNude: return 4.0
        case .fullNudeSocks: return 5.0
        }
    }
}

enum TalentType: String, Codable, CaseIterable {
    case normal = "普通才艺"
    case kneel = "罚跪"
    case slap = "掌嘴"
    case personalInfo = "报个人信息"
    case socksMouthMasturbate = "嘴叼袜自慰"
    case pantiesMouthMasturbate = "嘴叼内裤自慰"
    case bothMouthMasturbate = "嘴叼袜和内裤自慰"
    case legHugSameFrame = "抱腿卧姿（脸脚肛门性器官同屏）"
    case climax = "自慰到高潮"
    case edging = "寸止"

    var fee: Double {
        switch self {
        case .normal: return 5
        case .kneel: return 12
        case .slap: return 15
        case .personalInfo: return 8
        case .socksMouthMasturbate: return 35
        case .pantiesMouthMasturbate: return 38
        case .bothMouthMasturbate: return 50
        case .legHugSameFrame: return 80
        case .climax: return 45
        case .edging: return 55
        }
    }
}

enum MediaType: String, Codable, CaseIterable {
    case photo = "照片"
    case video = "视频"
    case both = "照片+视频"
    var multiplier: Double {
        switch self { case .photo: return 1.0; case .video: return 1.8; case .both: return 2.5 }
    }
}

enum OrderState: String, Codable {
    case available, takenByRival, accepted, completed
}

struct AgencyOrder: Codable, Identifiable {
    var id: String
    var zone: String                // "talent" or "private"
    var client: String
    var dressing: DressingTier
    var talents: [TalentType]
    var media: MediaType
    var photoCount: Int
    var videoSeconds: Int
    var price: Double               // simulated USDT
    var state: OrderState
    var createdAt: Date
    var albumID: String?            // created when accepted
    var rivalName: String?          // who snatched it

    var talentSummary: String {
        talents.isEmpty ? "无才艺" : talents.map { $0.rawValue }.joined(separator: "、")
    }
    var specSummary: String {
        "\(dressing.rawValue) · \(media.rawValue) · 照\(photoCount)张/片\(videoSeconds)秒"
    }
}

/// 个人档案：艺名 + 实名认证（个人信息、正脸照、裸照）。
/// 照片存本机独立相册，供个人中心展示（推特式主页）。
struct AgencyProfile: Codable {
    var stageName: String = ""
    var tagline: String = ""
    var verified: Bool = false
    var realName: String = ""
    var idNumber: String = ""
    var phone: String = ""
    var city: String = ""
    var birthday: String = ""
    var faceID: String? = nil          // locked after verification
    var nudeID: String? = nil          // locked after verification
    var avatarID: String? = nil        // editable
    var bannerID: String? = nil        // editable 页顶图
    var galleryIDs: [String] = []      // editable extra nudes
    var albumID: String = "agency-profile"
    var joinedAt: Date = Date()
}

/// 公开发行：无偿个人创作，以「一套」为单位，套内照片/视频数量不限。
struct AgencyPublishSet: Codable, Identifiable {
    var id: String
    var title: String
    var intro: String = ""          // 选填文字介绍，推特式正文展示
    var assetIDs: [String]
    var createdAt: Date
    var likes: Int = 0
    var isPaid: Bool = false        // 是否在 X 付费买断
    var price: Double = 0           // 买断价（模拟 USDT）
}

struct AgencyLedger: Codable, Identifiable {
    var id: String
    var orderID: String
    var amount: Double
    var zone: String
    var at: Date
    var note: String
}

/// 姓名池：客户油腻恶心/带性/匿名，同行淫荡。纯成人游戏模拟。
enum AgencyNames {
    static let client: [String] = [
        "油腻大叔王总", "戴金链子的胖哥", "口臭老张", "油腻中年李老板", "秃头色鬼陈总",
        "满身香水味的老王", "搓澡师傅赵哥", "县城暴发户刘总", "胖老板周哥", "酒气熏天的孙总",
        "匿名贵宾", "夜枭", "红桃K", "V君", "深渊", "蓝鲸", "无相",
        "想操你的老色鬼", "硬着来的周老板", "好色输入机器", "舔狗金主", "痴汉大叔",
        "刚离婚的饥渴男人", "半夜发消息的张哥", "要你看他自慰的王总", "喜欢闻袜子的陈先生",
        "专收裸照的刘老板", "粗细爱好者的赵哥", "变态收藏家", "老鸟阿明", "上头的网友",
        "喷欲火的陌生号", "匿名123", "匿名456", "VIP_8848", "金主爸爸", "代打老板",
        "急着射的男人", "深夜寂寞客", "饥渴难耐的老顾客", "点名要你舔的客人"
    ]
    static let rival: [String] = [
        "骚货小桃", "浪穴小丽", "饥渴的喵喵", "翘臀阿紫", "湿滑小美", "骚气娜娜",
        "撅臀求操的琪琪", "蜜桃穴小花", "浪叫乖乖", "欠操的琳琳", "翘腿骚妹婷婷", "欲火焚身的露露",
        "湿透的小雅", "大波浪骚姐姐", "巨乳骚货晴晴", "蜜臀翘翘", "撅着等操的娜娜", "粉穴小蕊",
        "风骚入骨的曼曼", "一刻也闲不住的婷婷", "浪里白条小娟", "翘臀摇摇", "会叫床的玲玲",
        "欠干的小妖精", "楼梯间湿身的薇薇", "腿张开就湿的琦琦", "撅屁股的安安", "穴痒难忍的楠楠",
        "喜欢被后入的彤彤", "玩弄自己到湿的瑶瑶", "欲求不满的薰薰", "浪荡小妖", "人偶小美",
        "随时开腿的乖乖", "翘着屁股求操的露", "湿滑小穴欢欢", "浪荡坏女孩", "风骚老板娘",
        "骚浪贱合集", "汁多肉嫩的小芸", "夜夜春宵的娜", "勾魂摄魄的小妖", "湿身诱惑晶晶"
    ]
}

/// 交付结果：正常付款，或客户赖账（贵单有概率白干）。
enum DeliveryResult {
    case paid(Double)
    case defaulted(expected: Double)

    var message: String {
        switch self {
        case .paid(let a): return String(format: "交付完成，%.0f USDT 已入账", a)
        case .defaulted(let e): return String(format: "客户赖账！交付了却一分未得（本应 %.0f USDT）", e)
        }
    }
    var isDefault: Bool {
        if case .defaulted = self { return true }
        return false
    }
}

final class AgencyManager: ObservableObject {
    static let shared = AgencyManager()
    private let storage = StorageManager.shared
    private let ordersName = "agency-orders"
    private let ledgerName = "agency-ledger"
    private let profileName = "agency-profile"
    private let publishName = "agency-publishes"
    private let inProgressName = "agency-in-progress"

    @Published var orders: [AgencyOrder] = []
    @Published var ledger: [AgencyLedger] = []
    @Published var profile: AgencyProfile = AgencyProfile()
    @Published var publishes: [AgencyPublishSet] = []

    private init() {
        orders = (try? storage.loadCodable([AgencyOrder].self, name: ordersName)) ?? []
        ledger = (try? storage.loadCodable([AgencyLedger].self, name: ledgerName)) ?? []
        profile = (try? storage.loadCodable(AgencyProfile.self, name: profileName)) ?? AgencyProfile()
        publishes = (try? storage.loadCodable([AgencyPublishSet].self, name: publishName)) ?? []

        // 任何意外中断（杀进程/崩溃/被系统回收）都视为弃单，不可补救：
        // 上次接单时写入的 in-progress 标记还在，说明没走到交付或正常放弃。
        if let interruptedID = try? storage.loadCodable(String.self, name: inProgressName),
           !interruptedID.isEmpty {
            if let idx = orders.firstIndex(where: { $0.id == interruptedID && $0.state == .accepted }) {
                let penalty = (orders[idx].price * 0.2).rounded()
                orders[idx].state = .takenByRival
                orders[idx].rivalName = "意外中断弃单（已扣违约金）"
                chargePenalty(penalty)
                persistOrders()
            }
            clearInProgress()
        }
    }

    var balance: Double { ledger.reduce(0) { $0 + $1.amount } }
    var talentIncome: Double { ledger.filter { $0.zone == "talent" }.reduce(0) { $0 + $1.amount } }
    var privateIncome: Double { ledger.filter { $0.zone == "private" }.reduce(0) { $0 + $1.amount } }

    private func setInProgress(_ id: String) { try? storage.saveCodable(id, as: inProgressName) }
    private func clearInProgress() {
        try? FileManager.default.removeItem(at: storage.indexURLForDelete(inProgressName))
    }

    private func persistOrders() { try? storage.saveCodable(orders, as: ordersName) }
    private func persistLedger() { try? storage.saveCodable(ledger, as: ledgerName) }

    /// 才艺区：便宜，穿衣，按数量种类计价的极低价。
    @discardableResult
    func createTalentOrder(dressing: DressingTier, talents: [TalentType], media: MediaType,
                           photoCount: Int, videoSeconds: Int) -> AgencyOrder {
        let price = price(dressing: dressing, talents: talents, media: media,
                          photoCount: photoCount, videoSeconds: videoSeconds, zone: "talent")
        let o = AgencyOrder(
            id: "T-\(UUID().uuidString.prefix(8))", zone: "talent",
            client: "客户-\(Int.random(in: 1000...9999))",
            dressing: dressing, talents: talents, media: media,
            photoCount: photoCount, videoSeconds: videoSeconds,
            price: price, state: .accepted, createdAt: Date()
        )
        orders.insert(o, at: 0)
        let albumID = "agency-\(o.id)"
        if var idx = orders.firstIndex(where: { $0.id == o.id }) {
            orders[idx].albumID = albumID
            ensureAlbum(id: albumID, name: "才艺订单 \(o.id) · \(o.price) USDT", sessionID: o.id)
        }
        credit(order: o, note: "才艺区报酬")
        persistOrders()
        return orders.first(where: { $0.id == o.id })!
    }

    /// 私密区随机订单生成（价格普遍很贵）。
    @discardableResult
    func generatePrivateOrder() -> AgencyOrder {
        let dressing = DressingTier.allCases.randomElement()!
        let allTalents = TalentType.allCases
        let count = Int.random(in: 1...3)
        var picked: [TalentType] = []
        while picked.count < count, let t = allTalents.randomElement() {
            if !picked.contains(t) { picked.append(t) }
        }
        let media = MediaType.allCases.randomElement()!
        let photos = media == .video ? 0 : Int.random(in: 1...8)
        let seconds = media == .photo ? 0 : Int.random(in: 10...180)
        let price = price(dressing: dressing, talents: picked, media: media,
                          photoCount: photos, videoSeconds: seconds, zone: "private")
        let o = AgencyOrder(
            id: "P-\(UUID().uuidString.prefix(8))", zone: "private",
            client: AgencyNames.client.randomElement()!,
            dressing: dressing, talents: picked, media: media,
            photoCount: photos, videoSeconds: seconds,
            price: price, state: .available, createdAt: Date()
        )
        orders.insert(o, at: 0)
        if orders.count > 60 { orders.removeLast(orders.count - 60) }
        persistOrders()
        return o
    }

    /// 计价：私密区整体乘 8，才艺区极低价。
    private func price(dressing: DressingTier, talents: [TalentType], media: MediaType,
                       photoCount: Int, videoSeconds: Int, zone: String) -> Double {
        let talentFee = talents.reduce(0) { $0 + $1.fee }
        let base = (20 + 40 * dressing.multiplier + talentFee) * media.multiplier
        let qty = Double(photoCount) * 3 + Double(videoSeconds) * 0.5
        let raw = base + qty
        return zone == "private" ? (raw * 8).rounded() : (raw * 0.3).rounded()
    }

    /// 模拟脚本用户抢单：随机把若干可抢订单标记为被抢。
    @discardableResult
    func rivalSnatch() -> AgencyOrder? {
        let available = orders.filter { $0.zone == "private" && $0.state == .available }
        guard let target = available.randomElement(),
              let i = orders.firstIndex(where: { $0.id == target.id }) else { return nil }
        orders[i].state = .takenByRival
        orders[i].rivalName = AgencyNames.rival.randomElement()!
        persistOrders()
        return orders[i]
    }

    /// 玩家抢单成功：建相册并记账。
    func accept(orderID: String) -> AgencyOrder? {
        // 未实名不能真正接单；UI 有门禁，这里再兜一层。
        guard verified else { return nil }
        guard let i = orders.firstIndex(where: { $0.id == orderID }),
              orders[i].state == .available else { return nil }
        orders[i].state = .accepted
        let albumID = "agency-\(orderID)"
        orders[i].albumID = albumID
        ensureAlbum(id: albumID, name: "私密订单 \(orderID) · \(orders[i].price) USDT", sessionID: orderID)
        let accepted = orders[i]
        // 抢单不付钱。报酬只在交付完成后结算。
        persistOrders()
        setInProgress(orderID)
        return accepted
    }

    /// 交付后才结算。高价单有概率赖账：影像照收，报酬为零。
    func complete(orderID: String) -> DeliveryResult? {
        guard let i = orders.firstIndex(where: { $0.id == orderID }) else { return nil }
        clearInProgress()
        let order = orders[i]
        orders[i].state = .completed
        persistOrders()

        // 贵单（≥800 USDT）25% 概率赖账；越贵概率略升，封顶 45%。
        if order.price >= 800 {
            var chance = min(0.45, 0.25 + (order.price - 800) / 40000)
            if Double.random(in: 0...1) < chance {
                return .defaulted(expected: order.price)
            }
        }
        credit(order: order, note: "私密区交付结算")
        return .paid(order.price)
    }

    private func persistProfile() { try? storage.saveCodable(profile, as: profileName) }

    func setStageName(_ name: String) {
        profile.stageName = name
        persistProfile()
    }
    func setTagline(_ text: String) {
        profile.tagline = text
        persistProfile()
    }

    var displayName: String { profile.stageName.isEmpty ? "未设艺名" : profile.stageName }

    func saveVerification(name: String, id: String, phone: String, city: String,
                          birthday: String, faceID: String, nudeID: String) {
        profile.realName = name
        profile.idNumber = id
        profile.phone = phone
        profile.city = city
        profile.birthday = birthday
        profile.faceID = faceID
        profile.nudeID = nudeID
        profile.verified = true
        persistProfile()
        ensureAlbum(id: profile.albumID, name: "星寰娱乐 · 实名认证档案", sessionID: "profile")
    }

    var verified: Bool { profile.verified }

    var profileFaceImage: UIImage? {
        guard let id = profile.faceID else { return nil }
        return decryptedImage(id)
    }
    var profileNudeImage: UIImage? {
        guard let id = profile.nudeID else { return nil }
        return decryptedImage(id)
    }

    func imageForAsset(_ id: String) -> UIImage? { decryptedImage(id) }

    private func decryptedImage(_ id: String) -> UIImage? {
        let all = AlbumManager.shared.albums
        // 正常路径：直接从相册 roster 命中。
        if let album = all.first(where: { $0.assetIDs.contains(id) }),
           let a = AlbumManager.shared.assets(in: album.id).first(where: { $0.id == id }),
           let key = try? CryptoManager.shared.albumKey(for: album.id),
           let d = try? CryptoManager.shared.open(
               Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key
           ), let img = UIImage(data: d) { return img }
        // 兜底：旧版实名拍照时相册尚未建立，assetID 没进任何 roster，
        // 但 asset 索引与密文仍在磁盘。遍历相册按 asset.<id> 索引找回并解密。
        for album in all {
            guard let a = try? storage.loadCodable(MediaAsset.self, name: "asset.\(id)", albumID: album.id),
                  let key = try? CryptoManager.shared.albumKey(for: album.id, create: false),
                  let d = try? CryptoManager.shared.open(
                      Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key
                  ), let img = UIImage(data: d) else { continue }
            return img
        }
        return nil
    }

    /// 才艺区：不接单，直接按数量计价入账。
    func directPayout(amount: Double, note: String) {
        ledger.insert(AgencyLedger(id: UUID().uuidString, orderID: "T-\(UUID().uuidString.prefix(8))",
                                   amount: amount.rounded(), zone: "talent",
                                   at: Date(), note: note), at: 0)
        persistLedger()
    }

    private func credit(order: AgencyOrder, note: String) {
        ledger.insert(AgencyLedger(id: UUID().uuidString, orderID: order.id,
                                   amount: order.price, zone: order.zone,
                                   at: Date(), note: note), at: 0)
        persistLedger()
    }

    /// X（互动式相册）付费买断的分成入账：平台抽成 30%，其余 70% 计入星寰余额。
    /// 每个账号对同一套作品只能买断一次，由 XManager 保证幂等；这里只负责入账。
    @discardableResult
    func creditFromX(setID: String, price: Double) -> Double {
        let commissionRate = 0.30
        let net = (price * (1 - commissionRate) * 100).rounded() / 100
        ledger.insert(AgencyLedger(id: UUID().uuidString,
                                   orderID: "X-\(setID.prefix(8))",
                                   amount: net, zone: "publish", at: Date(),
                                   note: "X 买断分成（平台抽成30%后）"), at: 0)
        persistLedger()
        return net
    }

    private func ensureAlbum(id: String, name: String, sessionID: String) {
        AlbumManager.shared.ensureAlbum(
            id: id, name: name, startTime: Date(), sessionID: sessionID, owner: .agency
        )
        _ = try? CryptoManager.shared.albumKey(for: id)
    }

    var agencyAlbums: [ExamAlbum] {
        AlbumManager.shared.albums.filter { $0.owner == .agency }.sorted { $0.startTime > $1.startTime }
    }

    /// 违约金：余额扣为负时触发强制素材义务。
    func chargePenalty(_ amount: Double) {
        ledger.insert(AgencyLedger(id: UUID().uuidString,
                                   orderID: "PENALTY-\(UUID().uuidString.prefix(6))",
                                   amount: -amount, zone: "private", at: Date(),
                                   note: "弃单违约金"), at: 0)
        persistLedger()
    }
    var debtOwed: Bool { balance < 0 }

    /// 弃单：标记订单为放弃并扣违约金（订单价的 20%）。
    @discardableResult
    func abandon(orderID: String) -> Double {
        guard let i = orders.firstIndex(where: { $0.id == orderID }) else { return 0 }
        clearInProgress()
        let penalty = (orders[i].price * 0.2).rounded()
        orders[i].state = .takenByRival
        orders[i].rivalName = "已弃单（扣违约金）"
        persistOrders()
        chargePenalty(penalty)
        return penalty
    }

    /// 个人中心可编辑项（原有正脸/裸照锁死，仅这三项可改）。
    func setAvatar(_ id: String?) { profile.avatarID = id; persistProfile() }
    func setBanner(_ id: String?) { profile.bannerID = id; persistProfile() }
    func addGallery(_ id: String) {
        if !profile.galleryIDs.contains(id) { profile.galleryIDs.append(id); persistProfile() }
    }
    func removeGallery(_ id: String) {
        profile.galleryIDs.removeAll { $0 == id }; persistProfile()
    }

    /// 公开发行：一整套为单位，套内自由数量，无偿。
    func createPublishSet(title: String, intro: String = "", assetIDs: [String],
                          isPaid: Bool = false, price: Double = 0) {
        let set = AgencyPublishSet(id: UUID().uuidString, title: title, intro: intro,
                                   assetIDs: assetIDs, createdAt: Date(),
                                   isPaid: isPaid, price: price)
        publishes.insert(set, at: 0)
        try? storage.saveCodable(publishes, as: publishName)
        clearInProgress()
    }
    func deletePublishSet(_ set: AgencyPublishSet) {
        publishes.removeAll { $0.id == set.id }
        try? storage.saveCodable(publishes, as: publishName)
    }
    func likePublishSet(_ set: AgencyPublishSet) {
        guard let i = publishes.firstIndex(where: { $0.id == set.id }) else { return }
        publishes[i].likes += 1
        try? storage.saveCodable(publishes, as: publishName)
    }
    func publishAssets(_ set: AgencyPublishSet) -> [MediaAsset] {
        set.assetIDs.compactMap { id in
            let all = AlbumManager.shared.albums
            guard let album = all.first(where: { $0.assetIDs.contains(id) }),
                  let a = AlbumManager.shared.assets(in: album.id).first(where: { $0.id == id }) else { return nil }
            return a
        }
    }

    /// 清空本 App 全部记录：订单、账本、档案与对应相册。
    func resetAll() {
        for a in agencyAlbums { AlbumManager.shared.deleteAlbum(id: a.id) }
        AlbumManager.shared.deleteAlbum(id: profile.albumID)
        orders = []
        ledger = []
        publishes = []
        profile = AgencyProfile()
        persistOrders()
        persistLedger()
        persistProfile()
        try? storage.saveCodable(publishes, as: publishName)
    }

    func deleteOrder(_ order: AgencyOrder) {
        if let aid = order.albumID { AlbumManager.shared.deleteAlbum(id: aid) }
        orders.removeAll { $0.id == order.id }
        persistOrders()
    }
}
