import SwiftUI

struct DoctorHomeView: View {
    @EnvironmentObject var albums: AlbumManager
    @EnvironmentObject var sync: NetworkSync
    @State private var search = ""
    @State private var showConfig = false
    @State private var showDocuments = false

    private var filtered: [ExamAlbum] {
        albums.albums.filter { $0.owner != .course }
            .filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    HStack {
                        Text("管理端").font(.largeTitle.bold()).foregroundColor(Theme.text)
                        Spacer()
                        HStack(spacing: 14) {
                            Button { showDocuments = true } label: {
                                Image(systemName: "doc.text.magnifyingglass").font(.title2).foregroundColor(Theme.accent)
                            }
                            Button { showConfig = true } label: {
                                Image(systemName: "gearshape").font(.title2).foregroundColor(Theme.text)
                            }
                        }
                    }
                    .padding(.horizontal, 20).padding(.top, 12)

                    HStack {
                        Image(systemName: "magnifyingglass").foregroundColor(Theme.text2)
                        TextField("搜索相册（按检查时间戳）", text: $search)
                            .foregroundColor(Theme.text).textFieldStyle(.plain)
                    }
                    .padding(12).background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 20).padding(.top, 8)

                    List {
                        ForEach(filtered) { album in
                            NavigationLink(value: album.id) {
                                AlbumRow(album: album)
                            }
                            .listRowBackground(Theme.surface)
                        }
                        .onDelete { idx in
                            let targets = idx.map { filtered[$0] }
                            for a in targets { albums.deleteAlbum(id: a.id) }
                        }
                    }
                    .listStyle(.plain).scrollContentBackground(.hidden)

                    HStack(spacing: 12) {
                        Button { sync.syncQuietly() } label: {
                            Label(sync.isSyncing ? "同步中" : "备份到笔记本", systemImage: "icloud.and.arrow.up")
                                .font(.subheadline).foregroundColor(Theme.accent)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Theme.surface2).clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(.horizontal, 20).padding(.bottom, 8)
                }
            }
            .navigationDestination(for: String.self) { id in
                if let album = albums.albums.first(where: { $0.id == id }) {
                    DoctorAlbumView(album: album)
                }
            }
            .sheet(isPresented: $showConfig) { ConfigEditorView() }
            .sheet(isPresented: $showDocuments) { DocumentsEditorView() }
        }
    }
}

struct AlbumRow: View {
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    var body: some View {
        let active = albums.sessions(in: album.id).contains { !$0.doctorConfirmed && $0.status != .cancelled && $0.status != .awaitingDoctor }
        let done = !albums.reports(in: album.id).isEmpty
        HStack(spacing: 14) {
            Image(systemName: album.assetIDs.isEmpty ? "folder" : (done ? "doc.text.fill" : "folder.fill"))
                .font(.title2).foregroundColor(done ? Theme.success : Theme.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(album.name).font(.subheadline.bold()).foregroundColor(Theme.text)
                Text("\(album.assetIDs.count) 个影像 · \(album.sessionIDs.count) 次记录")
                    .font(.caption).foregroundColor(Theme.text2)
            }
            Spacer()
            if active {
                Text("进行中").font(.caption2).padding(6)
                    .background(Theme.accent.opacity(0.2)).foregroundColor(Theme.accent)
                    .clipShape(Capsule())
            } else if done {
                Text("已出报告").font(.caption2).padding(6)
                    .background(Theme.success.opacity(0.2)).foregroundColor(Theme.success)
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 6)
    }
}

extension AlbumManager {
    func reports(in albumID: String) -> [ExamReport] {
        guard let album = albums.first(where: { $0.id == albumID }) else { return [] }
        return album.reportIDs.compactMap { reports[$0] }
    }
}
