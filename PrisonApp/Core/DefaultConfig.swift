import Foundation

extension SystemConfig {
    /// Built-in examination protocol. Doctor console can edit every field;
    /// edits are persisted and synced to the laptop on next network access.
    ///
    /// 播报统一采用「系统指令 / 编号 / 保持 / 记录」的机器式口令，
    /// 便于语音合成与字幕同步，语气客观、正式、无口语化铺垫。
    static let `default` = SystemConfig(
        version: 2,
        items: [
            CheckItem(
                id: "height", name: "身高", category: "基础体征",
                summary: "系统执行直立身高测量。受检者需完全暴露躯干，记录晨间与晚间差异，评估骨骼发育与体态。",
                minVideoSeconds: 300, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "h1", title: "系统指令 01 · 测量就位", instruction: "系统指令：请面向镜头自然站立，双脚并拢，脚跟、臀部、肩胛骨与后脑紧贴测量板。全身裸露，不得遮挡躯干。保持姿势，系统开始计时。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "h2", title: "系统指令 02 · 直立测量", instruction: "系统指令：维持身体挺直，双眼平视前方，深吸气后缓慢呼气。禁止踮脚、低头或用手遮挡任何部位。系统正在记录躯干线条。", holdSeconds: 90, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "h3", title: "系统指令 03 · 侧面观察", instruction: "系统指令：缓慢转向右侧 ninety 度，展示脊柱生理曲线与站立姿态。确保侧面轮廓完全暴露于镜头范围。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "h4", title: "系统指令 04 · 转身复测", instruction: "系统指令：转向左侧，再次展示侧位体态，随后回到正面站定。保持裸露状态，等待系统确认音。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 0
            ),
            CheckItem(
                id: "weight", name: "体重", category: "基础体征",
                summary: "系统执行体重与体脂分布测量。受检者全裸赤足上秤，配合身高计算 BMI，记录呼吸起伏。",
                minVideoSeconds: 300, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "w1", title: "系统指令 01 · 赤足上秤", instruction: "系统指令：请赤足平稳站上体重秤中央，双脚平均受力，双手自然垂于身体两侧。身体保持裸露，无任何遮蔽。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "w2", title: "系统指令 02 · 静态读数", instruction: "系统指令：保持绝对静止，平稳呼吸，等待数值锁定。禁止晃动、说话或用手扶任何物体。系统采集中。", holdSeconds: 90, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "w3", title: "系统指令 03 · 正面体态", instruction: "系统指令：正面朝向镜头，双手自然下垂，完整展示胸腹与四肢脂肪分布。不得收腹或遮挡。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "w4", title: "系统指令 04 · 背面体态", instruction: "系统指令：缓慢转身背向镜头，展示背部与臀部轮廓。保持全裸，随后转回正面。本项结束。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 1
            ),
            CheckItem(
                id: "ent", name: "耳鼻喉", category: "五官",
                summary: "系统执行五官 sequential 观察。受检者上身裸露，依次暴露耳廓、外耳道、鼻腔、咽喉与颈部。",
                minVideoSeconds: 300, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "e1", title: "系统指令 01 · 左耳", instruction: "系统指令：将左侧耳廓对准镜头，用手向后上方牵拉耳廓，充分暴露外耳道口。保持不动，系统记录。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "e2", title: "系统指令 02 · 右耳", instruction: "系统指令：切换至右侧，同样牵拉耳廓展示外耳道，确保耳屏与耳甲腔完整入镜。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "e3", title: "系统指令 03 · 鼻腔", instruction: "系统指令：面向镜头，头部微后仰，用手指轻扶鼻尖向上，展示两侧鼻腔内部，缓慢吸气与呼气。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "e4", title: "系统指令 04 · 咽喉", instruction: "系统指令：张大嘴发“啊”，舌尖自然放平，充分暴露咽部与扁桃体区域。维持十秒后放松。", holdSeconds: 50, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "e5", title: "系统指令 05 · 颈部", instruction: "系统指令：抬头并左右转头，展示颈部前方与两侧，保持上身裸露，观察甲状腺区域有无肿大。", holdSeconds: 40, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 2
            ),
            CheckItem(
                id: "foot", name: "足部", category: "四肢",
                summary: "系统执行足部检查。受检者全裸，仅可保留袜子之外的遮蔽按指令解除，展示足背、足底、趾甲与足弓。",
                minVideoSeconds: 300, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "f1", title: "系统指令 01 · 足背", instruction: "系统指令：坐稳，将双脚抬起脚背朝向镜头，左右各停留，展示趾甲颜色与足背皮肤。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "f2", title: "系统指令 02 · 足底", instruction: "系统指令：翻转脚掌让足底正对镜头，充分展示足弓弧度、足跟与跖骨球部位。", holdSeconds: 80, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "f3", title: "系统指令 03 · 趾缝", instruction: "系统指令：逐一分开脚趾，让镜头看清趾缝，观察有无糜烂、脱皮或真菌感染改变。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "f4", title: "系统指令 04 · 站立足弓", instruction: "系统指令：站立，双脚与肩同宽，展示负重状态下的足弓与踝关节，随后踮脚再放下。", holdSeconds: 80, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 3
            ),
            CheckItem(
                id: "anal", name: "肛门", category: "隐私部位",
                summary: "系统执行肛周检查。分两个体位观察肛周皮肤、括约肌张力与有无痔、裂、瘘、脱垂。全程单人独立完成，暴露要求最高。",
                minVideoSeconds: 780, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "a1", title: "系统指令 01 · 体位准备", instruction: "系统指令：在铺好一次性垫的平面上就位，解开全部衣物，确保下半身完全裸露。检查以观察为主，如有强烈不适请立即中止。", holdSeconds: 60, requiresPhoto: true, photoCount: 1),
                    CheckStep(id: "a2", title: "系统指令 02 · 抱腿卧躺位", instruction: "系统指令：仰卧，双手抱住双膝向胸前收拢，双腿完全打开，充分暴露肛周。保持该姿势，缓慢正常呼吸，系统开始记录。", holdSeconds: 300, requiresPhoto: true, photoCount: 4),
                    CheckStep(id: "a3", title: "系统指令 03 · 卧躺细节展示", instruction: "系统指令：维持抱腿开腿姿势，用手轻轻分开臀部，让镜头完整看到肛周皮肤与皱褶，观察有无外痔、裂口或肿物。", holdSeconds: 180, requiresPhoto: true, photoCount: 4),
                    CheckStep(id: "a4", title: "系统指令 04 · 转换跪姿", instruction: "系统指令：缓慢转为背部朝向镜头的跪姿，双膝分开与肩同宽，胸部贴近床面，臀部自然抬高。保持开腿跪姿。", holdSeconds: 120, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "a5", title: "系统指令 05 · 背身跪姿观察", instruction: "系统指令：保持背身开腿跪姿并撅起臀部，双手向后充分分开臀部，让镜头从后方完整观察肛门状态与括约肌情况。", holdSeconds: 300, requiresPhoto: true, photoCount: 4),
                    CheckStep(id: "a6", title: "系统指令 06 · 收尾", instruction: "系统指令：从开腿跪姿缓慢恢复站立，整理衣物。肛周检查记录完成，等待医生工作站确认。", holdSeconds: 60, requiresPhoto: true, photoCount: 1),
                ],
                isEnabled: true, sortIndex: 4
            ),
            CheckItem(
                id: "genital", name: "性器官", category: "隐私部位",
                summary: "系统执行两性外生殖器观察与性能力评估。全程单人独立完成，暴露程度最高，含自慰状态下的功能记录。",
                minVideoSeconds: 600, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "g0", title: "系统指令 01 · 体位说明", instruction: "系统指令：面向镜头站立或开腿跪姿，双腿充分分开。本项暴露要求最高，仅做外观与功能观察，若感到不适请立即停止。", holdSeconds: 60, requiresPhoto: true, photoCount: 1),
                    CheckStep(id: "g1", title: "系统指令 02 · 整体观察", instruction: "系统指令：正对镜头，女性请用手充分分开大阴唇展示大小阴唇、阴蒂及阴道口周围；男性请将阴茎与阴囊完全暴露，向上托起展示整体外观与勃起前状态。", holdSeconds: 90, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "g2", title: "系统指令 03 · 皮肤黏膜细节", instruction: "系统指令：靠近镜头，确保灯光充分照亮，展示皮肤与黏膜颜色，观察有无红斑、丘疹、溃疡、白斑或赘生物。保持开腿姿势。", holdSeconds: 80, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "g3", title: "系统指令 04 · 分泌物与开口", instruction: "系统指令：用指尖轻拭并展示分泌物性状（颜色、量、外观），男性请上翻包皮展示冠状沟与尿道口。系统记录。", holdSeconds: 70, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "g4", title: "系统指令 05 · 腹股沟与周边", instruction: "系统指令：将镜头移向两侧腹股沟，咳嗽或轻微用力，展示有无包块或膨出，随后回到正面。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "g5", title: "系统指令 06 · 性能力评估准备", instruction: "系统指令：进入性功能评估阶段。请保持全身裸露与开腿姿势，镜头需同时覆盖面部表情与下半身。系统提示：本步骤需通过自慰方式使生殖器官进入充血与勃起状态，以便记录反应能力。", holdSeconds: 90, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "g6", title: "系统指令 07 · 勃起反应记录", instruction: "系统指令：请进行自慰刺激，使阴茎充分勃起（女性为阴蒂与外阴充血状态）。保持动作在镜头范围内，系统记录勃起角度、硬度维持时间与反应速度。", holdSeconds: 150, requiresPhoto: true, photoCount: 4),
                    CheckStep(id: "g7", title: "系统指令 08 · 功能维持与收尾", instruction: "系统指令：维持勃起状态三十秒，系統采集侧面与正面图像。随后停止刺激，记录消退时间。性器官检查完成，整理衣物，等待医生工作站确认。", holdSeconds: 120, requiresPhoto: true, photoCount: 4),
                ],
                isEnabled: true, sortIndex: 5
            ),
            CheckItem(
                id: "surgery", name: "外科", category: "运动系统",
                summary: "系统随机下发动作指令序列，检查关节活动度、肌力、平衡与协调性。每个动作之间预留缓冲时间，受检者全程裸露。",
                minVideoSeconds: 480, requiresNudity: true, socksPermitted: true,
                steps: [
                    CheckStep(id: "s1", title: "系统指令 01 · 立正与旋转", instruction: "系统指令：站直，双臂自然下垂，按口令向左转、向右转，展示躯干旋转幅度。全身裸露，动作到位后保持两秒。", holdSeconds: 45, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "s2", title: "系统指令 02 · 上肢活动", instruction: "系统指令：依次完成双臂前平举、侧平举、上举，然后双手背后交叉。每个动作停留两秒，系统逐项记录。", holdSeconds: 60, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "s3", title: "系统指令 03 · 下肢活动", instruction: "系统指令：原地高抬腿十次，随后左腿、右腿分别向后踢腿。保持平衡，裸露状态下关节活动需完整入镜。", holdSeconds: 60, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "s4", title: "系统指令 04 · 深蹲", instruction: "系统指令：双脚与肩同宽，缓慢下蹲至大腿与地面平行，再站起，重复五次。膝盖禁止内扣，系统记录下肢肌力。", holdSeconds: 60, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "s5", title: "系统指令 05 · 平衡与协调", instruction: "系统指令：单脚站立十秒后换脚，随后闭眼原地踏步。展示平衡能力，禁止扶持任何物体。", holdSeconds: 60, requiresPhoto: true, photoCount: 2),
                    CheckStep(id: "s6", title: "系统指令 06 · 床上动作", instruction: "系统指令：在床上平躺，完成仰卧起坐三次，随后俯卧做小燕飞三次，展示腰背肌力。", holdSeconds: 75, requiresPhoto: true, photoCount: 3),
                    CheckStep(id: "s7", title: "系统指令 07 · 开腿跪姿缓冲", instruction: "系统指令：转为开腿跪姿，双膝分开，胸部贴床，臀部抬高，调整呼吸。随机动作序列即将下发，请保持该姿势待命。", holdSeconds: 90, requiresPhoto: true, photoCount: 2),
                ],
                isEnabled: true, sortIndex: 6
            ),
        ],
        privacyPolicy: """
        隐私政策与数据承诺

        1. 本应用全部照片、视频与缩略图仅保存在本机沙箱内，不会自动上传、不会自动备份、不会流出 App。仅在你手动点击"导出"报告长图或短图、或手动点击"送到维兰德"时，才会把报告交给你自己选择的目标。联网备份功能只传输配置文字、ID 与计数、报告文字，绝不传输影像字节、文件名或个人身份信息，也绝不传输任何解密密钥。
        2. 所有照片、视频、缩略图、报告与签名均使用 AES-256-GCM 逐块真加密；密钥存放于系统钥匙串，标记为“仅本机、解锁后可用”，不会同步或迁移。
        3. 影像在播放时按需解密到内存，不在磁盘留下明文缓存；播放结束即安全擦除临时文件。
        4. 删除相册会先销毁该相册的数据密钥（加密擦除），再覆写并删除所有文件，同时取消正在进行的体检，各端同步移除。
        5. 进入体检中心与报告中心无需密码；退出这两个模块时需要密钥或生物识别验证，且可随时取消并留在当前模块。
        6. 你可以随时导出自己的全部数据；本应用不会在未经你确认的情况下联网传输任何影像。
        """,
        complianceText: """
        体检合规与知情同意

        · 本次检查为自愿参与的个人健康自查，你可以随时中止。
        · 检查全程由本人独立完成，影像仅用于生成个人报告。
        · 请如实填写个人信息，确保影像清晰、完整，以便医生工作站作出准确判断。
        · 检查结果不构成医疗诊断；如有异常，请前往正规医疗机构就诊。
        · 未满法定成年年龄者禁止使用本应用。
        · 所有影像为高度敏感个人信息，请妥善保管设备与密钥。
        """,
        guidanceVoice: "zh-CN",
        updatedAt: Date()
    )
}
