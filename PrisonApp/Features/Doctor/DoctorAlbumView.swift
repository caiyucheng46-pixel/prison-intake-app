import SwiftUI

struct DoctorAlbumView: View {
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    @State private var selectedKind: MediaKind? = nil
    @State private var showReportEditor = false

    private var allAssets: [MediaAsset] { albums.assets(in: album.id) }
    private var filtered: [MediaAsset] {
        guard let k = selectedKind else { return allAssets }
        return allAssets.filter { $0.kind == k }
    }
    private var sessions: [ExamSession] { albums.sessions(in: album.id) }
    private var isConfirmed: Bool { sessions.allSatisfy { $0.doctorConfirmed } }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(album.name).font(.title2.bold()).foregroundColor(Theme.text)
                    Text("开始时间：\(album.startTime.formatted())").font(.caption).foregroundColor(Theme.text2)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            FilterChip(title: "全部", active: selectedKind == nil) { selectedKind = nil }
                            ForEach([MediaKind.photo, .video, .signature], id: \.self) { k in
                                FilterChip(title: kindName(k), active: selectedKind == k) { selectedKind = k }
                            }
                        }
                    }

                    // Grouped by check item (category album)
                    ForEach(grouped, id: \.key) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group.key).font(.headline).foregroundColor(Theme.accent)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                                ForEach(group.assets) { asset in
                                    NavigationLink(value: asset.id) {
                                        AssetThumb(asset: asset)
                                    }
                                }
                            }
                        }
                    }

                    Divider().background(Theme.surface2).padding(.vertical, 8)

                    VStack(spacing: 12) {
                        Button { showReportEditor = true } label: {
                            Label("撰写体检报告", systemImage: "square.and.pencil").primaryButton()
                        }
                        Button {
                            confirmExam()
                        } label: {
                            Label(isConfirmed ? "本次检查已结束" : "确认检查结束", systemImage: "checkmark.seal.fill")
                                .primaryButton(disabled: isConfirmed)
                        }
                        .disabled(isConfirmed)
                    }
                }
                .padding(20)
            }
            .navigationDestination(for: String.self) { dest in
                if let asset = allAssets.first(where: { $0.id == dest }) {
                    AssetDetailView(asset: asset)
                }
            }
            .sheet(isPresented: $showReportEditor) {
                NavigationStack {
                    ReportEditorView(album: album)
                }
            }
        }
    }

    private func kindName(_ k: MediaKind) -> String {
        switch k { case .photo: return "照片"; case .video: return "视频"; case .signature: return "签名"; default: return "其他" }
    }

    private var grouped: [(key: String, assets: [MediaAsset])] {
        let groups = Dictionary(grouping: filtered) { a -> String in
            guard let cid = a.checkItemID else { return "基础与核验" }
            return albums.config.items.first { $0.id == cid }?.name ?? cid
        }
        return groups.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    private func confirmExam() {
        for s in sessions {
            var u = s
            u.doctorConfirmed = true
            if u.status == .inProgress || u.status == .awaitingDoctor { u.status = .completed }
            albums.updateSession(u)
        }
        GuidanceManager.shared.speak("本次检查已由医生工作站确认结束")
    }
}

struct FilterChip: View {
    let title: String
    let active: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(active ? Theme.accent : Theme.surface2)
                .foregroundColor(active ? .white : Theme.text2)
                .clipShape(Capsule())
        }
    }
}

struct AssetThumb: View {
    @EnvironmentObject var albums: AlbumManager
    let asset: MediaAsset
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if let data = try? StorageManager.shared.temporaryPlainThumb(for: asset),
               let img = UIImage(data: data) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                Rectangle().fill(Theme.surface2)
                Image(systemName: asset.kind == .video ? "video" : "photo")
                    .foregroundColor(Theme.text2)
            }
            if asset.kind == .video {
                Image(systemName: "play.circle.fill").foregroundColor(.white)
                    .padding(6)
            }
        }
        .frame(width: 110, height: 110)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityLabel("\(asset.kind == .video ? "视频" : "照片")，\(asset.caption ?? "")")
    }
}
