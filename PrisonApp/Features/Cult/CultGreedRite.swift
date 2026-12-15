import SwiftUI

/// 奥蕾莉亚 · 贪婪：抱腿、嘴叼内裤、M 字开腿跪三分钟，过程随机拍照；
/// 继而罚没一件贴身衣物作为上供；上供之后追加打臀 30 下与罚跪 3 分钟。
struct CultGreedRite: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let onDone: () -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var phase: Phase = .intro
    @State private var remain = 180
    @State private var slots: [Int] = []
    @State private var shots = 0
    @State private var timer: Timer?
    @State private var forfeited = false
    @State private var spanks = 0
    @State private var kneel = 180
    enum Phase { case intro, kneelCapture, forfeit, spank, kneelPenalty, done }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                switch phase {
                case .intro:
                    VStack(spacing: 18) {
                        Image(systemName: "figure.kneeling").font(.system(size: 56)).foregroundColor(Theme.accent)
                        Text("奥蕾莉亚 · 金囊上供礼").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("抱腿、嘴叼内裤、M 字开腿跪三分钟，系统随机拍照；随后罚没一件贴身衣物上供，并追加打臀三十下、罚跪三分钟。")
                            .font(.subheadline).foregroundColor(Theme.text2)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        Button { beginKneel() } label: { Text("确认，开始").primaryButton() }
                    }.padding()
                case .kneelCapture:
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        Text("M 字开腿跪 · 抱腿叼内裤 \(remain)s").font(.title3.bold()).foregroundColor(.white)
                        Text("已随机拍摄 \(shots) 张").font(.caption).foregroundColor(.white.opacity(0.85))
                        Spacer()
                    }
                case .forfeit:
                    VStack(spacing: 16) {
                        Text("罚没上供").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("奥蕾莉亚厌恶鞋与最外层衣物，只取贴身内层一件，作为上供。")
                            .font(.subheadline).foregroundColor(Theme.text2)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        Button { forfeited = true; phase = .spank } label: { Text("已献出一件贴身衣物").primaryButton() }
                            .disabled(forfeited)
                    }.padding()
                case .spank:
                    VStack(spacing: 16) {
                        Text("上供之后仍须受刑").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("以手掌打臀三十下（原掌嘴改为打臀）。").font(.subheadline).foregroundColor(Theme.text2)
                        Text("已打 \(spanks)/30").font(.title3).foregroundColor(Theme.accent)
                        Button {
                            spanks += 1
                            GuidanceManager.shared.speak("打臀 \(spanks)")
                            if spanks >= 30 { phase = .kneelPenalty; startKneelPenalty() }
                        } label: { Text("打臀一下").primaryButton() }.disabled(spanks >= 30)
                    }.padding()
                case .kneelPenalty:
                    VStack(spacing: 16) {
                        Text("罚跪 \(kneel)s").font(.title3.bold()).foregroundColor(Theme.accent)
                        Text("全裸双膝罚跪，不得起身。").font(.caption).foregroundColor(Theme.text2)
                    }.padding()
                case .done:
                    VStack(spacing: 18) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundColor(Theme.success)
                        Text("金囊礼毕").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("上供与刑罚均已受。").font(.subheadline).foregroundColor(Theme.text2)
                        Button { onDone() } label: { Text("完成").primaryButton() }
                    }.padding()
                }
            }
            .onAppear { capture.configure(); capture.startPreview() }
            .onDisappear { capture.stopPreview(); timer?.invalidate(); GuidanceManager.shared.stop() }
        }
    }

    private func beginKneel() {
        phase = .kneelCapture
        remain = 180; shots = 0
        var s: [Int] = []; var t = 8
        while t < 176 { s.append(t); t += Int.random(in: 8...20) }
        s.shuffle(); slots = s
        GuidanceManager.shared.speak("抱腿叼内裤，M字开腿跪三分钟")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { tm in
            if remain > 0 {
                remain -= 1
                if let first = slots.first, remain <= first {
                    slots.removeFirst(); shoot()
                }
            } else {
                tm.invalidate(); phase = .forfeit
            }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: albumID, checkItemID: "cult-greed"
                  ) else { return }
            albums.commitAsset(asset)
            DispatchQueue.main.async { shots += 1 }
        }
    }

    private func startKneelPenalty() {
        kneel = 180
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { tm in
            if kneel > 0 { kneel -= 1 } else { tm.invalidate(); phase = .done }
        }
    }
}
