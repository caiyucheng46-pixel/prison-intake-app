import SwiftUI

/// 公开发行区：无偿个人创作，一律以「一套」为单位发行。
/// 一套内照片/视频种类与数量不限，自由创作，推特式信息流展示。
struct AgencyPublishView: View {
    @StateObject private var ag = AgencyManager.shared
    @State private var showCreate = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("公开发行区").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("无偿个人创作 · 按套发行 · 数量不限").font(.caption).foregroundColor(Theme.text2)
                    }
                    Spacer()
                    Button { showCreate = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundColor(Theme.accent)
                    }
                }

                ForEach(ag.publishes) { set in
                    PublishCard(set: set)
                }
                if ag.publishes.isEmpty {
                    Text("尚无发行作品。点右上角 + 发布第一套。")
                        .font(.caption).foregroundColor(Theme.text2)
                        .frame(maxWidth: .infinity).padding(.vertical, 40)
                }
            }.padding(20)
        }
        .sheet(isPresented: $showCreate) { PublishComposeView() }
    }
}

struct PublishCard: View {
    @StateObject private var ag = AgencyManager.shared
    let set: AgencyPublishSet
    @State private var playing: MediaAsset?
    private var assets: [MediaAsset] { ag.publishAssets(set) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "person.crop.circle.fill").foregroundColor(Theme.accent)
                Text(ag.displayName).font(.subheadline.bold()).foregroundColor(Theme.text)
                Spacer()
                Text(set.createdAt.formatted()).font(.caption2).foregroundColor(Theme.text2)
            }
            Text(set.title).font(.subheadline).foregroundColor(Theme.text)
            // vertical large frames, Twitter-like media grid
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                ForEach(assets) { a in
                    Button { playing = a } label: {
                        if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                           let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                           let img = UIImage(data: d) {
                            Image(uiImage: img).resizable().scaledToFill()
                                .frame(maxWidth: .infinity).aspectRatio(3/4, contentMode: .fill)
                                .clipped().clipShape(RoundedRectangle(cornerRadius: 8))
                        } else {
                            Image(systemName: a.kind == .video ? "video" : "photo")
                                .font(.largeTitle).foregroundColor(Theme.text2)
                                .frame(maxWidth: .infinity).aspectRatio(3/4, contentMode: .fill)
                                .background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
            HStack(spacing: 18) {
                Button { ag.likePublishSet(set) } label: {
                    Label("\(set.likes)", systemImage: "heart.fill")
                }.foregroundColor(Theme.danger)
                Text("\(assets.count) 项影像").font(.caption).foregroundColor(Theme.text2)
                Spacer()
                Button(role: .destructive) { ag.deletePublishSet(set) } label: {
                    Image(systemName: "trash")
                }.foregroundColor(Theme.text2)
            }.font(.caption)
        }
        .padding(14).background(Theme.surface2)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .sheet(item: $playing) { a in
            NavigationStack {
                if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                   let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                   let img = UIImage(data: d) {
                    Image(uiImage: img).resizable().scaledToFit()
                        .navigationTitle("作品").navigationBarTitleDisplayMode(.inline)
                }
            }
        }
    }
}

/// 创作一套：可从本轮相册与个人图库自由选 n 张/段，无数量限制。
struct PublishComposeView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var ag = AgencyManager.shared
    @State private var title = ""
    @State private var selected: Set<String> = []

    private var candidates: [MediaAsset] {
        var ids = Set<String>()
        var out: [MediaAsset] = []
        for a in albums.albums where a.owner == .agency || a.owner == .spolia {
            for asset in albums.assets(in: a.id) where !ids.contains(asset.id) {
                ids.insert(asset.id); out.append(asset)
            }
        }
        return out
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("发行一套作品").font(.title2.bold()).foregroundColor(Theme.text)
                        TextField("标题", text: $title)
                            .textFieldStyle(.plain).foregroundColor(Theme.text)
                            .padding(10).background(Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Text("已选 \(selected.count) 项 · 照片/视频数量不限")
                            .font(.caption).foregroundColor(Theme.text2)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                            ForEach(candidates) { a in
                                Button {
                                    if selected.contains(a.id) { selected.remove(a.id) } else { selected.insert(a.id) }
                                } label: {
                                    ZStack(alignment: .topTrailing) {
                                        if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                                           let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                                           let img = UIImage(data: d) {
                                            Image(uiImage: img).resizable().scaledToFill()
                                                .frame(height: 100).clipped()
                                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                        } else {
                                            Rectangle().fill(Theme.surface2).frame(height: 100)
                                        }
                                        if selected.contains(a.id) {
                                            Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.success).padding(4)
                                        }
                                    }
                                }
                            }
                        }
                        Button {
                            ag.createPublishSet(title: title.isEmpty ? "无题作品" : title,
                                                 assetIDs: Array(selected))
                            dismiss()
                        } label: { Text("发行这一套").primaryButton() }
                            .disabled(selected.isEmpty).opacity(selected.isEmpty ? 0.5 : 1)
                    }.padding(20)
                }
            }
            .navigationTitle("发行")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("取消") { dismiss() } } }
        }
    }
}
