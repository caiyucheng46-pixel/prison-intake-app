import SwiftUI

/// 管理端：相册（按订单创建）+ 文档。
struct AgencyManagementView: View {
    @StateObject private var ag = AgencyManager.shared
    @State private var selectedAlbum: ExamAlbum?
    @State private var stageDraft = ""
    @State private var taglineDraft = ""
    @State private var loaded = false
    @State private var showResetConfirm = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("管理端").font(.title2.bold()).foregroundColor(Theme.text)
                    Spacer()
                    Button(role: .destructive) { showResetConfirm = true } label: {
                        Label("清空记录", systemImage: "trash.fill")
                    }.foregroundColor(Theme.danger)
                }
                Text("相册按订单创建，删除相册不删除收入记录。清空将删除本 App 全部数据。")
                    .font(.caption).foregroundColor(Theme.text2)

                Divider().background(Theme.surface2)
                Text("文档 · 自定义艺名").font(.headline).foregroundColor(Theme.text)
                VStack(alignment: .leading, spacing: 8) {
                    TextField("艺名", text: $stageDraft)
                        .textFieldStyle(.plain).foregroundColor(Theme.text)
                        .padding(10).background(Theme.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    TextField("个人简介", text: $taglineDraft)
                        .textFieldStyle(.plain).foregroundColor(Theme.text)
                        .padding(10).background(Theme.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Button("保存艺名与简介") {
                        ag.setStageName(stageDraft)
                        ag.setTagline(taglineDraft)
                    }.foregroundColor(Theme.accent)
                }

                Divider().background(Theme.surface2)
                Text("订单相册（\(ag.agencyAlbums.count)）").font(.headline).foregroundColor(Theme.text)
                ForEach(ag.agencyAlbums) { a in
                    Button { selectedAlbum = a } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "folder.fill").foregroundColor(Theme.accent)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(a.name).font(.subheadline.bold()).foregroundColor(Theme.text)
                                Text("\(AlbumManager.shared.assets(in: a.id).count) 项影像 · \(a.startTime.formatted())")
                                    .font(.caption).foregroundColor(Theme.text2)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(Theme.text2)
                        }.padding(12).background(Theme.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                if ag.agencyAlbums.isEmpty { Text("暂无订单相册。").font(.caption).foregroundColor(Theme.text2) }
            }.padding(20)
        }
        .sheet(item: $selectedAlbum) { a in
            AgencyAlbumDetailView(album: a)
        }
        .onAppear {
            if !loaded { stageDraft = ag.profile.stageName; taglineDraft = ag.profile.tagline; loaded = true }
        }
        .alert("清空星寰娱乐全部记录", isPresented: $showResetConfirm) {
            Button("取消", role: .cancel) {}
            Button("全部清空", role: .destructive) {
                ag.resetAll()
                stageDraft = ""; taglineDraft = ""
            }
        } message: {
            Text("将删除所有订单、余额、艺名档案与对应相册，不可恢复。")
        }
    }
}

struct AgencyAlbumDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    @State private var preview: MediaAsset?
    private var items: [MediaAsset] { albums.assets(in: album.id) }
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(album.name).font(.title2.bold()).foregroundColor(Theme.text)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                            ForEach(items) { a in
                                Button { preview = a } label: {
                                    if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                                       let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                                       let img = UIImage(data: d) {
                                        Image(uiImage: img).resizable().scaledToFill()
                                            .frame(maxWidth: .infinity).aspectRatio(3/4, contentMode: .fill)
                                            .clipped().clipShape(RoundedRectangle(cornerRadius: 10))
                                    } else {
                                        Image(systemName: a.kind == .video ? "video" : "photo")
                                            .font(.largeTitle).foregroundColor(Theme.text2)
                                            .frame(maxWidth: .infinity).aspectRatio(3/4, contentMode: .fill)
                                            .background(Theme.surface2)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                }
                            }
                        }
                        if items.isEmpty { Text("本订单暂无影像。").font(.caption).foregroundColor(Theme.text2) }
                    }.padding(20)
                }
            }
            .navigationTitle("订单相册")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { dismiss() } } }
            .sheet(item: $preview) { a in
                NavigationStack {
                    if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                       let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                       let img = UIImage(data: d) {
                        Image(uiImage: img).resizable().scaledToFit()
                            .navigationTitle("影像").navigationBarTitleDisplayMode(.inline)
                    }
                }
            }
        }
    }
}
