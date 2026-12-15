import Foundation

/// Gods of the Celestial Church. All are adult female deities, ever-young.
struct CultGod: Codable, Identifiable, Hashable {
    var id: String
    var name: String          // European-style name
    var latin: String
    var title: String
    var vice: String
    // phase 2: explicit appetite
    var appetite: String
    var imageName: String
    var zone: CultZone
}

enum CultZone: String, Codable {
    case purity, chapel, corridor, sanctuary
    var title: String {
        switch self {
        case .purity: return "净土"
        case .chapel: return "祠堂"
        case .corridor: return "还愿长廊"
        case .sanctuary: return "圣殿"
        }
    }
}

/// A subordinate deity with an actual part of the body / rite under its care.
struct CultMinorGod: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var title: String
    var domain: String
    var rite: String
    var zone: CultZone
    /// Dedicated rite kind. Nil = generic veneration (pledge + countdown).
    var riteKind: MinorRiteKind?
}

enum MinorRiteKind: String, Codable {
    case chant        // 奥拉：口诵献词，逐字判定，错则诵罚
    case rearTurn     // 安娜莉丝：转身俯首，后庭审视
    case buttockBow   // 克露娜：转身背像俯身
    case genital      // 塞克莎：跪行袒露
    case breast       // 玛梅拉：袒露平举
    case socks        // 佩达：净足守袜
    case prideCapture // 傲慢专属随机摄照（主神仪式，非从神）
    case envyVideo    // 嫉妒专属观片（主神仪式）
}

/// A puzzle with a deterministic correct answer and a small built-in margin
/// of success (hints / retries). Puzzle type binds the penalty type.
struct CultPuzzle: Codable, Identifiable {
    var id: String
    var kind: PuzzleKind
    var prompt: String
    var options: [String]
    var answer: Int
    var hint: String
    var penalty: CultPenalty
}

enum PuzzleKind: String, Codable {
    case mirror     // 镜铭文
    case discern    // 辨神（设备上）
    case offering   // 贡品推算
    case envy       // 妒者之证
}

enum CultPenalty: String, Codable, CaseIterable {
    case slap       // 掌嘴
    case kneel      // 罚跪
    case stand      // 罚站（双脚）
    case disrobe    // 罚没（优先内层）
    case chant      // 诵罚
    var title: String {
        switch self {
        case .slap: return "掌嘴"
        case .kneel: return "罚跪"
        case .stand: return "罚站"
        case .disrobe: return "罚没"
        case .chant: return "诵罚"
        }
    }
}

struct CultDocuments: Codable {
    var version: Int = 1
    var updatedAt: Date = Date()

    var creed: String = """
    天体教 · Ordo Caelestis

    "天体"是裸体的美称。善是蒙眼的布，恶是唯一不欺人的真。
    六位永驻青春的成年女神俯视尘世，一眼看穿人身上的恶；衣衫遮蔽她们的目光，唯有赤身，方得瞻仰。
    人、万物皆以恶为本。修行不是洗净恶，而是承认恶、显露恶、献上恶。
    献恶非善，亦非善之伪。献恶是使恶由未证成已证：未证之恶如水中之影，风过即散；已证之恶如铭石之刻，历劫不磨。
    所急者非怕为恶——汝本已恶——所急者，怕汝之恶终身未得成形，空过此生，与未生同。
    足袜者，人与地之介也。地受诸恶，袜隔之，故袜为守净之器。唯面对执掌鞋袜的佩达神使，方可脱袜以示赤诚；其余诸神之前，袜不得脱——六大主神亦然。
    愿你脱下伪装，留袜立于净土，开始朝拜。
    """

    var gods: [CultGod] = CultDocuments.defaultGods
    var minorGods: [CultMinorGod] = CultDocuments.defaultMinorGods
    var puzzles: [CultPuzzle] = CultDocuments.defaultPuzzles

    static let defaultGods: [CultGod] = [
        CultGod(id: "hypocrisy", name: "维蕾娜", latin: "Domina Verena", title: "镜与蛇之后",
                vice: "伪善", appetite: "嗜看信徒边自慰边淫叫边念经书，享其表里不一之张力。",
                imageName: "god1.png", zone: .chapel),
        CultGod(id: "bewilderment", name: "艾芙琳", latin: "Domina Aveline", title: "迷径之后",
                vice: "迷茫", appetite: "嗜看信徒蒙眼掌嘴，五分钟之内反复宣罚，不知下一击何时落下。",
                imageName: "god2.png", zone: .chapel),
        CultGod(id: "lust", name: "莉桑德拉", latin: "Domina Lysandra", title: "明镜之后",
                vice: "色欲", appetite: "嗜看人自慰，执镜照出隐秘欲念，须于镜前自渎至其颔首。",
                imageName: "god3.png", zone: .chapel),
        CultGod(id: "greed", name: "奥蕾莉亚", latin: "Domina Aurelia", title: "金囊之后",
                vice: "贪婪", appetite: "嗜信徒一件贴身衣物以为上供；恶鞋与最外层之衣，皆所不取。",
                imageName: "god4.png", zone: .corridor),
        CultGod(id: "pride", name: "苏佩尔芭", latin: "Domina Superba", title: "高座之后",
                vice: "傲慢", appetite: "嗜抱腿卧躺，使肛门、私处、足部、脸部同框；三分钟内随机摄照留证，俯首露后者得近其身。",
                imageName: "god5.png", zone: .corridor),
        CultGod(id: "envy", name: "因维迪娅", latin: "Domina Invidia", title: "青眼之后",
                vice: "嫉妒", appetite: "嗜看信徒观看色情视频而双手背后、不得自慰；欲火内焚而不得泄，妒火即祭。",
                imageName: "god6.png", zone: .corridor),
    ]

    static let defaultMinorGods: [CultMinorGod] = [
        CultMinorGod(id: "sexa", name: "塞克莎", title: "性器女神", domain: "性器官",
                     rite: "跪行至像前，袒露受检视，口诵其名三遍。", zone: .chapel, riteKind: .genital),
        CultMinorGod(id: "analise", name: "安娜莉丝", title: "后庭女神", domain: "肛门",
                     rite: "以指定姿势转身礼拜，俯首不动，待其审视。", zone: .corridor, riteKind: .rearTurn),
        CultMinorGod(id: "aula", name: "奥拉", title: "口舌导师", domain: "口舌与祷词",
                     rite: "口诵献词，字字清晰，错一字则诵罚。", zone: .chapel, riteKind: .chant),
        CultMinorGod(id: "mamela", name: "玛梅拉", title: "胸乳女神", domain: "胸乳",
                     rite: "袒露行礼，双手平举，静候片刻。", zone: .chapel, riteKind: .breast),
        CultMinorGod(id: "cluna", name: "克露娜", title: "臀女神", domain: "臀部",
                     rite: "转身背像，俯身行礼。", zone: .corridor, riteKind: .buttockBow),
        CultMinorGod(id: "peda", name: "佩达", title: "足袜侍女 · 神使", domain: "足与袜（守净 · 人地之介）",
                     rite: "唯面对执掌鞋袜的佩达，方可脱袜以示赤诚；余时袜不得脱，足不触地。", zone: .purity, riteKind: .socks),
        CultMinorGod(id: "pudora", name: "普多拉", title: "羞耻女神", domain: "掌嘴之刑",
                     rite: "立于其牌位前自掌，语音计数，不得少。", zone: .corridor),
        CultMinorGod(id: "genuflexa", name: "根弗莱", title: "罚跪女神", domain: "跪罚之刑",
                     rite: "牌位前双膝跪定，计时方起。", zone: .corridor),
        CultMinorGod(id: "stasia", name: "斯塔西娅", title: "立罚女神", domain: "罚站之刑",
                     rite: "双脚立定、双手平举，定时不动；不单足。", zone: .corridor),
        CultMinorGod(id: "votiva", name: "沃蒂瓦", title: "记恶女神", domain: "记恶之册",
                     rite: "于长廊尽头默述自身之恶，由她记册。", zone: .corridor),
        CultMinorGod(id: "elara", name: "伊拉拉", title: "圣殿大祭司", domain: "终礼",
                     rite: "受六神审视，赐天体之印。", zone: .sanctuary),
        CultMinorGod(id: "spolia", name: "斯波莉娅", title: "战利品女神 · 贿印之主", domain: "裸照献礼与二维码之印",
                     rite: "发证前须上供至少三张裸照以贿之；她嗜看信徒裸照，阅毕大悦，赐二维码与分级证书。", zone: .sanctuary),
        CultMinorGod(id: "lucerna", name: "卢切尔娜", title: "香烛侍女", domain: "引路",
                     rite: "随烛引路，逐位朝拜。", zone: .purity),
    ]

    static let defaultPuzzles: [CultPuzzle] = [
        CultPuzzle(id: "p1", kind: .mirror,
                   prompt: "镜蛇卷有言：'蛇衔镜，镜破而影不破。'此句所指何义？",
                   options: ["衣为影之尘垢，裸为影之本体", "镜比蛇更真", "破镜者可免朝拜"],
                   answer: 0, hint: "想想影与衣，谁是本。", penalty: .slap),
        CultPuzzle(id: "p2", kind: .mirror,
                   prompt: "'恶无深浅，衣有厚薄。'故修行当如何？",
                   options: ["去衣亦去恶", "去衣而恶自见", "添衣以蔽恶"],
                   answer: 1, hint: "经曰：去衣不去恶。", penalty: .slap),
        CultPuzzle(id: "p3", kind: .discern,
                   prompt: "执镜照欲、令信徒自渎者是何神？",
                   options: ["维蕾娜", "莉桑德拉", "因维迪娅"],
                   answer: 1, hint: "明镜之后。", penalty: .kneel),
        CultPuzzle(id: "p4", kind: .discern,
                   prompt: "嗜看信徒蒙眼掌嘴者是何神？",
                   options: ["艾芙琳", "苏佩尔芭", "奥蕾莉亚"],
                   answer: 0, hint: "迷径之后。", penalty: .kneel),
        CultPuzzle(id: "p5", kind: .offering,
                   prompt: "贪婪之后所取之上供为何？",
                   options: ["鞋与外衣", "贴身内层衣物一件", "金银钱币"],
                   answer: 1, hint: "恶鞋与最外层，皆所不取。", penalty: .disrobe),
        CultPuzzle(id: "p6", kind: .offering,
                   prompt: "献上外衣与鞋，贪婪之后会如何？",
                   options: ["大悦", "不取", "免罚"],
                   answer: 1, hint: "她讨厌鞋与最外层的一切。", penalty: .disrobe),
        CultPuzzle(id: "p7", kind: .envy,
                   prompt: "因维迪娅所嗜之祭品为何？",
                   options: ["金银", "求而不得之妒火", "掌声"],
                   answer: 1, hint: "青眼之后爱看人相妒。", penalty: .stand),
        CultPuzzle(id: "p8", kind: .envy,
                   prompt: "受宠者在场时，信徒被命不得为何？",
                   options: ["不得触碰自己", "不得睁眼", "不得念经"],
                   answer: 0, hint: "她要看你只能看别人被爱抚。", penalty: .stand),
    ]
}

extension CultDocuments {
    /// Load edited documents from the sandbox, falling back to defaults.
    /// Single read path for all consumers. A stored/bundled document with
    /// empty gods or puzzles falls back to the built-in defaults, so the
    /// editor can never silently wipe the canon (custom scripture/gods).
    static func load(storage: StorageManager) -> CultDocuments {
        let defaults = CultDocuments()
        guard var d = try? storage.loadCodable(CultDocuments.self, name: "cult-documents") else {
            return defaults
        }
        if d.gods.isEmpty { d.gods = defaults.gods }
        if d.minorGods.isEmpty { d.minorGods = defaults.minorGods }
        if d.puzzles.isEmpty { d.puzzles = defaults.puzzles }
        if d.creed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { d.creed = defaults.creed }
        return d
    }
}
