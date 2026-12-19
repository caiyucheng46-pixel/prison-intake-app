import SwiftUI

/// 公开发行区：无偿个人创作，一律以「一套」为单位发行。
/// 一套内照片/视频种类与数量不限，自由创作，推特式信息流展示。
struct AgencyPublishView: View {
    @StateObject private var ag = AgencyManager.shared
    @State private var showStudio = false
    var body: some View {
        ZStack {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("公开发行区").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("无偿个人创作 · 按套发行 · 数量不限").font(.caption).foregroundColor(Theme.text2)
                }

                ForEach(ag.publishes) { set in
                    PublishCard(set: set)
                }
                if ag.publishes.isEmpty {
                    Text("尚无发行作品。点右下角按钮创作第一套。")
                        .font(.caption).foregroundColor(Theme.text2)
                        .frame(maxWidth: .infinity).padding(.vertical, 40)
                }
            }.padding(20)
        }
        // Twitter-style FAB
        VStack {
            Spacer()
            HStack {
                Spacer()
                Button { showStudio = true } label: {
                    Image(systemName: "plus").font(.title.bold()).foregroundColor(.white)
                        .frame(width: 56, height: 56).background(Theme.accent)
                        .clipShape(Circle()).shadow(radius: 8)
                }.accessibilityLabel("发布作品")
            }.padding(.trailing, 20).padding(.bottom, 24)
        }
        }
        .fullScreenCover(isPresented: $showStudio) {
            AgencyPublishStudioView { showStudio = false }
        }
    }
}

struct PublishCard: View {
    @StateObject private var ag = AgencyManager.shared
    @StateObject private var x = XManager.shared
    let set: AgencyPublishSet
    @State private var playing: MediaAsset?
    @State private var showComments = false
    private var assets: [MediaAsset] { ag.publishAssets(set) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "person.crop.circle.fill").foregroundColor(Theme.accent)
                Text(ag.displayName).font(.subheadline.bold()).foregroundColor(Theme.text)
                Spacer()
                Text(set.createdAt.formatted()).font(.caption2).foregroundColor(Theme.text2)
            }
            // Twitter-style post body: title as the lead line, intro as copy.
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(set.title).font(.subheadline.bold()).foregroundColor(Theme.text)
                    if set.isPaid {
                        Text("付费 \(String(format: "%.0f", set.price)) USDT")
                            .font(.caption2.bold()).foregroundColor(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Theme.danger).clipShape(Capsule())
                    }
                }
                if !set.intro.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(set.intro).font(.subheadline).foregroundColor(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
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
                Button { showComments.toggle() } label: {
                    Label("\(x.comments(for: set.id).count) 条 X 评论", systemImage: "bubble.left")
                }.foregroundColor(Theme.accent)
                Text("\(assets.count) 项影像").font(.caption).foregroundColor(Theme.text2)
                Spacer()
                Button(role: .destructive) { ag.deletePublishSet(set) } label: {
                    Image(systemName: "trash")
                }.foregroundColor(Theme.text2)
            }.font(.caption)

            // 星寰侧：查看 X 上的评论并以博主身份回复
            if showComments {
                AgencyXCommentsPanel(set: set)
            }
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

/// 星寰侧：查看 X 上对本作品的评论，并以博主身份回复（回复会显示在 X 的评论下方）。
struct AgencyXCommentsPanel: View {
    @StateObject private var x = XManager.shared
    let set: AgencyPublishSet
    @State private var replyTo: String? = nil
    @State private var replyText = ""

    private var tops: [XComment] { x.comments(for: set.id).filter { $0.replyTo == nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("X 上的评论").font(.caption.bold()).foregroundColor(Theme.text2)
            if tops.isEmpty {
                Text("暂无评论").font(.caption2).foregroundColor(Theme.text2)
            }
            ForEach(tops) { c in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Text(c.authorName).font(.caption.bold()).foregroundColor(Theme.text)
                        Text("@\(c.authorHandle)").font(.caption2).foregroundColor(Theme.text2)
                        Spacer()
                        Button { replyTo = c.id; replyText = "" } label: {
                            Image(systemName: "arrowshape.turn.up.left").foregroundColor(Theme.accent)
                        }
                    }
                    Text(c.text).font(.caption).foregroundColor(Theme.text)
                    ForEach(x.replies(to: c.id)) { r in
                        HStack(alignment: .top, spacing: 5) {
                            Image(systemName: "arrow.turn.down.right").font(.caption2).foregroundColor(Theme.accent2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("你（博主）").font(.caption2.bold()).foregroundColor(Theme.accent)
                                Text(r.text).font(.caption2).foregroundColor(Theme.text2)
                            }
                        }
                    }
                }
                .padding(8).background(Theme.surface).clipShape(RoundedRectangle(cornerRadius: 8))
            }
            HStack {
                TextField(replyTo == nil ? "以博主身份回复（点某条评论的回复箭头）" : "回复内容…", text: $replyText)
                    .textFieldStyle(.plain).foregroundColor(Theme.text)
                    .padding(8).background(Theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                Button("发送") {
                    let t = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return }
                    x.replyAsOfficial(setID: set.id, text: t, to: replyTo)
                    replyText = ""; replyTo = nil
                }.foregroundColor(Theme.accent).disabled(replyText.isEmpty)
            }
            if replyTo != nil {
                Button("取消回复") { replyTo = nil; replyText = "" }
                    .font(.caption2).foregroundColor(Theme.text2)
            }
        }
        .padding(10).background(Theme.surface2.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

/// 创作一套：可从本轮相册与个人图库自由选 n 张/段，无数量限制。
struct PublishComposeView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var ag = AgencyManager.shared
    @State private var title = ""
    @State private var intro = ""
    @State private var isPaid = false
    @State private var price = "50"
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
                        TextField("文字介绍（选填）", text: $intro, axis: .vertical)
                            .lineLimit(3...6)
                            .textFieldStyle(.plain).foregroundColor(Theme.text)
                            .padding(10).background(Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Toggle("设为付费作品（在 X 买断后解锁）", isOn: $isPaid)
                            .foregroundColor(Theme.text)
                        if isPaid {
                            TextField("买断价（USDT）", text: $price)
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.plain).foregroundColor(Theme.text)
                                .padding(10).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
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
                                                 intro: intro,
                                                 assetIDs: Array(selected),
                                                 isPaid: isPaid,
                                                 price: Double(price) ?? 0)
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

/// 发行创作：复用创作区相机，创作完打包进发行区（一套）。
struct AgencyPublishStudioView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var ag = AgencyManager.shared
    @Environment(\.dismiss) private var dismiss
    let onDone: () -> Void

    @State private var draftAlbumID = "agency-publish-\(UUID().uuidString.prefix(8))"
    @State private var tab = 0
    @State private var title = ""
    @State private var intro = ""
    @State private var isPaid = false
    @State private var price = "50"
    @State private var packaged = false
    @State private var showDiscard = false

    private var draftCount: Int { albums.assets(in: draftAlbumID).count }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if packaged {
                    VStack(spacing: 18) {
                        Image(systemName: "checkmark.seal.fill").font(.system(size: 60)).foregroundColor(Theme.success)
                        Text("已发行一套作品").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("共 \(draftCount) 项影像").font(.caption).foregroundColor(Theme.text2)
                        Button("完成") { onDone(); dismiss() }.primaryButton()
                    }.padding()
                } else {
                    VStack(spacing: 0) {
                        Picker("入口", selection: $tab) {
                            Text("相机").tag(0)
                            Text("草稿相册").tag(1)
                        }.pickerStyle(.segmented).padding()

                        if tab == 0 {
                            AgencyCreateCameraView(albumID: draftAlbumID, order: nil)
                        } else {
                            AgencyCreateAlbumView(albumID: draftAlbumID)
                        }

                        VStack(spacing: 8) {
                            TextField("作品标题（可留空）", text: $title)
                                .textFieldStyle(.plain).foregroundColor(Theme.text)
                                .padding(10).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            TextField("文字介绍（选填）", text: $intro, axis: .vertical)
                                .lineLimit(3...6)
                                .textFieldStyle(.plain).foregroundColor(Theme.text)
                                .padding(10).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            Toggle("设为付费作品", isOn: $isPaid).foregroundColor(Theme.text)
                            if isPaid {
                                TextField("买断价（USDT）", text: $price)
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.plain).foregroundColor(Theme.text)
                                    .padding(10).background(Theme.surface2)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            HStack(spacing: 12) {
                                Button {
                                    let ids = albums.assets(in: draftAlbumID).map { $0.id }
                                    ag.createPublishSet(
                                        title: title.isEmpty ? "无题作品" : title,
                                        intro: intro,
                                        assetIDs: ids,
                                        isPaid: isPaid,
                                        price: Double(price) ?? 0
                                    )
                                    packaged = true
                                } label: { Text("打包发行（\(draftCount) 项）").primaryButton() }
                                    .disabled(draftCount == 0).opacity(draftCount == 0 ? 0.5 : 1)
                                Button(role: .destructive) { showDiscard = true } label: {
                                    Text("放弃").foregroundColor(Theme.danger)
                                }
                            }
                        }.padding(12)
                    }
                }
            }
            .navigationTitle("发行创作")
            .navigationBarTitleDisplayMode(.inline)
            .alert("放弃创作", isPresented: $showDiscard) {
                Button("继续", role: .cancel) {}
                Button("放弃", role: .destructive) { onDone(); dismiss() }
            }
        }
    }
}
