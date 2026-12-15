import SwiftUI

/// 傲慢专属：抱腿卧躺，使肛门、私处、足部、脸部同框；半分钟准备，
/// 三分钟内系统随机时间自动拍摄照片，加密存入本轮相册。
struct PrideCaptureRite: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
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
