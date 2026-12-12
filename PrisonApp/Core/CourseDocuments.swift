import Foundation

/// All editable documents for the sex-education open class. Mirrors the
/// prison document system: management edits, sandbox persists, laptop receiver
/// writes back to the bundled source file so a rebuilt IPA carries edits.
struct CourseDocuments: Codable {
    var version: Int = 1
    var updatedAt: Date = Date()
    var topic: String = "拥抱成年——青春期健康与自我认知"
    var teachingGoal: String = "认识身体、尊重自我、建立健康边界意识"
    var lectureNotes: [String] = []
    var presentationGuide: [String] = []
    var rules: [String] = []
    var reflectionPrompts: [String] = []
    var completionNotice: String = "本堂性教育公开课已完成。"
    var certificateTitle: String = "性教育公开课教学记录"
    var certificateFooter: String = "本记录由本机生成 · 影像与数据加密存储"
}

extension CourseDocuments {
    static let `default` = CourseDocuments(
        teachingGoal: "认识身体、尊重自我、建立健康边界意识；以成年人模拟方式回顾青春期身心变化。",
        lectureNotes: [
            "导入：青春期身体变化与心理变化的基本规律。",
            "第一部分：自我介绍与个人边界的建立。",
            "第二部分：身体意象与自我接纳。",
            "第三部分：健康知识与自我保护。",
            "总结：尊重自己、尊重他人，遇到问题主动求助。"
        ],
        presentationGuide: [
            "系统指令：请面向镜头站好，开始五分钟个人展示。",
            "系统指令：按顺序介绍自己，展示准备的个人展示页。",
            "系统指令：五分钟展示结束后将进入正式授课。"
        ],
        rules: [
            "第一条　本课程为成年人模拟教学，所有参与者均为成年人。",
            "第二条　全程不得外部导入素材，所有影像须本人现场创作。",
            "第三条　授课期间需按流程完成问好、个人展示与正式讲解。",
            "第四条　全部影像仅存本机并加密，未经允许不得外传。"
        ],
        reflectionPrompts: [
            "本次授课的目标是否达成？",
            "个人展示环节是否自然、完整？",
            "讲解节奏与时间控制如何改进？",
            "有哪些内容需要在下一次教学中调整？"
        ]
    )
}
