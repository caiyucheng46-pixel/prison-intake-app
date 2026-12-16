import SwiftUI

/// Puzzle with device-side judgement, a small margin of success (hint + up to
/// three tries), and a penalty bound to the puzzle type — never graded by
/// severity of error.
struct CultPuzzleView: View {
    let puzzles: [CultPuzzle]
    @Environment(\.dismiss) private var dismiss
    @State private var current: CultPuzzle?
    @State private var selected: Int = -1
    @State private var tries = 0
    @State private var showHint = false
    @State private var result: String = ""
    @State private var penalty: CultPenalty?
    @State private var penaltyDone = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let p = current {
                            Text(promptFor(p.kind)).font(.caption).foregroundColor(Theme.text2)
                            Text(p.prompt).font(.body).foregroundColor(Theme.text)
                                .fixedSize(horizontal: false, vertical: true)
                            ForEach(p.options.indices, id: \.self) { i in
                                Button {
                                    selected = i
                                    judge(i, puzzle: p)
                                } label: {
                                    HStack {
                                        Image(systemName: selected == i ? "checkmark.circle.fill" : "circle")
                                        Text(p.options[i]).foregroundColor(Theme.text)
                                    }.frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(12).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            if showHint {
                                Text("提示：\(p.hint)").font(.caption).foregroundColor(Theme.accent)
                            } else {
                                Button("求一提示（机会减少）") { showHint = true; tries += 1 }
                                    .font(.caption).foregroundColor(Theme.text2)
                            }
                            if !result.isEmpty {
                                Text(result).font(.subheadline).foregroundColor(Theme.success)
                            }
                            if let pen = penalty {
                                PenaltyView(penalty: pen, done: $penaltyDone)
                            }
                            if !result.isEmpty {
                                Button("完成试炼") { dismiss() }.primaryButton()
                            }
                        } else {
                            Text("暂无试炼").foregroundColor(Theme.text2)
                        }
                    }.padding(20)
                }
            }
            .navigationTitle("试炼")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("退出") { dismiss() } } }
            .onAppear { current = puzzles.randomElement() }
        }
    }

    private func promptFor(_ kind: PuzzleKind) -> String {
        switch kind {
        case .mirror: return "镜铭文 · 答错则掌嘴"
        case .discern: return "辨神（设备上判定，不需真蒙眼）· 答错则罚跪"
        case .offering: return "贡品推算 · 答错则罚没"
        case .envy: return "妒者之证 · 答错则罚站"
        }
    }

    private func judge(_ i: Int, puzzle: CultPuzzle) {
        if i == puzzle.answer {
            result = "通过。神已视你。"
            penalty = nil
        } else {
            tries += 1
            if tries >= 3 {
                result = "未通过。依本题之类型受罚。"
                penalty = puzzle.penalty
            } else {
                result = "未中，尚可再试（\(3 - tries) 次）。"
            }
        }
    }
}

/// Penalty bound to puzzle type. No severity grading.
struct PenaltyView: View {
    let penalty: CultPenalty
    @Binding var done: Bool
    @State private var remaining = 60
    @State private var timer: Timer?
    @State private var slaps = 0
    @State private var showHint = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("罚：\(penalty.title)").font(.headline).foregroundColor(Theme.danger)
            switch penalty {
            case .slap:
                Text("于普多拉牌位前自掌 \(max(1, slaps)) 下").font(.subheadline).foregroundColor(Theme.text)
                Button("开始（语音计数）") {
                    slaps = Int.random(in: 5...15)
                    GuidanceManager.shared.speakSequence((1...slaps).map { "第 \($0) 下" })
                    remaining = 60; startTimer()
                }.foregroundColor(Theme.accent)
            case .kneel:
                Text("根弗莱牌位前双膝罚跪 · \(remaining)s").foregroundColor(Theme.text)
                Button("开始") { remaining = 60; startTimer(); GuidanceManager.shared.speak("罚跪开始") }
                    .foregroundColor(Theme.accent)
            case .stand:
                Text("斯塔西娅牌位前双脚立定、双手平举 · \(remaining)s（不单脚）")
                    .foregroundColor(Theme.text)
                Button("开始") { remaining = 60; startTimer(); GuidanceManager.shared.speak("罚站开始，双脚立定，双手平举") }
                    .foregroundColor(Theme.accent)
            case .disrobe:
                Text("奥蕾莉亚罚没：优先脱去一件贴身内层衣物；无内层时可罚外衣。鞋始终豁免。")
                    .font(.subheadline).foregroundColor(Theme.text)
                Button("已罚没") { done = true; GuidanceManager.shared.speak("罚没已毕") }
                    .foregroundColor(Theme.accent)
            case .chant:
                Text("奥拉诵罚：反复念诵经文三遍").font(.subheadline).foregroundColor(Theme.text)
                Button("开始诵罚") {
                    GuidanceManager.shared.speakSequence(["第一遍", "第二遍", "第三遍"])
                    remaining = 60; startTimer()
                }.foregroundColor(Theme.accent)
            }
            if remaining > 0 && penalty != .disrobe {
                Text("剩余 \(remaining)s").font(.caption).foregroundColor(Theme.text2)
            }
        }
        .padding().cardBackground()
        .onDisappear { timer?.invalidate() }
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 }
            else { t.invalidate(); done = true }
        }
    }
}

/// Scripture — full bundled corpus, always openable via floating button.
struct ScriptureView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""
    @State private var fontSize: CGFloat = 18

    private let treatises: [String] = {
        let s = CultAssets.scripture()
        guard !s.isEmpty else { return ["经书未能载入。"] }
        var parts: [String] = []
        var current = ""
        for line in s.split(separator: "\n") {
            if line.hasPrefix("第") && line.hasSuffix("篇") {
                if !current.isEmpty { parts.append(current) }
                current = String(line) + "\n"
            } else {
                current += String(line) + "\n"
            }
        }
        if !current.isEmpty { parts.append(current) }
        return parts
    }()

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                List {
                    Section("天体教典 · 共 \(treatises.count) 篇") {
                        ForEach(treatises.indices, id: \.self) { i in
                            NavigationLink("第 \(i + 1) 篇") {
                                ScrollView {
                                    Text(treatises[i])
                                        .font(.system(size: fontSize))
                                        .foregroundColor(Theme.text)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding()
                                }
                                .background(Theme.bg)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden).colorScheme(.dark)
            }
            .navigationTitle("经书")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    HStack {
                        Button("A-") { fontSize = max(12, fontSize - 1) }
                        Button("A+") { fontSize = min(30, fontSize + 1) }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { dismiss() } }
            }
        }
    }
}
