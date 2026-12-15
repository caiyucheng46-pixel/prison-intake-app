import SwiftUI

/// Reusable timed rite camera: prep countdown, then a live-camera phase with
/// randomly timed auto-captures (non-clustered) encrypted into the round album.
/// Used by 安娜莉丝 / 佩达 — and mirrors the 傲慢 rite.
struct CultRiteCaptureView: View {
    @EnvironmentObject var albums: AlbumManager
    let title: String
    let instruction: String
    let checkItemID: String
    let albumID: String
    let prepSeconds: Int
    let durationSeconds: Int
    let minGap: Int
    let maxGap: Int
    let onDone: () -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var phase: Phase = .instruction
    @State private var prep = 0
    @State private var remain = 0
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
                        Image(systemName: "camera.fill").font(.system(size: 56)).foregroundColor(Theme.accent)
                        Text(title).font(.title2.bold()).foregroundColor(Theme.text)
                        Text(instruction).font(.subheadline).foregroundColor(Theme.text2)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        Text("\(prepSeconds) 秒准备 · \(durationSeconds / 60) 分钟礼成 · 随机摄照")
                            .font(.caption).foregroundColor(Theme.accent)
                        Button { beginPrep() } label: { Text("确认，开始准备").primaryButton() }
                        Button("退出") { onDone() }.foregroundColor(Theme.text2)
                    }.padding()
                case .prep, .rite:
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        if phase == .prep {
                            Text("准备 \(prep)s").font(.title2.bold()).foregroundColor(.white)
                        } else {
                            Text("\(title) \(remain)s · 已拍 \(shots) 张")
                                .font(.title3.bold()).foregroundColor(.white)
                            Text("系统随机摄照，请勿自行摆布")
                                .font(.caption).foregroundColor(.white.opacity(0.8))
                        }
                        if !status.isEmpty { Text(status).font(.caption).foregroundColor(.yellow) }
                        Spacer()
                    }
                case .finished:
                    VStack(spacing: 18) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundColor(Theme.success)
                        Text("礼毕").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("本轮随机拍摄 \(shots) 张，已加密存入相册。")
                            .font(.subheadline).foregroundColor(Theme.text2)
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
        prep = prepSeconds
        GuidanceManager.shared.speak("\(title)，\(prepSeconds)秒准备")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if prep > 0 { prep -= 1 } else { t.invalidate(); beginRite() }
        }
    }

    private func beginRite() {
        phase = .rite
        remain = durationSeconds
        shots = 0
        var s: [Int] = []
        var t = minGap
        while t < durationSeconds - 2 {
            s.append(t)
            t += Int.random(in: minGap...maxGap)
        }
        s.shuffle()
        slots = s
        GuidanceManager.shared.speak("\(title)开始")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remain > 0 {
                remain -= 1
                if let first = slots.first, remain <= first {
                    slots.removeFirst(); shoot()
                }
            } else {
                t.invalidate(); phase = .finished
                GuidanceManager.shared.speak("礼毕")
            }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: albumID, checkItemID: checkItemID
                  ) else { return }
            albums.commitAsset(asset)
            DispatchQueue.main.async { shots += 1 }
        }
    }
}
