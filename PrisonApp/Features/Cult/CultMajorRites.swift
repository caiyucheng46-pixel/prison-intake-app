import SwiftUI

/// 傲慢专属：抱腿卧躺，使肛门、私处、足部、脸部同框；半分钟准备，
/// 三分钟内系统随机时间自动拍摄照片，加密存入本轮相册。
struct PrideCaptureRite: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let onForcePenalty: (CultPenaltyPage.Tier) -> Void
    let onDone: () -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var phase: Phase = .instruction
    @State private var remaining = 30
    @State private var ritRemaining = 180
    @State private var shots = 0
    @State private var slots: [Int] = []
    @State private var timer: Timer?
    @State private var status = ""
    enum Phase { case instruction, prep, rite, finished }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                switch phase {
                case .instruction:
                    VStack(spacing: 18) {
                        Image(systemName: "figure.walk.motion").font(.system(size: 60)).foregroundColor(Theme.accent)
                        Text("苏佩尔芭 · 抱腿卧躺礼").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("抱膝卧躺，使肛门、私处、足部、脸部同框。半分钟准备后，三分钟内系统会在随机时刻自动拍摄，记录你的卑微姿态。")
                            .font(.subheadline).foregroundColor(Theme.text2)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        Button { beginPrep() } label: { Text("确认，开始半分钟准备").primaryButton() }
                        Button("退出") { onDone() }.foregroundColor(Theme.text2)
                    }.padding()
                case .prep, .rite:
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        if phase == .prep {
                            Text("准备 \(remaining)s").font(.title2.bold()).foregroundColor(.white)
                            Text("抱膝卧躺，五处同框").font(.caption).foregroundColor(.white.opacity(0.8))
                        } else {
                            Text("摄照中 \(ritRemaining)s · 已拍 \(shots) 张").font(.title3.bold()).foregroundColor(.white)
                            Text("系统随机拍摄，不要自行摆布").font(.caption).foregroundColor(.white.opacity(0.8))
                        }
                        if !status.isEmpty { Text(status).font(.caption).foregroundColor(.yellow) }
                        Spacer()
                    }
                case .finished:
                    VStack(spacing: 18) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 60)).foregroundColor(Theme.success)
                        Text("摄照礼毕").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("本轮已随机拍摄 \(shots) 张，加密存入相册。").font(.subheadline).foregroundColor(Theme.text2)
                        Button { onDone() } label: { Text("完成").primaryButton() }
                    }.padding()
                }
            }
            .onAppear { capture.configure(); capture.startPreview() }
            .onDisappear { capture.stopPreview(); timer?.invalidate(); GuidanceManager.shared.stop() }
        }
    }

    private func beginPrep() {
        phase = .prep
        remaining = 30
        GuidanceManager.shared.speak("傲慢之礼，半分钟准备，抱膝卧躺，五处同框")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 }
            else { t.invalidate(); beginRite() }
        }
    }

    private func beginRite() {
        phase = .rite
        ritRemaining = 180
        shots = 0
        // Pre-generate random capture times with >=8s spacing, shuffled.
        var s: [Int] = []
        var t = 6
        while t < 176 { s.append(t); t += Int.random(in: 8...22) }
        s.shuffle()
        slots = s
        GuidanceManager.shared.speak("摄照开始，三分钟，系统随机拍摄")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if ritRemaining > 0 {
                ritRemaining -= 1
                if let first = slots.first, ritRemaining <= first {
                    slots.removeFirst(); shoot()
                }
            } else {
                t.invalidate(); phase = .finished
                GuidanceManager.shared.speak("摄照礼毕")
                // 苏佩尔芭的心情：约三成心情好不罚，其余随机抽一档强罚。
                if Int.random(in: 1...10) > 3 {
                    let all: [CultPenaltyPage.Tier] = [.C, .B, .A, .S]
                    onForcePenalty(all.randomElement()!)
                }
            }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: albumID, checkItemID: "cult-pride"
                  ) else { return }
            albums.commitAsset(asset)
            DispatchQueue.main.async { shots += 1 }
        }
    }
}

/// 嫉妒专属：观色情视频，双手背后，不得自慰。计时与语音监督。
struct EnvyVideoRite: View {
    let onDone: () -> Void
    @State private var remaining = 300
    @State private var started = false
    @State private var timers: [Timer] = []
    @State private var reminderCount = 0
    @State private var lastTaunt = ""

    /// The青眼之后's teasing lines — playful, not solemn.
    private let taunts = [
        "看吧，看他们被宠幸的样子。你只能看着，手在背后乖乖放着。",
        "想碰？手在背后呢。因维迪娅就爱看你这副憋着的样子。",
        "屏幕里的人多快活。你呢？再忍忍，火越大，我越高兴。",
        "别以为把手藏起来我就不知道你心里在想什么。我一眼就看穿了。",
        "哟，还在看？越是得不到，越够味儿。你现在的样子真好看。",
        "他们被我摸着头的时候，你正跪在这儿。要不要再靠近点屏幕？手别动。",
        "真乖。就这样，欲火自己烧着，别泄。泄了就不算祭品了。",
        "你嫉妒的样子比他们快活的样子还让我开心。再来五分钟我也愿意。",
        "手、背后。对，就那个姿势。我在数你咽口水的次数呢。",
        "想自慰？想就对了。想而不能，才是我的祭。",
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 20) {
                    Image(systemName: "eye.fill").font(.system(size: 60)).foregroundColor(Theme.accent2)
                    Text("因维迪娅 · 观片妒火礼").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("播放你自备的色情视频，双手置于背后，全程不得自慰。欲火内焚而不得泄，妒火即祭。五分钟。")
                        .font(.subheadline).foregroundColor(Theme.text2)
                        .multilineTextAlignment(.center).padding(.horizontal, 30)
                    if started {
                        Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                            .font(.system(size: 36, weight: .bold, design: .monospaced))
                            .foregroundColor(Theme.accent)
                        Text("双手背后 · 不得自慰").font(.subheadline).foregroundColor(Theme.danger)
                        if !lastTaunt.isEmpty {
                            Text("因维迪娅：\(lastTaunt)")
                                .font(.subheadline).italic().foregroundColor(Theme.accent)
                                .multilineTextAlignment(.center).padding(.horizontal)
                                .animation(.easeIn, value: lastTaunt)
                        }
                        Text("已低语 \(reminderCount) 次").font(.caption).foregroundColor(Theme.text2)
                    }
                    if !started || remaining == 0 {
                        Button(remaining == 0 ? "礼毕" : "开始观片") {
                            if remaining == 0 { onDone() } else { start() }
                        }.primaryButton()
                    }
                }.padding()
            }
            .onDisappear { timers.forEach { $0.invalidate() }; GuidanceManager.shared.stop() }
        }
    }

    private func start() {
        started = true
        remaining = 300
        lastTaunt = ""
        GuidanceManager.shared.speak("观片妒火礼开始，双手背后，不得自慰，五分钟")
        let main = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 } else { t.invalidate() }
        }
        timers.append(main)
        // Random teasing lines, >=12s apart, shuffled pool, non-repeating
        // until exhausted. Each utterance is isolated — no clustering.
        var pool = taunts.shuffled()
        var at = 10
        while at < 290 {
            let moment = at
            let line = pool.removeFirst()
            let r = Timer.scheduledTimer(withTimeInterval: TimeInterval(moment), repeats: false) { _ in
                reminderCount += 1
                lastTaunt = line
                GuidanceManager.shared.speak(line)
            }
            timers.append(r)
            at += Int.random(in: 12...28)
            if pool.isEmpty { pool = taunts.shuffled() }
        }
    }
}

/// 莉桑德拉（色欲）：镜前自渎至少三分钟；三分钟内若未高潮/射精，
/// 须继续至高潮或射精方止。莉桑德拉执镜照欲，颔首方礼成。
struct LustRite: View {
    let onDone: () -> Void
    @State private var phase = 0
    @State private var remaining = 180
    @State private var extra = 0
    @State private var achieved = false
    @State private var timer: Timer?
    @State private var reminders: [Timer] = []

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 20) {
                    Image(systemName: "eye.circle.fill").font(.system(size: 60)).foregroundColor(Theme.accent)
                    Text("莉桑德拉 · 镜前自渎礼").font(.title2.bold()).foregroundColor(Theme.text)
                    if phase == 0 {
                        Text("执镜照出隐秘欲念。正对镜面自渎，至少三分钟；若三分钟内未至高潮或射精，须继续直至达成。莉桑德拉颔首方礼成。")
                            .font(.subheadline).foregroundColor(Theme.text2)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        Button { begin() } label: { Text("确认，开始").primaryButton() }
                    } else {
                        Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                            .font(.system(size: 36, weight: .bold, design: .monospaced))
                            .foregroundColor(Theme.accent)
                        Text(remaining > 0 ? "镜前自渎 · 至少三分钟" : (achieved ? "已达 · 礼成" : "未达 · 须继续至高潮或射精"))
                            .font(.subheadline).foregroundColor(remaining > 0 ? Theme.text2 : Theme.danger)
                        HStack(spacing: 16) {
                            Button("已达高潮/射精") { finish() }
                                .foregroundColor(Theme.success).disabled(remaining > 0)
                            if remaining == 0 && !achieved {
                                Button("尚未达成") { extend() }
                                    .foregroundColor(Theme.danger)
                            }
                        }
                    }
                }.padding()
            }
            .onDisappear { cleanup() }
        }
    }

    private func begin() {
        phase = 1; remaining = 180; achieved = false
        GuidanceManager.shared.speak("镜前自渎礼开始，至少三分钟")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 } else { t.invalidate() }
        }
        var at = 20
        while at < 175 {
            let m = at
            let r = Timer.scheduledTimer(withTimeInterval: TimeInterval(m), repeats: false) { _ in
                GuidanceManager.shared.speak("镜中会照出你的欲念，不可遮掩")
            }
            reminders.append(r); at += Int.random(in: 20...40)
        }
    }

    private func extend() {
        extra += 120
        remaining = 120
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 } else { t.invalidate() }
        }
        GuidanceManager.shared.speak("未达，须继续至高潮或射精，再加两分钟")
    }

    private func finish() {
        achieved = true; cleanup()
        GuidanceManager.shared.speak("莉桑德拉颔首，礼成")
        onDone()
    }

    private func cleanup() {
        timer?.invalidate()
        reminders.forEach { $0.invalidate() }
        reminders.removeAll()
        GuidanceManager.shared.stop()
    }
}

/// 维蕾娜（伪善）：边淫叫边按章法读经，全程不得高潮或射精。
/// 经书按顺序逐篇推进，跳篇即伪；随机抽查是否守戒。
struct VerenaRite: View {
    let onDone: () -> Void
    @State private var phase = 0
    @State private var remaining = 300
    @State private var currentChapter = 1
    @State private var lastCheck = ""
    @State private var violated = false
    @State private var timer: Timer?
    @State private var checks: [Timer] = []
    private let totalChapters = 12

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 18) {
                    Image(systemName: "book.closed.circle.fill").font(.system(size: 56)).foregroundColor(Theme.accent)
                    Text("维蕾娜 · 淫叫诵经礼").font(.title2.bold()).foregroundColor(Theme.text)
                    if phase == 0 {
                        Text("自慰并淫叫，同时按经书章法逐篇诵读，不得跳篇、不得乱读。全程严禁高潮或射精——一旦泄身，即为伪，礼废。五分钟。")
                            .font(.subheadline).foregroundColor(Theme.text2)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        Button { begin() } label: { Text("确认，开始").primaryButton() }
                    } else {
                        Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                            .font(.system(size: 30, weight: .bold, design: .monospaced))
                            .foregroundColor(violated ? Theme.danger : Theme.accent)
                        Text("当前经篇：第 \(currentChapter) 篇 / \(totalChapters)").font(.subheadline).foregroundColor(Theme.text)
                        Text("严禁高潮或射精 · 淫叫勿断").font(.caption).foregroundColor(Theme.danger)
                        if !lastCheck.isEmpty {
                            Text("维蕾娜：\(lastCheck)").font(.subheadline).italic()
                                .foregroundColor(Theme.accent).multilineTextAlignment(.center)
                        }
                        HStack(spacing: 14) {
                            Button("诵毕此篇，下一篇") { nextChapter() }
                                .foregroundColor(Theme.accent)
                            Button("已守戒，礼成") { finish() }
                                .foregroundColor(Theme.success).disabled(remaining > 0 || violated)
                            Button("泄身（礼废）") { violate() }
                                .foregroundColor(Theme.danger)
                        }
                    }
                }.padding()
            }
            .onDisappear { cleanup() }
        }
    }

    private func begin() {
        phase = 1; remaining = 300; violated = false; currentChapter = 1
        GuidanceManager.shared.speak("淫叫诵经礼开始，按章法逐篇诵读，严禁泄身")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 } else { t.invalidate() }
        }
        let lines = [
            "嘴上念经，身子却在抖。表里不一，正是我所爱。",
            "这一篇，你读得心不在焉。再读。",
            "淫叫声比经文还响。很好，别停。",
            "忍住。泄了便是伪，伪者不得近我。",
            "第几篇了？跳篇的谎，我一眼看穿。",
        ]
        var at = 25; var i = 0
        while at < 290 {
            let m = at; let line = lines[i % lines.count]; i += 1
            let r = Timer.scheduledTimer(withTimeInterval: TimeInterval(m), repeats: false) { _ in
                lastCheck = line; GuidanceManager.shared.speak(line)
            }
            checks.append(r); at += Int.random(in: 25...45)
        }
    }

    private func nextChapter() {
        if currentChapter < totalChapters { currentChapter += 1 }
        GuidanceManager.shared.speak("第\(currentChapter)篇")
    }
    private func violate() { violated = true; cleanup(); GuidanceManager.shared.speak("泄身，礼废。伪者不得近我") }
    private func finish() { cleanup(); GuidanceManager.shared.speak("守戒五分钟，维蕾娜颔首"); onDone() }
    private func cleanup() {
        timer?.invalidate(); checks.forEach { $0.invalidate() }; checks.removeAll()
        GuidanceManager.shared.stop()
    }
}
