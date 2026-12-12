import SwiftUI

/// Defense stage. One minute kneeling preparation (live camera, not recorded),
/// then recording starts and stays on for the whole stage. Every line is read
/// aloud by the system — the participant only confirms / repeats as prompted;
/// there is no unguided free-speech segment.
struct DefenseView: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let prompts: [String]
    let lines: [String]
    let onDone: ([String]) -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var waiting = 60
    @State private var recording = false
    @State private var promptIndex = 0
    @State private var lastAssetID: String?
    @State private var status = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraLayer(session: capture).ignoresSafeArea()

            VStack {
                HStack {
                    Label(recording ? "全程录制中" : "准备中", systemImage: recording ? "circle.fill" : "hourglass.circle")
                        .font(.caption).foregroundColor(recording ? .red : .white)
                    Spacer()
                    if !recording { Text("准备倒计时 \(waiting)s").font(.caption).foregroundColor(.white) }
                }.padding()

                Spacer()

                // Non-burned-in guidance overlay
                VStack(spacing: 12) {
                    Image(systemName: "figure.kneeling").font(.system(size: 40)).foregroundColor(.white.opacity(0.85))
                    Text("请面向镜头，双膝跪地端坐，双手放在膝上，全身入镜")
                        .font(.system(size: 14)).foregroundColor(.white)
                        .multilineTextAlignment(.center)
                    if recording && promptIndex < prompts.count {
                        Text(prompts[promptIndex])
                            .font(.system(size: 18, weight: .semibold)).foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(.black.opacity(0.6)).clipShape(RoundedRectangle(cornerRadius: 12))
                    } else if !recording {
                        Text("一分钟后自动开始全程录像，请按系统引导逐项确认")
                            .font(.caption).foregroundColor(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                    }
                    if !status.isEmpty { Text(status).font(.caption).foregroundColor(.yellow) }
                }
                .padding(.horizontal, 24)

                Spacer()

                if recording {
                    Button { finish() } label: {
                        Text(promptIndex >= prompts.count ? "结束答辩并保存" : "提前结束（不推荐）")
                            .primaryButton()
                    }.padding()
                } else {
                    Text("请保持跪姿等待").font(.subheadline).foregroundColor(.white.opacity(0.7)).padding(.bottom, 30)
                }
            }
        }
        .onAppear {
            capture.configure(); capture.startPreview()
            GuidanceManager.shared.speak("答辩环节开始，请面向镜头跪姿就位，一分钟准备后自动开始全程录像")
            Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
                if waiting > 0 {
                    waiting -= 1
                } else {
                    timer.invalidate()
                    startRecording()
                }
            }
        }
        .onDisappear { capture.stopPreview() }
    }

    @State private var recordedURL: URL?

    private func startRecording() {
        recording = true
        let url = StorageManager.shared.tempURL(for: "defense-\(UUID().uuidString).mov")
        capture.startRecording(to: url) { result in
            DispatchQueue.main.async {
                guard let u = result else { status = "录制启动失败"; return }
                recordedURL = u
                runPrompts()
            }
        }
    }

    private func runPrompts() {
        // Speak the stage intro first, then each prompt in sequence. The whole
        // time recording remains on — nothing is left to free narration.
        let script = lines + prompts
        func speak(at i: Int) {
            guard i < script.count, recording else { return }
            DispatchQueue.main.async { promptIndex = min(i, prompts.count - 1) }
            GuidanceManager.shared.speak(script[i])
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { speak(at: i + 1) }
        }
        speak(at: 0)
    }

    private func finish() {
        capture.stopRecording()
        guard let url = recordedURL else { status = "影像尚未就绪，请稍候"; return }
        Task {
            let tts = await GuidanceManager.shared.synthesizeToFile(lines: lines + prompts, name: "defense")
            do {
                let asset = try await VideoPipeline.shared.finalize(
                    rawURLs: [url], albumID: albumID, checkItemID: "defense",
                    captions: lines + prompts, audioURL: tts, duration: nil
                )
                albums.commitAsset(asset)
                await MainActor.run { onDone([asset.id]) }
            } catch {
                await MainActor.run { status = "处理失败：\(error.localizedDescription)" }
            }
        }
    }
}
