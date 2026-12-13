import SwiftUI

/// Add timed subtitles and voice to a self-shot video. Voice synthesis happens
/// up front and is mixed into the audio track at each line's timestamp; it
/// never competes with the live recording, and per-line timing is editable.
/// Pre-recording subtitle script editor. Set each line's text, the second it
/// appears, and whether it is voiced. During shooting lines are spoken aloud
/// on time; on finish they are burned into the video and mixed into its audio.
struct CourseSubtitleView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var lines: [TimedLine]

    @State private var newText = ""
    @State private var newAt: Double = 0

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("拍摄前设置字幕脚本").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("按第几秒出现设置；拍摄时会按时朗读，成片会烧录字幕并把语音混入音轨。")
                            .font(.caption).foregroundColor(Theme.text2)

                        ForEach(lines.indices, id: \.self) { i in
                            VStack(alignment: .leading, spacing: 8) {
                                TextField("字幕文字", text: $lines[i].text)
                                    .textFieldStyle(.plain).foregroundColor(Theme.text)
                                    .padding(10).background(Theme.surface2)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                HStack {
                                    Stepper("出现时间 \(String(format: "%.0f", lines[i].atSeconds)) 秒",
                                            value: $lines[i].atSeconds, in: 0...600, step: 1)
                                    Toggle("朗读", isOn: $lines[i].voiceEnabled).labelsHidden()
                                    Button { lines.remove(at: i) } label: {
                                        Image(systemName: "trash").foregroundColor(Theme.danger)
                                    }
                                }.foregroundColor(Theme.text2).colorScheme(.dark)
                            }
                            .padding(10).cardBackground()
                        }

                        HStack {
                            TextField("新字幕文字", text: $newText)
                                .textFieldStyle(.plain).foregroundColor(Theme.text)
                                .padding(10).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            Stepper("\(Int(newAt)) 秒", value: $newAt, in: 0...600, step: 1)
                                .foregroundColor(Theme.text2)
                        }
                        Button { lines.append(TimedLine(text: newText, atSeconds: newAt)); newText = "" } label: {
                            Label("添加一句", systemImage: "plus.circle").foregroundColor(Theme.accent)
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("字幕脚本")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
