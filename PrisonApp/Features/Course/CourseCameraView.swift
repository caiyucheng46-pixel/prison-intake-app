import SwiftUI

/// Course camera: native photo/video recording plus timed auto-burst capture.
/// All captures go through the encrypted pipeline and register in the album.
struct CourseCameraView: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let onBack: () -> Void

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
    @State private var liveLineTimers: [Timer] = []

    enum Mode: String { case manual, auto }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraLayer(session: capture).ignoresSafeArea()

            VStack {
                HStack {
                    Button { onBack() } label: {
                        HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("返回备课") }
                            .foregroundColor(.white)
                    }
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
            CourseSubtitleView(lines: $subtitleLines)
        }
        .onAppear { capture.configure(); capture.startPreview() }
        .onDisappear { capture.stopPreview() }
    }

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
        status = subtitleLines.isEmpty ? "录制中" : "录制中 · 将按字幕脚本定时朗读"
        scheduleLiveLines()
        capture.startRecording(to: url) { result in
            DispatchQueue.main.async {
                recording = false
                self.cancelLiveLines()
                guard result != nil else { self.status = "视频录制失败"; return }
                self.finalizeWithScript(url)
            }
        }
    }

    /// Speak each configured line aloud at its timestamp while shooting.
    private func scheduleLiveLines() {
        cancelLiveLines()
        for line in subtitleLines where !line.text.isEmpty {
            let t = Timer.scheduledTimer(withTimeInterval: line.atSeconds, repeats: false) { _ in
                if self.recording && line.voiceEnabled {
                    GuidanceManager.shared.speak(line.text)
                }
            }
            liveLineTimers.append(t)
        }
    }

    private func cancelLiveLines() {
        liveLineTimers.forEach { $0.invalidate() }
        liveLineTimers.removeAll()
    }

    /// Burn subtitles and mix the same script's voice into the audio track.
    /// The original camera audio stays underneath.
    private func finalizeWithScript(_ url: URL) {
        Task {
            var audioByLine: [String: URL] = [:]
            for line in subtitleLines where line.voiceEnabled && !line.text.isEmpty {
                if let au = await GuidanceManager.shared.synthesizeToFile(lines: [line.text], name: line.id) {
                    audioByLine[line.id] = au
                }
            }
            let lines = subtitleLines.filter { !$0.text.isEmpty }
            do {
                let asset: MediaAsset
                if lines.isEmpty {
                    asset = try await VideoPipeline.shared.finalize(
                        rawURLs: [url], albumID: albumID, checkItemID: "course-video",
                        captions: [], audioURL: nil, duration: 0
                    )
                } else {
                    asset = try await VideoPipeline.shared.finalizeTimed(
                        rawURL: url, albumID: albumID, checkItemID: "course-video",
                        lines: lines, audioByLine: audioByLine, duration: 0
                    )
                }
                albums.commitAsset(asset)
                await MainActor.run {
                    if var s = CourseManager.shared.session {
                        s.videoAssets.append(asset.id)
                        CourseManager.shared.save(s)
                    }
                    status = lines.isEmpty ? "视频已加密保存" : "已保存：字幕已烧录、语音已混入音轨"
                }
            } catch {
                await MainActor.run { status = "视频保存失败：\(error.localizedDescription)" }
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
