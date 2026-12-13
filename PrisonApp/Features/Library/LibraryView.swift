import SwiftUI

/// Distinct route type to avoid clashing with the outer album-level
/// navigationDestination(for: String.self) in LibraryView.
struct AssetRoute: Hashable {
    let id: String
}

struct LibraryView: View {
    @EnvironmentObject var albums: AlbumManager
    @State private var search = ""
    @State private var albumToDelete: ExamAlbum?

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
                        Text("影像资料库").font(.largeTitle.bold()).foregroundColor(Theme.text)
                        Spacer()
                        Image(systemName: "lock.shield.fill").foregroundColor(Theme.success)
                    }
                    .padding(.horizontal, 20).padding(.top, 12)
                    Text("按每次检查开始时间戳建相册 · 进入无需密码 · 全部加密")
                        .font(.caption).foregroundColor(Theme.text2)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20)

                    HStack {
                        Image(systemName: "magnifyingglass").foregroundColor(Theme.text2)
                        TextField("搜索相册", text: $search).textFieldStyle(.plain).foregroundColor(Theme.text)
                    }
                    .padding(12).background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 20).padding(.top, 10)

                    List {
                        ForEach(filtered) { album in
                            NavigationLink(value: album.id) {
                                LibraryAlbumRow(album: album)
                            }
                            .listRowBackground(Theme.surface)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) { albumToDelete = album } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .listStyle(.plain).scrollContentBackground(.hidden)
                }
            }
            .navigationDestination(for: String.self) { id in
                if let album = albums.albums.first(where: { $0.id == id }) {
                    LibraryAlbumView(album: album)
                }
            }
            .alert("删除相册", isPresented: Binding(
                get: { albumToDelete != nil },
                set: { if !$0 { albumToDelete = nil } }
            )) {
                Button("取消", role: .cancel) { albumToDelete = nil }
                Button("永久删除", role: .destructive) {
                    if let a = albumToDelete { albums.deleteAlbum(id: a.id) }
                    albumToDelete = nil
                }
            } message: {
                Text("将销毁该相册密钥、覆写并删除全部影像与报告，同时取消进行中的入监检查，各端同步移除。此操作不可撤销。")
            }
        }
    }
}

struct LibraryAlbumRow: View {
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "photo.stack.fill").font(.title2).foregroundColor(Theme.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(album.name).font(.subheadline.bold()).foregroundColor(Theme.text)
                Text("\(album.assetIDs.count) 影像 · \(album.reportIDs.count) 报告")
                    .font(.caption).foregroundColor(Theme.text2)
            }
            Spacer()
            Image(systemName: "lock.fill").foregroundColor(Theme.text2).font(.caption)
        }
        .padding(.vertical, 4)
    }
}

struct LibraryAlbumView: View {
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    private var assets: [MediaAsset] { albums.assets(in: album.id) }
    private var grid: [GridItem] { [GridItem(.adaptive(minimum: 100), spacing: 8)] }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(album.name).font(.title3.bold()).foregroundColor(Theme.text)
                    Text("\(album.startTime.formatted()) · \(assets.count) 个加密影像")
                        .font(.caption).foregroundColor(Theme.text2)
                    LazyVGrid(columns: grid, spacing: 8) {
                        ForEach(assets) { a in
                            NavigationLink(value: AssetRoute(id: a.id)) {
                                AssetThumb(asset: a)
                            }
                        }
                    }
                }.padding(16)
            }
            .navigationDestination(for: AssetRoute.self) { route in
                if let a = assets.first(where: { $0.id == route.id }) { AssetDetailView(asset: a) }
            }
        }
    }
}
