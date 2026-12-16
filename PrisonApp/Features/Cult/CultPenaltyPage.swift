import SwiftUI

/// Self-selected penalty page — like the scripture, always reachable.
/// No coercion: the visitor chooses S/A/B/C themselves, on the honour system.
struct CultPenaltyPage: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Tier? = nil

    enum Tier: String, CaseIterable {
        case C, B, A, S
        var advice: String {
            switch self {
            case .C: return "适用：小失仪——淫叫中断、跳读一篇经、静立差时。"
            case .B: return "适用：中失仪——自渎拖延、乱读多篇、试炼连错。"
            case .A: return "适用：重失仪——守戒泄身、擅自中断、跳越圣所次序。"
            case .S: return "适用：不可饶恕——不敬教会、亵渎圣像、蓄意作弊。"
            }
        }
        var slaps: Int {
            switch self { case .C: return 30; case .B: return 50; case .A: return 80; case .S: return 120 }
        }
        var spanks: Int {
            switch self { case .C: return 20; case .B: return 40; case .A: return 70; case .S: return 100 }
        }
        var kneelSeconds: Int {
            switch self { case .C: return 120; case .B: return 300; case .A: return 600; case .S: return 900 }
        }
        var crouchSeconds: Int {
            switch self { case .C: return 60; case .B: return 180; case .A: return 360; case .S: return 600 }
        }
        var shamePhotos: Int {
            switch self { case .C: return 2; case .B: return 4; case .A: return 8; case .S: return 16 }
        }
        var scripture: Int {
            switch self { case .C: return 2; case .B: return 5; case .A: return 10; case .S: return 20 }
        }
        var stripSocks: Bool { self == .S }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("忏悔惩罚").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("凭自觉选择档次，随时可退出。此页与经书一样常驻，不作强制判定。")
                            .font(.caption).foregroundColor(Theme.text2)

                        ForEach(Tier.allCases, id: \.self) { t in
                            Button {
                                selected = t
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(t.rawValue).font(.title.bold())
                                            .foregroundColor(t == .S ? Theme.danger : Theme.accent)
                                        Spacer()
                                        if selected == t {
                                            Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.success)
                                        }
                                    }
                                    Text(t.advice).font(.caption).foregroundColor(Theme.text2)
                                    Text("自掌 \(t.slaps) · 打臀 \(t.spanks) · 罚跪 \(t.kneelSeconds / 60) 分 · 罚蹲 \(t.crouchSeconds / 60) 分 · 抄经 \(t.scripture) 篇 · 羞耻裸照 \(t.shamePhotos) 张\(t.stripSocks ? " · 扒袜（至辱）" : "")")
                                        .font(.caption2).foregroundColor(Theme.text2)
                                }
                                .padding(12).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }

                        if let t = selected {
                            NavigationLink("进入 \(t.rawValue) 档惩罚") {
                                PenaltyRunnerView(tier: t)
                            }
                            .foregroundColor(Theme.accent)
                        }
                    }.padding(20)
                }
            }
            .navigationTitle("惩罚")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { dismiss() } } }
        }
    }
}

/// Executes one tier: slaps, spanks, kneel, crouch (feet apart, hands on head),
/// scripture copying, and timed shame-nude captures (20s prep then auto shot).
struct PenaltyRunnerView: View {
    @Environment(\.dismiss) private var dismiss
    let tier: CultPenaltyPage.Tier
    var roundID: String? = nil
    @EnvironmentObject var albums: AlbumManager
    @State private var step = 0
    @State private var count = 0
    @State private var remain = 0
    @State private var timer: Timer?
    @State private var running = false
    @State private var complete = false
    @State private var showShame = false
    @State private var finished = false

    private let steps = ["自掌", "打臀", "罚跪", "罚蹲", "抄经", "羞耻摄照"]

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if finished {
                VStack(spacing: 18) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 60)).foregroundColor(Theme.success)
                    Text("\(tier.rawValue) 档惩罚已毕").font(.title2.bold()).foregroundColor(Theme.text)
                    Button("返回") { dismiss() }.foregroundColor(Theme.accent)
                }
            } else {
                VStack(spacing: 18) {
                    Text("\(tier.rawValue) 档 · \(step + 1)/\(steps.count)").font(.caption).foregroundColor(Theme.text2)
                    Text(steps[step]).font(.title2.bold()).foregroundColor(Theme.text)
                    instruction
                    if count > 0 {
                        Text("已执行 \(count)").font(.title3).foregroundColor(Theme.accent)
                    }
                    if remain > 0 {
                        Text("剩余 \(remain)s").font(.title3.bold()).foregroundColor(Theme.accent)
                    }
                    if complete {
                        Text("此步已完成").font(.caption).foregroundColor(Theme.success)
                    }

                    HStack(spacing: 16) {
                        // 执行一步：仅在尚未开始或未完成时可用
                        Button(action: perform) {
                            Label("执行一步", systemImage: "play.fill")
                        }
                        .primaryButton()
                        .disabled(running || complete)

                        // 重置：随时可重置当前步骤
                        Button(action: resetStep) {
                            Label("重置", systemImage: "arrow.counterclockwise")
                        }
                        .foregroundColor(Theme.text2)
                        .disabled(running && !complete)

                        // 下一步：仅当本步真正完成（播报/倒计时结束）后才出现
                        if complete {
                            Button(action: advance) {
                                Label(step == steps.count - 1 ? "完成全部" : "下一步",
                                      systemImage: "arrow.right")
                            }
                            .foregroundColor(Theme.success)
                        }
                    }
                }.padding()
            }
        }
        .sheet(isPresented: $showShame) {
            ShameCaptureSheet(albumID: currentAlbumID, count: tier.shamePhotos) { finishedShots in
                count = finishedShots
                finishStep()
            }
        }
        .onDisappear {
            timer?.invalidate()
            GuidanceManager.shared.stop()
        }
    }

    @ViewBuilder
    private var instruction: some View {
        switch step {
        case 0: Text("自掌 \(tier.slaps) 下，语音逐下计数，播报结束后本步完成。").font(.subheadline).foregroundColor(Theme.text2)
        case 1: Text("以手掌打臀 \(tier.spanks) 下，播报结束后本步完成。").font(.subheadline).foregroundColor(Theme.text2)
        case 2: Text("全裸双膝罚跪 \(tier.kneelSeconds / 60) 分钟，倒计时结束后本步完成。").font(.subheadline).foregroundColor(Theme.text2)
        case 3: Text("双脚微分、半蹲、双手抱头，保持 \(tier.crouchSeconds / 60) 分钟，倒计时结束后本步完成。").font(.subheadline).foregroundColor(Theme.text2)
        case 4: Text("抄经 \(tier.scripture) 篇，按章法不得跳读，语音计数结束后本步完成。").font(.subheadline).foregroundColor(Theme.text2)
        default: Text("羞耻姿势摄照 \(tier.shamePhotos) 张；确认后二十秒准备自动拍。\(tier.stripSocks ? "S 档：扒袜后须完成全部羞耻动作并加拍全裸一张。" : "")").font(.subheadline).foregroundColor(Theme.text2)
        }
    }

    private var currentAlbumID: String {
        guard let rid = roundID else { return "" }
        return CultManager.shared.round(withID: rid)?.albumID ?? ""
    }

    private func perform() {
        guard !running, !complete else { return }
        running = true
        complete = false
        switch step {
        case 0:
            let total = tier.slaps
            count = 0
            GuidanceManager.shared.speakSequence((1...total).map { "第 \($0) 下" })
            // Each utterance ~1.2s; completion only after the whole sequence.
            scheduleTicks(total: total, interval: 1.2)

        case 1:
            let total = tier.spanks
            count = 0
            GuidanceManager.shared.speakSequence((1...total).map { "打臀 \($0)" })
            scheduleTicks(total: total, interval: 1.2)

        case 2, 3:
            remain = step == 2 ? tier.kneelSeconds : tier.crouchSeconds
            GuidanceManager.shared.speak(step == 2 ? "罚跪开始" : "罚蹲开始，双脚微分半蹲，双手抱头")
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                if self.remain > 0 { self.remain -= 1 }
                else { t.invalidate(); self.finishStep() }
            }

        case 4:
            let total = tier.scripture
            count = 0
            GuidanceManager.shared.speakSequence((1...total).map { "第 \($0) 篇" })
            scheduleTicks(total: total, interval: 1.5)

        default:
            showShame = true
        }
    }

    /// Advance the visible counter in step with the speech sequence; only when
    /// the last tick fires is the step considered complete.
    private func scheduleTicks(total: Int, interval: TimeInterval) {
        guard total > 0 else { finishStep(); return }
        var fired = 0
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { t in
            fired += 1
            self.count = min(fired, total)
            if fired >= total {
                t.invalidate()
                self.finishStep()
            }
        }
    }

    private func finishStep() {
        running = false
        complete = true
    }

    private func resetStep() {
        timer?.invalidate()
        GuidanceManager.shared.stop()
        running = false
        complete = false
        count = 0
        remain = 0
    }

    private func advance() {
        timer?.invalidate()
        GuidanceManager.shared.stop()
        if step < steps.count - 1 {
            step += 1
            count = 0; remain = 0; running = false; complete = false
        } else {
            finished = true
        }
    }
}

/// Timed shame captures: choose pose -> confirm -> 20s prep -> auto shot.
struct ShameCaptureSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let count: Int
    var onComplete: ((Int) -> Void)? = nil
    @State private var poseIndex = 0
    @State private var taken = 0
    @State private var phase = 0
    @State private var prep = 20
    @StateObject private var capture = VideoCaptureSession()
    @State private var includeFullNude = false

    private let poses = [
        "抱腿卧躺，肛门、私处、足部、脸部同框",
        "M 字开腿跪，嘴叼内裤",
        "双手背后，俯身翘臀",
        "抱膝侧卧，鞋置私处，袜叼于口",
        "跪行回望",
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if phase == 0 {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("羞耻姿势摄照").font(.title2.bold()).foregroundColor(Theme.text)
                            Text("每次选择一个姿势，确认后二十秒准备，到点自动拍摄。共需 \(count) 张。")
                                .font(.caption).foregroundColor(Theme.text2)
                            ForEach(poses.indices, id: \.self) { i in
                                Button {
                                    poseIndex = i
                                } label: {
                                    HStack {
                                        Text(poses[i]).foregroundColor(Theme.text)
                                        Spacer()
                                        if poseIndex == i { Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.accent) }
                                    }.padding(10).background(Theme.surface2)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                            Toggle("扒袜后加拍全裸一张（S 档必选）", isOn: $includeFullNude).colorScheme(.dark)
                            Button("确认，开始二十秒准备") { startPrep() }.primaryButton()
                        }.padding(20)
                    }
                } else {
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        if phase == 1 {
                            Text("准备 \(prep)s").font(.title2.bold()).foregroundColor(.white)
                            Text(poses[poseIndex]).font(.caption).foregroundColor(.white.opacity(0.85))
                                .multilineTextAlignment(.center).padding()
                        } else {
                            Text("已拍摄 \(taken)/\(count)").font(.title3.bold()).foregroundColor(.white)
                        }
                        Spacer()
                    }
                }
            }
            .navigationTitle("羞耻摄照")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { dismiss() } } }
            .onAppear { capture.configure(); capture.startPreview() }
            .onDisappear { capture.stopPreview() }
        }
    }

    private func startPrep() {
        phase = 1; prep = 20
        GuidanceManager.shared.speak("准备二十秒，之后自动拍摄")
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if prep > 0 { prep -= 1 } else { t.invalidate(); shoot() }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: albumID, checkItemID: "cult-penalty-shame"
                  ) else { return }
            albums.commitAsset(asset)
            DispatchQueue.main.async {
                taken += 1
                if taken < count { startPrep() } else { phase = 2; onComplete?(taken) }
            }
        }
    }
}

/// One action button in the collapsible floating widget.
struct WidgetAction: View {
    let icon: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(label).font(.caption).foregroundColor(Theme.text)
                Image(systemName: icon).font(.title3).foregroundColor(Theme.bg)
                    .frame(width: 40, height: 40).background(Theme.accent2)
                    .clipShape(Circle())
            }
        }
    }
}

/// Shame-nude offering entry — treated as one 贡品 to 斯波莉娅.
struct ShameOfferingSheet: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    @State private var poseIndex = 0
    @State private var taken = false
    @State private var prep = 0
    @StateObject private var capture = VideoCaptureSession()
    @State private var phase = 0
    @State private var msg = ""

    private let poses = [
        "抱腿卧躺，五处同框", "M 字开腿跪，嘴叼内裤",
        "双手背后俯身翘臀", "抱膝侧卧，鞋置私处袜叼口", "跪行回望",
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if phase == 0 {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("羞耻裸照 · 一次贡品").font(.title2.bold()).foregroundColor(Theme.text)
                            Text("选取姿势，确认后二十秒准备自动拍一张，作为献给斯波莉娅的贡品。")
                                .font(.caption).foregroundColor(Theme.text2)
                            ForEach(poses.indices, id: \.self) { i in
                                Button { poseIndex = i } label: {
                                    HStack {
                                        Text(poses[i]).foregroundColor(Theme.text); Spacer()
                                        if poseIndex == i { Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.accent) }
                                    }.padding(10).background(Theme.surface2)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                            Button { start() } label: { Text("确认，开始二十秒准备").primaryButton() }
                            if !msg.isEmpty { Text(msg).foregroundColor(Theme.success) }
                        }.padding(20)
                    }
                } else {
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        if phase == 1 {
                            Text("准备 \(prep)s").font(.title2.bold()).foregroundColor(.white)
                        } else {
                            Text("贡品已献").font(.title2.bold()).foregroundColor(.white)
                        }
                        Spacer()
                    }
                }
            }
            .onAppear { capture.configure(); capture.startPreview() }
            .onDisappear { capture.stopPreview() }
        }
    }

    private func start() {
        phase = 1; prep = 20
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if prep > 0 { prep -= 1 } else { t.invalidate(); shoot() }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: albumID, checkItemID: "cult-shame-offering"
                  ) else { return }
            albums.commitAsset(asset)
            DispatchQueue.main.async { phase = 2; msg = "已存入本轮相册，可作证书贡品" }
        }
    }
}

/// Read-only gallery of everything produced in the current game round.
struct CultAchievementsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    @State private var preview: MediaAsset?

    private var items: [MediaAsset] { albums.assets(in: albumID) }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("本次成果").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("本轮参拜产出的全部影像，共 \(items.count) 张。只读，不可编辑或删除。")
                            .font(.caption).foregroundColor(Theme.text2)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                            ForEach(items) { a in
                                Button { preview = a } label: {
                                    ZStack(alignment: .bottomLeading) {
                                        if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                                           let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                                           let img = UIImage(data: d) {
                                            Image(uiImage: img).resizable().scaledToFill()
                                                .frame(height: 100).clipped()
                                        } else {
                                            Rectangle().fill(Theme.surface2).frame(height: 100)
                                        }
                                        Text(a.checkItemID ?? "影像").font(.caption2)
                                            .foregroundColor(.white).padding(3)
                                            .background(Color.black.opacity(0.5))
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                        if items.isEmpty {
                            Text("尚无成果。").foregroundColor(Theme.text2)
                        }
                    }.padding(20)
                }
            }
            .navigationTitle("成果查看（只读）")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { dismiss() } } }
            .sheet(item: $preview) { a in
                NavigationStack {
                    if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                       let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                       let img = UIImage(data: d) {
                        Image(uiImage: img).resizable().scaledToFit()
                            .navigationTitle("成果（只读）").navigationBarTitleDisplayMode(.inline)
                    }
                }
            }
        }
    }
}
