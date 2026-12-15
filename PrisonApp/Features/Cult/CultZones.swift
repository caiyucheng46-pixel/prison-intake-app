import SwiftUI

/// Chapel: three gods + minor gods, each venerated in turn. Includes the
/// five-minute bewilderment rite with random, non-clustered slap commands.
struct ChapelView: View {
    let gods: [CultGod]
    let minors: [CultMinorGod]
    let puzzles: [CultPuzzle]
    let albumID: String
    let onNext: () -> Void

    @State private var index = 0
    @State private var showPuzzle = false
    @State private var bewildering = false
    @State private var slapRemaining = 300
    @State private var slapCount = 0
    @State private var showMinorRite = false
    @State private var showLustRite = false
    @State private var showVerenaRite = false

    private var currentMinor: CultMinorGod? {
        guard index >= gods.count, index - gods.count < minors.count else { return nil }
        return minors[index - gods.count]
    }

    private var all: [CultDeity] {
        gods.map { CultDeity(id: $0.id, name: $0.name, latin: $0.latin, title: $0.title, rite: $0.appetite, imageName: $0.imageName) }
        + minors.map { CultDeity(id: $0.id, name: $0.name, latin: "", title: $0.title, rite: $0.rite, imageName: nil) }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 12) {
                HStack {
                    Text("祠堂 · \(index + 1)/\(all.count)").font(.caption).foregroundColor(Theme.text2)
                    Spacer()
                    if bewildering {
                        Text("掌嘴 \(slapRemaining)s · \(slapCount) 击").font(.caption).foregroundColor(Theme.danger)
                    }
                }.padding(.horizontal)

                if index < all.count {
                    let d = all[index]
                    DeityCard(deity: d)
                    if d.id == "bewilderment" && !bewildering {
                        Button { startBewilderment() } label: {
                            Label("行蒙眼掌嘴礼（5 分钟）", systemImage: "hand.raised.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    if bewildering {
                        Text("系统随机宣罚中，间隔至少六息，不会连在一起。")
                            .font(.caption2).foregroundColor(Theme.text2)
                    }
                    if currentMinor != nil {
                        Button { showMinorRite = true } label: {
                            Label("行 \(currentMinor?.title ?? "") 之礼", systemImage: "hands.sparkles.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    if d.id == "hypocrisy" {
                        Button { showVerenaRite = true } label: {
                            Label("行淫叫诵经礼（5 分钟守戒）", systemImage: "book.closed.circle.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    if d.id == "lust" {
                        Button { showLustRite = true } label: {
                            Label("行镜前自渎礼（至少 3 分钟）", systemImage: "eye.circle.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    HStack {
                        Button("上一位") { index = max(0, index - 1) }.disabled(index == 0)
                        Spacer()
                        Button { showPuzzle = true } label: { Label("试炼", systemImage: "puzzlepiece.fill") }
                        Spacer()
                        Button(index == all.count - 1 ? "前往长廊" : "下一位") {
                            if index == all.count - 1 { onNext() } else { index += 1 }
                        }
                    }.foregroundColor(Theme.accent).padding(.horizontal)
                }
            }
        }
        .sheet(isPresented: $showPuzzle) {
            CultPuzzleView(puzzles: puzzles)
        }
        .fullScreenCover(isPresented: $showMinorRite) {
            if let m = currentMinor {
                CultMinorRiteView(god: m, albumID: albumID) { showMinorRite = false }
            }
        }
        .fullScreenCover(isPresented: $showLustRite) { LustRite { showLustRite = false } }
        .fullScreenCover(isPresented: $showVerenaRite) { VerenaRite { showVerenaRite = false } }
        .onDisappear { slapTimer?.invalidate(); GuidanceManager.shared.stop() }
    }

    @State private var slapTimer: Timer?
    @State private var pendingSlaps: [Int] = []

    private func startBewilderment() {
        bewildering = true
        slapCount = 0
        slapRemaining = 300
        // Pre-generate random slap times with >=6s spacing, then shuffle.
        var slots: [Int] = []
        var t = 5
        while t < 295 {
            slots.append(t)
            t += Int.random(in: 6...18)
        }
        slots.shuffle()
        pendingSlaps = slots
        GuidanceManager.shared.speak("蒙眼掌嘴礼开始，五分钟")
        slapTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if slapRemaining > 0 {
                slapRemaining -= 1
                if let first = pendingSlaps.first, slapRemaining <= first {
                    pendingSlaps.removeFirst()
                    let n = Int.random(in: 1...3)
                    slapCount += n
                    // Each utterance is isolated; no clustering.
                    GuidanceManager.shared.speak("掌嘴 \(n) 下")
                }
            } else {
                slapTimer?.invalidate()
                bewildering = false
                GuidanceManager.shared.speak("蒙眼掌嘴礼毕")
            }
        }
    }
}

/// Corridor: gods + minor gods, each with a puzzle-bound penalty.
struct CorridorView: View {
    let gods: [CultGod]
    let minors: [CultMinorGod]
    let puzzles: [CultPuzzle]
    let albumID: String
    let onNext: () -> Void

    @State private var index = 0
    @State private var showPuzzle = false
    @State private var showMinorRite = false
    @State private var showPrideRite = false
    @State private var showGreedRite = false
    @State private var pendingForceTier: CultPenaltyPage.Tier? = nil
    @State private var showEnvyRite = false

    private var currentMinor: CultMinorGod? {
        guard index >= gods.count, index - gods.count < minors.count else { return nil }
        return minors[index - gods.count]
    }
    private var currentGod: CultGod? {
        guard index < gods.count else { return nil }
        return gods[index]
    }

    private var all: [CultDeity] {
        gods.map { CultDeity(id: $0.id, name: $0.name, latin: $0.latin, title: $0.title, rite: $0.appetite, imageName: $0.imageName) }
        + minors.map { CultDeity(id: $0.id, name: $0.name, latin: "", title: $0.title, rite: $0.rite, imageName: nil) }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 12) {
                Text("还愿长廊 · 牌位 \(index + 1)/\(all.count)").font(.caption).foregroundColor(Theme.text2)
                if index < all.count {
                    DeityCard(deity: all[index])
                    if currentMinor != nil {
                        Button { showMinorRite = true } label: {
                            Label("行 \(currentMinor?.title ?? "") 之礼", systemImage: "hands.sparkles.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    if d.id == "hypocrisy" {
                        Button { showVerenaRite = true } label: {
                            Label("行淫叫诵经礼（5 分钟守戒）", systemImage: "book.closed.circle.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    if d.id == "lust" {
                        Button { showLustRite = true } label: {
                            Label("行镜前自渎礼（至少 3 分钟）", systemImage: "eye.circle.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    if currentGod?.id == "greed" {
                        Button { showGreedRite = true } label: {
                            Label("行金囊上供礼（3 分钟随机摄照）", systemImage: "dollarsign.circle.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    if currentGod?.id == "pride" {
                        Button { showPrideRite = true } label: {
                            Label("行抱腿卧躺礼（3 分钟随机摄照）", systemImage: "camera.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    if currentGod?.id == "envy" {
                        Button { showEnvyRite = true } label: {
                            Label("行观片妒火礼", systemImage: "play.rectangle.fill").primaryButton()
                        }.padding(.horizontal)
                    }
                    HStack {
                        Button("上一位") { index = max(0, index - 1) }.disabled(index == 0)
                        Spacer()
                        Button { showPuzzle = true } label: { Label("试炼", systemImage: "puzzlepiece.fill") }
                        Spacer()
                        Button(index == all.count - 1 ? "前往圣殿" : "下一位") {
                            if index == all.count - 1 { onNext() } else { index += 1 }
                        }
                    }.foregroundColor(Theme.accent).padding(.horizontal)
                }
            }
        }
        .sheet(isPresented: $showPuzzle) { CultPuzzleView(puzzles: puzzles) }
        .fullScreenCover(isPresented: $showMinorRite) {
            if let m = currentMinor {
                CultMinorRiteView(god: m, albumID: albumID) { showMinorRite = false }
            }
        }
        .fullScreenCover(isPresented: $showLustRite) { LustRite { showLustRite = false } }
        .fullScreenCover(isPresented: $showVerenaRite) { VerenaRite { showVerenaRite = false } }
        .fullScreenCover(isPresented: $showGreedRite) {
            CultGreedRite(albumID: albumID) { showGreedRite = false }
        }
        .fullScreenCover(isPresented: $showPrideRite) {
            PrideCaptureRite(albumID: albumID, onForcePenalty: { tier in
                pendingForceTier = tier
            }) { showPrideRite = false }
        }
        .fullScreenCover(isPresented: Binding(
            get: { pendingForceTier != nil },
            set: { if !$0 { pendingForceTier = nil } }
        )) {
            if let t = pendingForceTier {
                PenaltyRunnerView(tier: t)
            }
        }
        .fullScreenCover(isPresented: $showEnvyRite) {
            EnvyVideoRite { showEnvyRite = false }
        }
    }
}

/// Sanctuary: six gods together, final审视, then certificate.
struct SanctuaryView: View {
    let gods: [CultGod]
    let minors: [CultMinorGod]
    let onDone: () -> Void
    @State private var countdown = 180
    @State private var timer: Timer?

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 16) {
                Text("圣殿 · 终礼").font(.title2.bold()).foregroundColor(Theme.text)
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(gods) { g in
                            VStack {
                                if let img = loadImage(g.imageName) {
                                    Image(uiImage: img).resizable().scaledToFit().frame(width: 100, height: 120)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                Text(g.name).font(.caption).foregroundColor(Theme.accent)
                            }
                        }
                    }
                }.padding(.horizontal)
                Text("伊拉拉大祭司主持：六神合璧，受审视，赐天体之印。")
                    .font(.subheadline).foregroundColor(Theme.text2)
                    .multilineTextAlignment(.center).padding(.horizontal)
                Text(String(format: "%02d:%02d", countdown / 60, countdown % 60))
                    .font(.system(size: 34, weight: .bold, design: .monospaced)).foregroundColor(Theme.accent)
                Button { onDone() } label: { Text("受印，完成参拜").primaryButton() }
                    .disabled(countdown > 0).opacity(countdown > 0 ? 0.5 : 1)
            }.padding()
        }
        .onAppear {
            GuidanceManager.shared.speak("圣殿终礼，受六神审视")
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                if countdown > 0 { countdown -= 1 } else { t.invalidate() }
            }
        }
        .onDisappear { timer?.invalidate(); GuidanceManager.shared.stop() }
    }

    private func loadImage(_ name: String) -> UIImage? {
        if let u = Bundle.main.resourceURL?.appendingPathComponent("\(name).png"),
           let d = try? Data(contentsOf: u) { return UIImage(data: d) }
        return nil
    }
}

struct CultDeity: Identifiable {
    let id: String
    let name: String
    let latin: String
    let title: String
    let rite: String
    let imageName: String?
}

struct DeityCard: View {
    let deity: CultDeity
    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                if let name = deity.imageName,
                   let u = Bundle.main.resourceURL?.appendingPathComponent("\(name).png"),
                   let d = try? Data(contentsOf: u), let img = UIImage(data: d) {
                    Image(uiImage: img).resizable().scaledToFit()
                        .frame(maxHeight: 300).clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    Image(systemName: "moon.stars.fill").font(.system(size: 60)).foregroundColor(Theme.accent2)
                        .frame(height: 120)
                }
                Text(deity.name).font(.title3.bold()).foregroundColor(Theme.text)
                if !deity.latin.isEmpty { Text(deity.latin).font(.caption).foregroundColor(Theme.text2) }
                Text(deity.title).font(.subheadline).foregroundColor(Theme.accent)
                Text(deity.rite).font(.body).foregroundColor(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding().cardBackground()
        }.padding(.horizontal)
    }
}
