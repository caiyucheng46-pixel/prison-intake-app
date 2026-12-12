import SwiftUI

/// Add timed subtitles and voice to a self-shot video. Voice synthesis happens
/// up front and is mixed into the audio track at each line's timestamp; it
/// never competes with the live recording, and per-line timing is editable.
struct CourseSubtitleView: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let videoID: String?
    let rawURL: URL?
    @Binding var lines: [TimedLine]

    @State private var newText = ""
    @State private var newAt: Double = 0
    @State private var status = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("字幕与语音").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("每句可设置出现时间；语音会混入视频音轨，不改变原始录制。")
                            .font(.caption).foregroundColor(Theme.text2)

                        ForEach(lines.indices, id: \.self) { i in
                            VStack(alignment: .leading, spacing: 8) {
                                TextField("字幕文字", text: $lines[i].text)
                                    .textFieldStyle(.plain).foregroundColor(Theme.text)
                                    .padding(10).background(Theme.surface2)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                HStack {
                                    Stepper("出现 \(String(format: "%.0f", lines[i].atSeconds))s",
                                            value: $lines[i].atSeconds, in: 0...600, step: 1)
                                    Toggle("语音", isOn: $lines[i].voiceEnabled).labelsHidden()
                                }.foregroundColor(Theme.text2).colorScheme(.dark)
                            }
                            .padding(10).cardBackground()
                        }

                        HStack {
                            TextField("新字幕", text: $newText)
                                .textFieldStyle(.plain).foregroundColor(Theme.text)
                                .padding(10).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            Stepper("\(Int(newAt))s", value: $newAt, in: 0...600, step: 1)
                                .foregroundColor(Theme.text2)
                        }
                        Button { lines.append(TimedLine(text: newText, atSeconds: newAt)); newText = "" } label: {
                            Label("添加一句", systemImage: "plus.circle").foregroundColor(Theme.accent)
                        }

                        if !status.isEmpty { Text(status).font(.caption).foregroundColor(.yellow) }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("字幕编辑")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(busy ? "处理中" : "保存到视频") { save() }.disabled(busy || rawURL == nil)
                }
            }
        }
    }

    private func save() {
        guard let raw = rawURL else { status = "请先录制一段视频"; return }
        busy = true
        Task {
            // Synthesize each line separately, then VideoPipeline places each
            // track at its configured timestamp when composing.
            var audioByLine: [String: URL] = [:]
            for line in lines where line.voiceEnabled && !line.text.isEmpty {
                if let url = await GuidanceManager.shared.synthesizeToFile(lines: [line.text], name: line.id) {
                    audioByLine[line.id] = url
                }
            }
            do {
                let asset = try await VideoPipeline.shared.finalizeTimed(
                    rawURL: raw, albumID: albumID, checkItemID: "course-video",
                    lines: lines, audioByLine: audioByLine, duration: 0
                )
                albums.commitAsset(asset)
                await MainActor.run {
                    if var s = CourseManager.shared.session {
                        s.videoAssets.append(asset.id)
                        CourseManager.shared.save(s)
                    }
                    busy = false
                    status = "已保存：字幕与语音均已写入视频"
                }
            } catch {
                await MainActor.run { busy = false; status = "保存失败：\(error.localizedDescription)" }
            }
        }
    }
}
