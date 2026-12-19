import SwiftUI

/// Full prison intake procedure. Camera + microphone stay live throughout;
/// only designated stages record. Every step is voiced and shows a guidance
/// overlay that is drawn on screen but never burned into recorded frames.
enum IntakeStage: Int, CaseIterable {
    case rules = 0, personal, undress, clothesPrep, clothesShoot, nudePrep,
         nudeShoot, exam, storage, defense, complete

    /// Persisted in ExamStatus so an interrupted intake can resume.
    var status: ExamStatus {
        switch self {
        case .rules: return .itemSelection
        case .personal: return .personalInfo
        case .undress, .clothesPrep: return .dressing
        case .clothesShoot, .nudePrep, .nudeShoot: return .undressing
        case .exam: return .inProgress
        case .storage: return .waiting
        case .defense: return .awaitingDoctor
        case .complete: return .completed
        }
    }

    init(status: ExamStatus) {
        switch status {
        case .itemSelection: self = .rules
        case .personalInfo: self = .personal
        case .dressing: self = .undress
        case .undressing: self = .clothesShoot
        case .inProgress: self = .exam
        case .waiting: self = .storage
        case .awaitingDoctor: self = .defense
        case .completed, .cancelled: self = .complete
        default: self = .rules
        }
    }

    var title: String {
        switch self {
        case .rules: return "监规阅读"
        case .personal: return "个人信息与正脸"
        case .undress: return "脱衣准备"
        case .clothesPrep: return "衣物摆放准备"
        case .clothesShoot: return "衣物拍摄"
        case .nudePrep: return "裸体拍摄准备"
        case .nudeShoot: return "裸体四角度拍摄"
        case .exam: return "基础入监检查"
        case .storage: return "物品寄存"
        case .defense: return "答辩"
        case .complete: return "程序完成"
        }
    }
}

struct IntakeCoordinatorView: View {
    @EnvironmentObject var albums: AlbumManager
    @State private var stage: IntakeStage = .rules
    @State private var session: ExamSession?
    @State private var personalInfo = PersonalInfo(
        fullName: "", gender: "", birthDate: Date(), idNumber: "", phone: "",
        height: "", weight: "", allergies: "", notes: ""
    )
    @State private var faceTaken = false
    @State private var inventory: [String: Bool] = [:]
    @State private var assetIDs: [String] = []
    @State private var showLanding = true
    @State private var unfinished: ExamSession?

    private var docs: PrisonDocuments { albums.documents }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if showLanding {
                IntakeLandingView(start: start, resume: resume, unfinished: unfinished)
                    .onAppear { refreshUnfinished() }
            } else {
                VStack(spacing: 0) {
                    progressBar
                    stageView
                }
                .onDisappear { GuidanceManager.shared.stop() }
            }
        }
    }

    private var progressBar: some View {
        HStack(spacing: 5) {
            ForEach(IntakeStage.allCases, id: \.self) { s in
                RoundedRectangle(cornerRadius: 2)
                    .fill(s.rawValue <= stage.rawValue ? Theme.accent : Theme.surface2)
                    .frame(height: 4)
            }
        }
        .padding(.horizontal, 16).padding(.top, 10)
    }

    @ViewBuilder
    private var stageView: some View {
        switch stage {
        case .rules:
            RulesView(lines: docs.rules) { advance(.personal) }
        case .personal:
            IntakePersonalView(info: $personalInfo, faceTaken: $faceTaken, albumID: session?.albumID ?? "") {
                guard let s = session else { return }
                var u = s; u.personalInfo = personalInfo; u.status = .personalInfo
                albums.updateSession(u); session = u
                advance(.undress)
            }
        case .undress:
            TimedInstructionView(
                title: "脱衣准备", seconds: 60,
                lines: docs.stages["intake"] ?? [],
                buttonTitle: "已脱下全部衣物并摆放，下一步"
            ) { advance(.clothesPrep) }
        case .clothesPrep:
            TimedInstructionView(
                title: "衣物摆放准备", seconds: 60,
                lines: docs.stages["prep"] ?? [],
                buttonTitle: "准备完成，开始拍摄衣物"
            ) { advance(.clothesShoot) }
        case .clothesShoot:
            // 自主拍照上传：后置摄像头、不限张数、拍完点完成即继续。
            ManualPhotoUploadView(
                title: "衣物拍摄", albumID: session?.albumID ?? "",
                checkItemID: "inventory",
                hint: "请用后置摄像头逐件拍摄脱下的衣物，张数不限，拍完点“完成”继续。",
                buttonTitle: "完成，继续下一步"
            ) { ids in assetIDs.append(contentsOf: ids); advance(.nudePrep) }
        case .nudePrep:
            TimedInstructionView(
                title: "裸体拍摄准备", seconds: 60,
                lines: ["系统指令：请站到指定位置，正面朝向镜头，双手自然下垂。",
                        "系统指令：一分钟后开始四角度自动连拍，请保持姿势。"],
                buttonTitle: "准备完成，开始拍摄"
            ) { advance(.nudeShoot) }
        case .nudeShoot:
            NudeBurstView(albumID: session?.albumID ?? "", lines: docs.stages["nude"] ?? []) { ids in
                assetIDs.append(contentsOf: ids); advance(.exam)
            }
        case .exam:
            IntakeExamView(sessionID: session?.id ?? "") { advance(.storage) }
        case .storage:
            InventoryView(fields: docs.inventoryFields, values: $inventory) { advance(.defense) }
        case .defense:
            DefenseView(albumID: session?.albumID ?? "", prompts: docs.defensePrompts,
                        lines: docs.stages["defense"] ?? []) { ids in
                assetIDs.append(contentsOf: ids); advance(.complete)
            }
        case .complete:
            CompletionView(text: docs.completionNotice) {
                showLanding = true; stage = .rules
            }
        }
    }

    private func advance(_ next: IntakeStage) {
        withAnimation { stage = next }
        if let s = session {
            var u = s; u.status = next.status
            albums.updateSession(u); session = u
        }
        GuidanceManager.shared.speak(next.title)
    }

    private func refreshUnfinished() {
        unfinished = albums.sessions.values
            .filter { $0.status != .completed && $0.status != .cancelled }
            .sorted { $0.startTime > $1.startTime }
            .first
    }

    private func resume() {
        guard let u = unfinished else { return }
        session = u
        stage = IntakeStage(status: u.status)
        personalInfo = u.personalInfo ?? personalInfo
        if let fid = u.personalInfo?.facePhotoID { faceTaken = !fid.isEmpty }
        showLanding = false
        GuidanceManager.shared.speak("继续未完成的入监程序：\(stage.title)")
    }

    private func start() {
        do {
            let s = try albums.createSession(selectedItemIDs: [])
            session = s; showLanding = false; stage = .rules
            GuidanceManager.shared.speak("入监程序开始，请阅读监规")
        } catch {}
    }
}

struct IntakeLandingView: View {
    let start: () -> Void
    let resume: () -> Void
    let unfinished: ExamSession?
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Spacer(minLength: 30)
                Image(systemName: "building.2.fill").font(.system(size: 70)).foregroundColor(Theme.accent)
                Text("GSex").font(.largeTitle.bold()).foregroundColor(Theme.text)
                Text("入监登记与核验流程").font(.subheadline).foregroundColor(Theme.text2)
                VStack(alignment: .leading, spacing: 10) {
                    Label("阅读监规 → 个人信息 → 脱衣与影像留存", systemImage: "checkmark.circle")
                    Label("四角度拍摄 → 基础入监检查 → 物品寄存", systemImage: "checkmark.circle")
                    Label("答辩确认 → 等待管理端签发入狱证明", systemImage: "checkmark.circle")
                }
                .font(.footnote).foregroundColor(Theme.text2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding().cardBackground()
                if let u = unfinished {
                    VStack(spacing: 8) {
                        Text("存在未完成的入监程序").font(.subheadline.bold()).foregroundColor(Theme.accent)
                        Text("开始于 \(u.startTime.formatted()) · 当前环节：\(IntakeStage(status: u.status).title)")
                            .font(.caption).foregroundColor(Theme.text2)
                        Button(action: resume) { Text("继续未完成的入监").primaryButton() }
                    }
                    .padding().cardBackground()
                }
                Button(action: start) { Text("开始新的入监程序").primaryButton() }
                Spacer(minLength: 30)
            }.padding(28)
        }
    }
}
