import SwiftUI
import AVFoundation

/// Guided capture stage with a minimum duration; records into the encrypted
/// vault. Prepared via existing CaptureView-style session.
struct GuidedCaptureView: View {
    @EnvironmentObject var albums: AlbumManager
    let title: String
    let albumID: String
    let checkItemID: String
    let minSeconds: Int
    let autoBurst: Bool
    let lines: [String]
    let onDone: ([String]) -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var segments: [URL] = []
    @State private var durations: [TimeInterval] = []
    @State private var showFinish = false
    @State private var status = ""
    @State private var lineIndex = 0
    @State private var errorMessage = ""

    private var total: Int { Int(durations.reduce(0) { $0 + $1 }) + (capture.isRecording ? Int(capture.recordedDuration) : 0) }
    private var met: Bool { total >= minSeconds }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraLayer(session: capture).ignoresSafeArea()
            VStack {
                HStack {
                    Text(title).font(.headline).foregroundColor(.white).shadow(radius: 3)
                    Spacer()
                    if capture.isRecording {
                        Label("录制中 \(Int(capture.recordedDuration))s", systemImage: "circle.fill")
                            .font(.caption).foregroundColor(.red)
                    }
                }.padding()

                Spacer()

                if lineIndex < lines.count {
                    Text(lines[lineIndex]).font(.system(size: 15)).foregroundColor(.white)
                        .multilineTextAlignment(.center).padding()
                        .background(.black.opacity(0.62)).clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal, 24)
                }
                if !errorMessage.isEmpty {
                    Text(errorMessage).font(.caption).foregroundColor(.red)
                }
                HStack(spacing: 14) {
                    if capture.isRecording {
                        Button { capture.stopRecording() } label: {
                            Label("结束本段", systemImage: "stop.circle.fill").foregroundColor(.white)
                                .padding(.horizontal, 20).padding(.vertical, 10).background(Color.red.opacity(0.85)).clipShape(Capsule())
                        }
                    } else {
                        Button { start() } label: {
                            Label("开始拍摄", systemImage: "record.circle").foregroundColor(.white)
                                .padding(.horizontal, 20).padding(.vertical, 10).background(Theme.accent).clipShape(Capsule())
                        }
                        if !segments.isEmpty {
                            Button { showFinish = true } label: {
                                Label(met ? "完成" : "时长不足", systemImage: met ? "checkmark.circle.fill" : "hourglass.circle")
                                    .foregroundColor(.white).padding(.horizontal, 20).padding(.vertical, 10)
                                    .background(met ? Theme.success : Theme.surface2).clipShape(Capsule())
                            }.disabled(!met)
                        }
                    }
                }
                Text("已录制 \(total)s / 至少 \(minSeconds)s").font(.caption2).foregroundColor(.white.opacity(0.75)).padding(.bottom, 20)
            }
        }
        .alert("完成拍摄？", isPresented: $showFinish) {
            Button("继续", role: .cancel) {}
            Button("完成") { finish() }
        }
        .alert("状态", isPresented: Binding(get: { !status.isEmpty }, set: { if !$0 { status = "" } })) {
            Button("知道了") {}
        } message: { Text(status) }
        .onAppear { capture.configure(); capture.startPreview(); speak() }
        .onDisappear { capture.stopPreview() }
    }

    private func start() {
        let url = StorageManager.shared.tempURL(for: "guided-\(UUID().uuidString).mov")
        capture.startRecording(to: url) { result in
            DispatchQueue.main.async {
                if let u = result {
                    segments.append(u); durations.append(capture.recordedDuration)
                    if lineIndex + 1 < lines.count { lineIndex += 1; speak() }
                } else { errorMessage = "录制失败，请重试" }
            }
        }
    }

    private func speak() {
        guard lineIndex < lines.count else { return }
        GuidanceManager.shared.speak(lines[lineIndex])
    }

    private func finish() {
        guard met else { status = "时长不足"; return }
        let clips = segments
        Task {
            let tts = await GuidanceManager.shared.synthesizeToFile(lines: lines, name: "guided")
            do {
                let asset = try await VideoPipeline.shared.finalize(
                    rawURLs: clips, albumID: albumID, checkItemID: checkItemID,
                    captions: lines, audioURL: tts, duration: Double(total)
                )
                albums.commitAsset(asset)
                await MainActor.run { onDone([asset.id]) }
            } catch {
                await MainActor.run { status = "处理失败：\(error.localizedDescription)" }
            }
        }
    }
}

/// Four-angle nude capture. Each angle: 20-second wait, then 3 automatic
/// stills. Guidance overlay is on-screen only.
struct NudeBurstView: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let lines: [String]
    let onDone: ([String]) -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var angle = 0
    @State private var countdown = 20
    @State private var shots: [String] = []
    @State private var running = false
    @State private var status = ""

    private let angles = ["正面", "左侧", "背面", "右侧"]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraLayer(session: capture).ignoresSafeArea()
            VStack {
                HStack {
                    Text("裸体四角度拍摄").font(.headline).foregroundColor(.white).shadow(radius: 3)
                    Spacer()
                    Text("第 \(min(angle + 1, 4))/4 角度 · \(angles[min(angle, 3)])")
                        .font(.caption).foregroundColor(.white)
                        .padding(6).background(.black.opacity(0.5)).clipShape(Capsule())
                }.padding()

                Spacer()

                if angle < lines.count {
                    Text(lines[angle]).font(.system(size: 15)).foregroundColor(.white)
                        .multilineTextAlignment(.center).padding()
                        .background(.black.opacity(0.62)).clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal, 24)
                }

                Text(running ? "自动连拍倒计时：\(countdown)s" : "准备中")
                    .font(.subheadline).foregroundColor(.white)
                Text("摄像头与麦克风常开 · 本阶段按指令连拍存储")
                    .font(.caption2).foregroundColor(.white.opacity(0.7))

                if !running {
                    Button { beginAngle() } label: {
                        Text(angle >= 4 ? "完成" : "确认位置，开始本角度").primaryButton()
                    }.padding()
                } else {
                    ProgressView().progressViewStyle(.circular).tint(.white).padding()
                }
                if !status.isEmpty { Text(status).font(.caption).foregroundColor(.yellow) }
            }
        }
        .alert("四角度拍摄完成", isPresented: Binding(get: { angle >= 4 }, set: { if !$0 { angle = 3 } })) {
            Button("确认") { onDone(shots) }
        } message: { Text("共存储 \(shots.count) 张加密影像。") }
        .onAppear { capture.configure(); capture.startPreview() }
        .onDisappear { capture.stopPreview() }
    }

    private func beginAngle() {
        guard angle < 4 else { return }
        running = true; countdown = 20
        GuidanceManager.shared.speak(lines[min(angle, lines.count - 1)])
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
            if countdown > 0 {
                countdown -= 1
            } else {
                timer.invalidate()
                takeBurst {
                    DispatchQueue.main.async {
                        angle += 1; running = false; countdown = 20
                        if angle < 4 { GuidanceManager.shared.speak("请转到\(angles[angle])") }
                    }
                }
            }
        }
    }

    private func takeBurst(_ done: @escaping () -> Void) {
        let group = DispatchGroup()
        for _ in 0..<2 {
            group.enter()
            capture.captureStill { data in
                if let data,
                   let asset = try? VideoPipeline.shared.savePhoto(
                       data: data, albumID: albumID, checkItemID: "nude-\(angle)"
                   ) {
                    albums.commitAsset(asset)
                    DispatchQueue.main.async { shots.append(asset.id) }
                }
                group.leave()
            }
            usleep(300_000)
        }
        group.enter()
        capture.captureStill { data in
            if let data,
               let asset = try? VideoPipeline.shared.savePhoto(
                   data: data, albumID: albumID, checkItemID: "nude-\(angle)"
               ) {
                albums.commitAsset(asset)
                DispatchQueue.main.async { shots.append(asset.id) }
            }
            group.leave()
        }
        group.notify(queue: .main) { done() }
    }
}
