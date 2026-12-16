import SwiftUI

/// The guided pilgrimage. Four zones, scripture always available, puzzles
/// bound to penalty types, random slaps in the five-minute bewilderment rite.
struct CultPilgrimageView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var cult = CultManager.shared
    let roundID: String
    let onExit: () -> Void

    @State private var stage: Stage = .creed
    @State private var info = PersonalInfo(fullName: "", gender: "", birthDate: Date(), idNumber: "", phone: "", height: "", weight: "", allergies: "", notes: "")
    @State private var faceID: String?
    @State private var nudeSocksID: String?
    @State private var showScripture = false
    @State private var showPenalty = false
    @State private var showShameOffering = false
    @State private var showAchievements = false
    @State private var widgetExpanded = false
    @State private var showExitGate = false
    @State private var status = ""

    enum Stage: Int, CaseIterable {
        case notices = 0, creed, identity, purity, chapel, corridor, sanctuary, complete
        var title: String {
            switch self {
            case .notices: return "参拜须知"
            case .creed: return "教义卷轴"
            case .identity: return "留影"
            case .purity: return "净土"
            case .chapel: return "祠堂"
            case .corridor: return "还愿长廊"
            case .sanctuary: return "圣殿"
            case .complete: return "受印"
            }
        }
    }

    private var r: CultRound? { cult.round(withID: roundID) }
    private var docs: CultDocuments { CultDocuments.load(storage: StorageManager.shared) }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                progress
                content
            }
            // Collapsible floating widget: scripture / penalty / shame-offering
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 10) {
                        if widgetExpanded {
                            WidgetAction(icon: "book.closed.fill", label: "经书") { showScripture = true }
                            WidgetAction(icon: "exclamationmark.octagon.fill", label: "惩罚") { showPenalty = true }
                            WidgetAction(icon: "eye.fill", label: "羞耻裸照·贡品") { showShameOffering = true }
                            WidgetAction(icon: "photo.stack.fill", label: "成果查看") { showAchievements = true }
                        }
                        Button {
                            withAnimation { widgetExpanded.toggle() }
                        } label: {
                            Image(systemName: widgetExpanded ? "xmark" : "ellipsis")
                                .font(.title2).foregroundColor(Theme.bg)
                                .frame(width: 50, height: 50).background(Theme.accent)
                                .clipShape(Circle()).shadow(radius: 6)
                        }.accessibilityLabel("展开工具")
                    }
                }
                .padding(.trailing, 18).padding(.bottom, 24)
            }
        }
        .fullScreenCover(isPresented: $showScripture) { ScriptureView() }
        .fullScreenCover(isPresented: $showPenalty) { CultPenaltyPage() }
        .fullScreenCover(isPresented: $showShameOffering) {
            ShameOfferingSheet(albumID: r?.albumID ?? "")
        }
        .fullScreenCover(isPresented: $showAchievements) {
            CultAchievementsView(albumID: r?.albumID ?? "")
        }
        .fullScreenCover(isPresented: $showExitGate) {
            ExitGateView(onVerified: {
                showExitGate = false
                GuidanceManager.shared.stop()
                onExit()
            }, onCancel: { showExitGate = false })
        }
        .onAppear {
            guard let rr = cult.round(withID: roundID) else { return }
            // Restore everything the later stages depend on, not just the
            // stage marker — otherwise归档 at the end silently fails.
            if let i = rr.info { info = i }
            if let f = rr.faceID { faceID = f }
            if let n = rr.nudeSocksID { nudeSocksID = n }
            if let restored = Stage(rawValue: rr.stageIndex), restored != .complete {
                stage = restored
            }
        }
    }

    private var header: some View {
        HStack {
            Button { showExitGate = true } label: {
                Image(systemName: "lock.fill").foregroundColor(Theme.accent)
            }.frame(width: 44, height: 44)
            Spacer()
            Text("天体教 · 参拜").font(.headline).foregroundColor(Theme.text)
            Spacer()
            Text(stage.title).font(.caption).foregroundColor(Theme.text2).frame(width: 80, alignment: .trailing)
        }.padding(.horizontal, 12).padding(.top, 8)
    }

    private var progress: some View {
        HStack(spacing: 4) {
            ForEach(Stage.allCases, id: \.self) { s in
                RoundedRectangle(cornerRadius: 2)
                    .fill(s.rawValue <= stage.rawValue ? Theme.accent : Theme.surface2)
                    .frame(height: 3)
            }
        }.padding(.horizontal, 16).padding(.top, 6)
    }

    @ViewBuilder
    private var content: some View {
        switch stage {
        case .notices:
            CultNoticesView { go(.creed) }
        case .creed:
            CreedView(creed: docs.creed, gods: docs.gods) { go(.identity) }
        case .identity:
            CultIdentityView(info: $info, faceID: $faceID, nudeSocksID: $nudeSocksID, albumID: r?.albumID ?? "") {
                guard var rr = r else { return }
                rr.info = info; rr.faceID = faceID; rr.nudeSocksID = nudeSocksID
                cult.saveRound(rr)
                go(.purity)
            }
        case .purity:
            PurityRiteView { go(.chapel) }
        case .chapel:
            ChapelView(gods: docs.gods.filter { $0.zone == .chapel },
                       minors: docs.minorGods.filter { $0.zone == .chapel },
                       puzzles: docs.puzzles.filter { $0.penalty == .slap || $0.penalty == .kneel },
                       albumID: r?.albumID ?? "") { go(.corridor) }
        case .corridor:
            CorridorView(gods: docs.gods.filter { $0.zone == .corridor },
                         minors: docs.minorGods.filter { $0.zone == .corridor },
                         puzzles: docs.puzzles.filter { $0.penalty == .stand || $0.penalty == .disrobe || $0.penalty == .chant },
                         albumID: r?.albumID ?? "") { go(.sanctuary) }
        case .sanctuary:
            SanctuaryView(gods: docs.gods, minors: docs.minorGods.filter { $0.zone == .sanctuary }) {
                archive()
                go(.complete)
            }
        case .complete:
            completeView
        }
    }

    private var completeView: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "checkmark.seal.fill").font(.system(size: 70)).foregroundColor(Theme.success)
            Text("已受天体之印").font(.title.bold()).foregroundColor(Theme.text)
            Text("参拜完成，证书已归档至管理端历史记录。").font(.subheadline).foregroundColor(Theme.text2)
            if !status.isEmpty { Text(status).font(.caption).foregroundColor(Theme.accent) }
            Button { onExit() } label: { Text("完成").primaryButton() }.padding(.horizontal, 40)
            Spacer()
        }
    }

    /// Persist every stage change so quitting mid-pilgrimage resumes at the
    /// same stage instead of restarting at the creed scroll.
    private func go(_ s: Stage) {
        stage = s
        guard var rr = r else { return }
        rr.stageIndex = s.rawValue
        rr.progressTitle = s.title
        cult.saveRound(rr)
    }

    private func archive() {
        guard let f = faceID, let n = nudeSocksID else { return }
        let cert = cult.archive(roundID: roundID, info: info, faceID: f, nudeSocksID: n)
        if let cert { status = "证书 \(cert.id.prefix(8)) 已归档" }
        NetworkSync.shared.syncQuietly()
    }
}
