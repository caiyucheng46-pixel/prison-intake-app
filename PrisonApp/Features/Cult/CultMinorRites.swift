import SwiftUI
import AVFoundation

/// Dedicated rite for each subordinate deity — not just a plaque you flip
/// past. Every rite has a real action and device-side judgement.
struct CultMinorRiteView: View {
    let god: CultMinorGod
    let onDone: () -> Void

    var body: some View {
        Group {
            if let kind = god.riteKind {
                switch kind {
                case .chant: ChantRite(god: god, onDone: onDone)
                case .rearTurn: RearTurnRite(god: god, onDone: onDone)
                case .buttockBow: ButtockBowRite(god: god, onDone: onDone)
                case .genital: GenitalRite(god: god, onDone: onDone)
                case .breast: BreastRite(god: god, onDone: onDone)
                case .socks: SocksRite(god: god, onDone: onDone)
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

/// 安娜莉丝：转身俯首，后庭审视，定时。
private struct RearTurnRite: View {
    let god: CultMinorGod
    let onDone: () -> Void
    @State private var remaining = 0
    @State private var started = false
    @State private var timer: Timer?

    var body: some View {
        RiteFrame(god: god,
                  step: "转身背向圣像，俯首不动，使后庭受其审视。六十秒之内不得起身。",
                  countdown: started ? remaining : nil, onDone: onDone) {
            if !started {
                Button("开始审视") {
                    started = true; remaining = 60
                    GuidanceManager.shared.speak("后庭审视开始，转身俯首，六十秒")
                    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                        if remaining > 0 { remaining -= 1 } else { t.invalidate() }
                    }
                }.primaryButton()
            } else {
                Text(remaining > 0 ? "俯首不动 \(remaining)s" : "审视已毕")
                    .font(.title3.bold()).foregroundColor(Theme.accent)
            }
        }
        .onDisappear { timer?.invalidate(); GuidanceManager.shared.stop() }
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

/// 塞克莎：跪行袒露，口诵其名三遍。
private struct GenitalRite: View {
    let god: CultMinorGod
    let onDone: () -> Void
    @State private var chants = 0
    @State private var begin = false

    var body: some View {
        RiteFrame(god: god, step: "跪行至像前，袒露受检视，口诵塞克莎之名三遍。", countdown: nil, onDone: onDone) {
            VStack(spacing: 10) {
                if !begin {
                    Button("跪行就位") { begin = true; GuidanceManager.shared.speak("跪行至塞克莎像前，袒露受检视") }
                        .primaryButton()
                } else {
                    Text("诵名 \(chants)/3").font(.title3).foregroundColor(Theme.text)
                    Button("诵名一次") {
                        chants += 1; GuidanceManager.shared.speak("塞克莎")
                    }.primaryButton().disabled(chants >= 3)
                }
            }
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

/// 佩达：净足守袜，定时。
private struct SocksRite: View {
    let god: CultMinorGod
    let onDone: () -> Void
    @State private var remaining = 0
    @State private var started = false
    @State private var timer: Timer?

    var body: some View {
        RiteFrame(god: god, step: "净足礼：脱鞋，袜不得脱，足不触地，静立三十秒。", countdown: started ? remaining : nil, onDone: onDone) {
            if !started {
                Button("开始净足") {
                    started = true; remaining = 30
                    GuidanceManager.shared.speak("净足礼，脱鞋留袜，足不触地")
                    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                        if remaining > 0 { remaining -= 1 } else { t.invalidate() }
                    }
                }.primaryButton()
            } else {
                Text(remaining > 0 ? "守净 \(remaining)s" : "净足礼成")
                    .font(.title3.bold()).foregroundColor(Theme.accent)
            }
        }
        .onDisappear { timer?.invalidate(); GuidanceManager.shared.stop() }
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
