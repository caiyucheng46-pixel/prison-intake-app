import SwiftUI

/// Course camera: native photo/video recording plus timed auto-burst capture.
/// All captures go through the encrypted pipeline and register in the album.
struct CourseCameraView: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String

    @StateObject private var capture = VideoCaptureSession()
    @State private var mode: Mode = .manual
    @State private var count = 3
    @State private var prepSeconds = 10
    @State private var interval = 5
    @State private var remaining = 0
    @State private var taken = 0
    @State private var recording = false
    @State private var status = ""
    @State private var showSubtitleEditor = false
    @State private var lastVideoID: String?
    @State private var subtitleLines: [TimedLine] = []
    @State private var videoURL: URL?

    enum Mode: String { case manual, auto }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraLayer(session: capture).ignoresSafeArea()

            VStack {
                HStack {
                    Button("返回备课") { done() }.foregroundColor(.white)
                    Spacer()
                    Picker("模式", selection: $mode) {
                        Text("手动").tag(Mode.manual)
                        Text("自动").tag(Mode.auto)
                    }.pickerStyle(.segmented).frame(width: 200)
                    Spacer()
                    Button { showSubtitleEditor = true } label: {
                        Image(systemName: "captions.bubble").foregroundColor(.white)
                    }
                }.padding()

                Spacer()

                if !status.isEmpty {
                    Text(status).font(.caption).foregroundColor(.yellow)
                        .padding(.horizontal)
                }

                if mode == .manual {
                    HStack(spacing: 20) {
                        Button { takePhoto() } label: {
                            Image(systemName: "camera.circle.fill").font(.system(size: 54)).foregroundColor(.white)
                        }
                        Button { recording ? stopVideo() : startVideo() } label: {
                            Image(systemName: recording ? "stop.circle.fill" : "video.circle.fill")
                                .font(.system(size: 54)).foregroundColor(recording ? .red : .white)
                        }
                    }
                    .padding(.bottom, 40)
                } else {
                    VStack(spacing: 12) {
                        HStack {
                            Stepper("数量 \(count)", value: $count, in: 1...20).foregroundColor(.white)
                            Stepper("准备 \(prepSeconds)s", value: $prepSeconds, in: 0...120).foregroundColor(.white)
                        }
                        Stepper("间隔 \(interval)s", value: $interval, in: 1...60).foregroundColor(.white)
                        if remaining > 0 {
                            Text("准备 \(remaining)s · 已拍 \(taken)/\(count)").foregroundColor(.white)
                        } else if taken > 0 {
                            Button { taken = 0 } label: { Text("已自动拍摄 \(taken) 张 · 再来一轮").foregroundColor(.white) }
                        } else {
                            Button { beginAuto() } label: { Text("开始自动拍摄").primaryButton() }
                        }
                    }
                    .colorScheme(.dark).padding(.horizontal, 24).padding(.bottom, 30)
                }
            }
        }
        .sheet(isPresented: $showSubtitleEditor) {
            CourseSubtitleView(albumID: albumID, videoID: lastVideoID, rawURL: videoURL, lines: $subtitleLines)
        }
        .onAppear { capture.configure(); capture.startPreview() }
        .onDisappear { capture.stopPreview() }
    }

    private func done() { capture.stopPreview() }

    private func takePhoto() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(data: data, albumID: albumID, checkItemID: "course-camera") else { return }
            albums.commitAsset(asset)
            DispatchQueue.main.async { status = "照片已加密保存" }
        }
    }

    private func beginAuto() {
        taken = 0; remaining = prepSeconds
        GuidanceManager.shared.speak("自动拍摄准备开始，\(prepSeconds)秒后连拍\(count)张")
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
            if remaining > 0 { remaining -= 1; return }
            timer.invalidate()
            autoShoot(index: 0)
        }
    }

    private func autoShoot(index: Int) {
        guard index < count else {
            DispatchQueue.main.async { status = "自动拍摄完成 \(count) 张" }
            return
        }
        capture.captureStill { data in
            if let data,
               let asset = try? VideoPipeline.shared.savePhoto(data: data, albumID: albumID, checkItemID: "course-auto") {
                albums.commitAsset(asset)
                DispatchQueue.main.async { taken += 1 }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(interval)) {
                autoShoot(index: index + 1)
            }
        }
    }

    private func startVideo() {
        let url = StorageManager.shared.tempURL(for: "course-\(UUID().uuidString).mov")
        videoURL = url
        recording = true
        capture.startRecording(to: url) { result in
            DispatchQueue.main.async {
                recording = false
                if result != nil { status = "视频已录制，可在字幕编辑器加字幕与语音后保存" }
            }
        }
    }

    private func stopVideo() { capture.stopRecording() }
}

struct TimedLine: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var text: String = ""
    var atSeconds: Double = 0     // when this line appears
    var voiceEnabled: Bool = true
}
