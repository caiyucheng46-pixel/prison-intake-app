import SwiftUI
import AVFoundation

/// Dedicated rite for each subordinate deity — not just a plaque you flip
/// past. Every rite has a real action and device-side judgement.
struct CultMinorRiteView: View {
    let god: CultMinorGod
    let albumID: String
    let onDone: () -> Void

    var body: some View {
        Group {
            if let kind = god.riteKind {
                switch kind {
                case .chant: ChantRite(god: god, onDone: onDone)
                case .rearTurn: RearTurnRite(god: god, albumID: albumID, onDone: onDone)
                case .buttockBow: ButtockBowRite(god: god, onDone: onDone)
                case .genital: GenitalRite(god: god, onDone: onDone)
                case .breast: BreastRite(god: god, onDone: onDone)
                case .socks: SocksRite(god: god, albumID: albumID, onDone: onDone)
                // These two belong to major gods and are driven from
                // CorridorView, never reached through a minor deity.
                case .prideCapture, .envyVideo: GenericRite(god: god, onDone: onDone)
                }
            } else {
                GenericRite(god: god, onDone: onDone)
            }
        }
    }
}

// MARK: - Shared rite frame

private struct RiteFrame<Content: View>: View {
    let god: CultMinorGod
    let step: String
    let countdown: Int?
    let onDone: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("从神 · \(god.title)").font(.caption).foregroundColor(Theme.text2)
                Text(god.name).font(.title2.bold()).foregroundColor(Theme.accent)
                Text(god.domain).font(.subheadline).foregroundColor(Theme.text)
                Text(step).font(.body).foregroundColor(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding().cardBackground()
                content
                if let c = countdown {
                    Text("礼成倒计时 \(c)s").font(.caption).foregroundColor(Theme.text2)
                }
                Button("完成此礼") { onDone() }.primaryButton()
            }.padding(20)
        }
    }
}

/// 奥拉：口诵献词，逐字判定，错一字则诵罚。
private struct ChantRite: View {
    let god: CultMinorGod
    let onDone: () -> Void
    private let verse = "恶无深浅 衣有厚薄 献恶者 使恶由未证成已证"
    @State private var typed = ""
    @State private var result = ""
    @State private var wrongCount = 0
    @State private var chantRemain = 0
    @State private var chantTimer: Timer?

    var body: some View {
        RiteFrame(god: god, step: "口诵献词，字字清晰。经文如下，逐字录入以验之；错一字则诵罚。", countdown: nil, onDone: onDone) {
            VStack(alignment: .leading, spacing: 10) {
                Text(verse).font(.body).foregroundColor(Theme.text)
                    .padding().background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                TextField("录入你诵的词句", text: $typed)
                    .textFieldStyle(.plain).foregroundColor(Theme.text)
                    .padding(10).background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                Button("验诵") { judge() }.foregroundColor(Theme.accent)
                if !result.isEmpty {
                    Text(result).font(.subheadline)
                        .foregroundColor(wrongCount == 0 ? Theme.success : Theme.danger)
                }
                if chantRemain > 0 {
                    Text("诵罚 \(chantRemain)s").font(.caption).foregroundColor(Theme.danger)
                }
            }
        }
        .onDisappear { chantTimer?.invalidate() }
    }

    private func judge() {
        let a = Array(typed.filter { !$0.isWhitespace })
        let b = Array(verse.filter { !$0.isWhitespace })
        var wrong = 0
        for i in 0..<min(a.count, b.count) where a[i] != b[i] { wrong += 1 }
        wrong += abs(a.count - b.count)
        wrongCount = wrong
        if wrong == 0 {
            result = "一字不差。奥拉颔首。"
        } else {
            result = "错 \(wrong) 字。诵罚三遍。"
            GuidanceManager.shared.speakSequence(["第一遍", "第二遍", "第三遍"])
            chantRemain = 60
            chantTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                if chantRemain > 0 { chantRemain -= 1 } else { t.invalidate() }
            }
        }
    }
}

/// 安娜莉丝：后庭审视延长到三分钟，过程中随机摄照留证。
private struct RearTurnRite: View {
    let god: CultMinorGod
    let albumID: String
    let onDone: () -> Void
    var body: some View {
        CultRiteCaptureView(
            title: "后庭审视",
            instruction: "转身背向圣像，俯首不动，使后庭受安娜莉丝审视。三分钟内系统随机摄照。",
            checkItemID: "cult-analise", albumID: albumID,
            prepSeconds: 20, durationSeconds: 180, minGap: 8, maxGap: 20,
            onDone: onDone
        )
    }
}

/// 克露娜：转身背像，俯身行礼。
private struct ButtockBowRite: View {
    let god: CultMinorGod
    let onDone: () -> Void
    @State private var reps = 0
    @State private var message = ""

    var body: some View {
        RiteFrame(god: god, step: "转身背向圣像，俯身行礼三次，每次须低至膝上。", countdown: nil, onDone: onDone) {
            VStack(spacing: 10) {
                Text("已行 \(reps)/3 次").font(.title3).foregroundColor(Theme.text)
                Button("俯身一次") {
                    reps += 1
                    GuidanceManager.shared.speak("俯身 \(reps)")
                    message = reps >= 3 ? "克露娜已受礼。" : ""
                }.primaryButton().disabled(reps >= 3)
                if !message.isEmpty { Text(message).foregroundColor(Theme.success) }
            }
        }
    }
}

/// 塞克莎：镜前展示礼。
private struct GenitalRite: View {
    let god: CultMinorGod
    let onDone: () -> Void
    @State private var phase = 0
    @State private var remaining = 0
    @State private var timer: Timer?
    private let steps = [
        "跪行至镜前，正对镜面。",
        "袒露下身，将性器正对镜面，令塞克莎得以审视。",
        "保持不动，口诵塞克莎之名三遍。",
    ]
    var body: some View {
        RiteFrame(god: god, step: steps[min(phase, steps.count - 1)],
                  countdown: phase == 2 && remaining > 0 ? remaining : nil, onDone: onDone) {
            VStack(spacing: 10) {
                if phase < steps.count - 1 {
                    Button("下一步") {
                        phase += 1
                        if phase == 2 { startHold() }
                        GuidanceManager.shared.speak(steps[phase])
                    }.primaryButton()
                } else {
                    Text(remaining > 0 ? "镜前展示 \(remaining)s" : "展示已毕")
                        .font(.title3.bold()).foregroundColor(Theme.accent)
                    Text("口诵：塞克莎、塞克莎、塞克莎")
                        .font(.caption).foregroundColor(Theme.text2)
                }
            }
        }
        .onDisappear { timer?.invalidate(); GuidanceManager.shared.stop() }
    }
    private func startHold() {
        remaining = 60
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 } else { t.invalidate() }
        }
    }
}

/// 玛梅拉：袒露平举，定时。
private struct BreastRite: View {
    let god: CultMinorGod
    let onDone: () -> Void
    @State private var remaining = 0
    @State private var started = false
    @State private var timer: Timer?

    var body: some View {
        RiteFrame(god: god, step: "袒露上身，双手平举，静候六十秒，不得放下。", countdown: started ? remaining : nil, onDone: onDone) {
            if !started {
                Button("开始") {
                    started = true; remaining = 60
                    GuidanceManager.shared.speak("袒露平举，六十秒")
                    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                        if remaining > 0 { remaining -= 1 } else { t.invalidate() }
                    }
                }.primaryButton()
            } else {
                Text(remaining > 0 ? "平举 \(remaining)s" : "礼成")
                    .font(.title3.bold()).foregroundColor(Theme.accent)
            }
        }
        .onDisappear { timer?.invalidate(); GuidanceManager.shared.stop() }
    }
}

/// 佩达（从神兼神使）：脱鞋袜、全身赤裸抱腿卧躺，鞋置私处附近、
/// 袜叼于嘴，保持五分钟，过程中随机摄照。唯面对执掌鞋袜之神方可脱袜。
private struct SocksRite: View {
    let god: CultMinorGod
    let albumID: String
    let onDone: () -> Void
    var body: some View {
        CultRiteCaptureView(
            title: "足袜神使礼",
            instruction: "唯面对执掌鞋袜的佩达，方可脱袜以示赤诚。请脱去鞋与袜，全身赤裸抱腿卧躺；将鞋置于私处附近，袜子叼于口中，保持五分钟。系统随机摄照。",
            checkItemID: "cult-peda", albumID: albumID,
            prepSeconds: 30, durationSeconds: 300, minGap: 10, maxGap: 24,
            onDone: onDone
        )
    }
}

/// Generic veneration for deities without a dedicated action.
private struct GenericRite: View {
    let god: CultMinorGod
    let onDone: () -> Void
    @State private var pledged = false
    var body: some View {
        RiteFrame(god: god, step: god.rite, countdown: nil, onDone: onDone) {
            Toggle("我依此礼行事", isOn: $pledged).colorScheme(.dark)
        }
    }
}
