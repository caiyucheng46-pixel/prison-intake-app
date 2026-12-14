import SwiftUI

/// The guided pilgrimage. Four zones, scripture always available, puzzles
/// bound to penalty types, random slaps in the five-minute bewilderment rite.
struct CultPilgrimageView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var cult = CultManager.shared
    let onExit: () -> Void

    @State private var stage: Stage = .creed
    @State private var info = PersonalInfo(fullName: "", gender: "", birthDate: Date(), idNumber: "", phone: "", height: "", weight: "", allergies: "", notes: "")
    @State private var faceID: String?
    @State private var nudeSocksID: String?
    @State private var showScripture = false
    @State private var showExitGate = false
    @State private var status = ""

    enum Stage: Int, CaseIterable {
        case creed = 0, identity, purity, chapel, corridor, sanctuary, complete
        var title: String {
            switch self {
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

    private var r: CultRound? { cult.round }
    private var docs: CultDocuments { CultDocuments.load(storage: StorageManager.shared) }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                progress
                content
            }
            // Always-available scripture button
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button { showScripture = true } label: {
                        Image(systemName: "book.closed.fill").font(.title2)
                            .foregroundColor(Theme.bg)
                            .frame(width: 50, height: 50).background(Theme.accent)
                            .clipShape(Circle()).shadow(radius: 6)
                    }.accessibilityLabel("打开经书")
                }
                .padding(.trailing, 18).padding(.bottom, 24)
            }
        }
        .fullScreenCover(isPresented: $showScripture) { ScriptureView() }
        .fullScreenCover(isPresented: $showExitGate) {
            ExitGateView(onVerified: {
                showExitGate = false
                GuidanceManager.shared.stop()
                onExit()
            }, onCancel: { showExitGate = false })
        }
        .onAppear { _ = cult.ensureRound() }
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
        case .creed:
            CreedView(creed: docs.creed, gods: docs.gods) { stage = .identity }
        case .identity:
            CultIdentityView(info: $info, faceID: $faceID, nudeSocksID: $nudeSocksID, albumID: r?.albumID ?? "") {
                guard var rr = r else { return }
                rr.info = info; rr.faceID = faceID; rr.nudeSocksID = nudeSocksID
                cult.saveRound(rr)
                stage = .purity
            }
        case .purity:
            PurityRiteView { stage = .chapel }
        case .chapel:
            ChapelView(gods: docs.gods.filter { $0.zone == .chapel },
                       minors: docs.minorGods.filter { $0.zone == .chapel },
                       puzzles: docs.puzzles.filter { $0.penalty == .slap || $0.penalty == .kneel }) { stage = .corridor }
        case .corridor:
            CorridorView(gods: docs.gods.filter { $0.zone == .corridor },
                         minors: docs.minorGods.filter { $0.zone == .corridor },
                         puzzles: docs.puzzles.filter { $0.penalty == .stand || $0.penalty == .disrobe || $0.penalty == .chant }) { stage = .sanctuary }
        case .sanctuary:
            SanctuaryView(gods: docs.gods, minors: docs.minorGods.filter { $0.zone == .sanctuary }) {
                archive()
                stage = .complete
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

    private func archive() {
        guard let f = faceID, let n = nudeSocksID else { return }
        let cert = cult.archive(info: info, faceID: f, nudeSocksID: n)
        status = "证书 \(cert.id.prefix(8)) 已归档"
        NetworkSync.shared.syncQuietly()
    }
}
