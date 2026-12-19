import SwiftUI
import CoreImage.CIFilterBuiltins

/// 天体教金标博主发布的文字动态推文（从天体教管理端发布）。
struct XCultPostCard: View {
    @StateObject private var x = XManager.shared
    let post: XCultPost
    let onProfile: (XAccount) -> Void
    @State private var showComments = false
    @State private var showShare = false

    private var author: XAccount? { x.cultOfficial }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                if let a = author { XAvatar(account: a, size: 42, onTap: { onProfile(a) }) }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        if let a = author {
                            Text(a.displayName).font(.subheadline.bold()).foregroundColor(XTheme.text)
                                .onTapGesture { onProfile(a) }
                            XVerifiedBadge(account: a)
                            Text("@\(a.handle)").font(.subheadline).foregroundColor(XTheme.text2)
                                .onTapGesture { onProfile(a) }
                        }
                        Text("·").foregroundColor(XTheme.text2)
                        Text(post.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.subheadline).foregroundColor(XTheme.text2)
                    }
                    Text(post.text).font(.body).foregroundColor(XTheme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Button { showComments = true } label: {
                    Label("\(XCount(x.comments(for: post.id).count))", systemImage: "bubble.left")
                        .foregroundColor(XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { showShare = true } label: {
                    Image(systemName: "arrow.2.squarepath").foregroundColor(XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { x.toggleLike(post.id) } label: {
                    Label("\(XCount((x.isLiked(post.id) ? 1 : 0)))",
                          systemImage: x.isLiked(post.id) ? "heart.fill" : "heart")
                        .foregroundColor(x.isLiked(post.id) ? XTheme.red : XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { } label: {
                    Image(systemName: "chart.bar.xaxis").foregroundColor(XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { x.toggleBookmark(post.id) } label: {
                    Image(systemName: x.isBookmarked(post.id) ? "bookmark.fill" : "bookmark")
                        .foregroundColor(x.isBookmarked(post.id) ? XTheme.blue : XTheme.text2)
                }
            }
            .font(.caption).padding(.top, 2)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .onAppear { x.markViewed(post.id) }
        .sheet(isPresented: $showComments) { XSpoliaCommentsView(postID: post.id) }
        .sheet(isPresented: $showShare) {
            ShareSheetBridge(items: [post.text], onFinish: { showShare = false })
        }
    }
}

/// 天体教金标博主发布的「战利品证书」推文。
/// 展示带二维码的证书卡，并提供只读入口——在 X 内直接进入战利品相册，
/// 只读、无需现场上供、无删除/上传入口。
struct XSpoliaTweetCard: View {
    @StateObject private var x = XManager.shared
    let post: XSpoliaPost
    let onProfile: (XAccount) -> Void
    @State private var showReadOnly = false
    @State private var showComments = false
    @State private var showShare = false

    private var author: XAccount? { x.cultOfficial }
    /// push 到只读相册时从 registry 取最新对象（战利品可能被清空/删除）
    private var spolia: CultSpolia? { CultSpoliaManager.shared.find(token: post.token) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                if let a = author { XAvatar(account: a, size: 42, onTap: { onProfile(a) }) }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if let a = author {
                            Text(a.displayName).font(.subheadline.bold()).foregroundColor(XTheme.text)
                                .onTapGesture { onProfile(a) }
                            XVerifiedBadge(account: a)
                            Text("@\(a.handle)").font(.subheadline).foregroundColor(XTheme.text2)
                                .onTapGesture { onProfile(a) }
                        }
                        Text("·").foregroundColor(XTheme.text2)
                        Text(post.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.subheadline).foregroundColor(XTheme.text2)
                    }
                    Text("斯波莉娅 · 战利品证书").font(.body.bold()).foregroundColor(XTheme.text)
                    Text("证书等级：\(post.tier) · 已上供 \(post.offeredCount) 张 · 凭证 \(post.token)")
                        .font(.caption).foregroundColor(XTheme.text2)
                }
            }

            // 证书卡：二维码 + 等级，推特式媒体卡
            Button { showReadOnly = true } label: {
                XSpoliaCertificateCard(post: post)
            }
            .buttonStyle(.plain)

            // 只读入口：直接进战利品相册，无需上供
            Button {
                showReadOnly = true
            } label: {
                HStack {
                    Image(systemName: "lock.doc.fill")
                    Text("进入战利品相册（只读 · 无需上供）")
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .font(.caption.bold()).foregroundColor(XTheme.blue)
                .padding(.vertical, 10).padding(.horizontal, 12)
                .background(XTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }.buttonStyle(.plain)
            .disabled(spolia == nil)
            .opacity(spolia == nil ? 0.4 : 1)

            // 互动栏
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Button { showComments = true } label: {
                    Label("\(XCount(x.comments(for: post.id).count))", systemImage: "bubble.left")
                        .foregroundColor(XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { showShare = true } label: {
                    Label("\(XCount(post.offeredCount * 3))", systemImage: "arrow.2.squarepath")
                        .foregroundColor(XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { x.toggleLike(post.id) } label: {
                    Label("\(XCount(post.offeredCount * 5 + (x.isLiked(post.id) ? 1 : 0)))",
                          systemImage: x.isLiked(post.id) ? "heart.fill" : "heart")
                        .foregroundColor(x.isLiked(post.id) ? XTheme.red : XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { } label: {
                    Label("\(XCount(post.offeredCount * 11 + 7))", systemImage: "chart.bar.xaxis")
                        .foregroundColor(XTheme.text2)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Button { x.toggleBookmark(post.id) } label: {
                    Image(systemName: x.isBookmarked(post.id) ? "bookmark.fill" : "bookmark")
                        .foregroundColor(x.isBookmarked(post.id) ? XTheme.blue : XTheme.text2)
                }
            }
            .font(.caption)
            .padding(.top, 2)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .onAppear { x.markViewed(post.id) }
        .sheet(isPresented: $showReadOnly) {
            if let s = spolia { XSpoliaReadOnlyView(spolia: s) }
        }
        .sheet(isPresented: $showComments) { XSpoliaCommentsView(postID: post.id) }
        .sheet(isPresented: $showShare) {
            ShareSheetBridge(items: ["天体教战利品证书 · \(post.tier) · \(post.token)"],
                             onFinish: { showShare = false })
        }
    }
}

/// 证书卡：金标主题 + 二维码（不透明 token）+ 等级 + 上供数。
struct XSpoliaCertificateCard: View {
    let post: XSpoliaPost
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "checkmark.seal.fill").foregroundColor(XTheme.gold)
                Text("天体教 · 斯波莉娅认证证书").font(.caption.bold()).foregroundColor(XTheme.gold)
                Spacer()
            }
            HStack(spacing: 14) {
                XQRCode(text: post.token, size: 116)
                VStack(alignment: .leading, spacing: 6) {
                    Text("等级").font(.caption2).foregroundColor(XTheme.text2)
                    Text(post.tier).font(.title3.bold()).foregroundColor(XTheme.text)
                    Text("上供 \(post.offeredCount) 张").font(.caption).foregroundColor(XTheme.text2)
                    Text("凭证").font(.caption2).foregroundColor(XTheme.text2)
                    Text(post.token).font(.caption2.bold()).foregroundColor(XTheme.gold)
                        .lineLimit(1).textSelection(.enabled)
                }
                Spacer(minLength: 0)
            }
            Text("二维码仅本 App 扫码有效 · 不含隐私、哈希或加密内容")
                .font(.caption2).foregroundColor(XTheme.text2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(XTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(XTheme.gold.opacity(0.45), lineWidth: 1))
    }
}

/// 二维码图（内存生成，不落盘）
struct XQRCode: View {
    let text: String
    var size: CGFloat = 160
    var body: some View {
        Group {
            if let img = makeQR(text) {
                Image(uiImage: img).interpolation(.none).resizable().scaledToFit()
                    .frame(width: size, height: size)
                    .padding(8).background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Rectangle().fill(Color.white).frame(width: size, height: size)
            }
        }
    }
    private func makeQR(_ s: String) -> UIImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(s.utf8)
        f.correctionLevel = "M"
        guard let out = f.outputImage else { return nil }
        let scaled = out.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        return UIImage(ciImage: scaled)
    }
}

/// X 内只读战利品相册：直接进入，无需现场上供，无删除/上传/清空入口。
struct XSpoliaReadOnlyView: View {
    @StateObject private var spoliaMgr = CultSpoliaManager.shared
    @State var spolia: CultSpolia
    @Environment(\.dismiss) private var dismiss
    @State private var preview: MediaAsset?

    private var items: [MediaAsset] { spoliaMgr.assets(for: spolia) }

    var body: some View {
        NavigationStack {
            ZStack {
                XTheme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Image(systemName: "checkmark.seal.fill").foregroundColor(XTheme.gold)
                            Text("斯波莉娅 · 战利品相册").font(.title3.bold()).foregroundColor(XTheme.text)
                        }
                        Text("只读模式 · 等级 \(spolia.tier) · 上供 \(items.count) 张 · \(spolia.id)")
                            .font(.caption).foregroundColor(XTheme.text2)
                            .textSelection(.enabled)
                        XSpoliaCertificateCard(post: XSpoliaPost(
                            id: "spolia-post-\(spolia.id)", token: spolia.id,
                            spoliaID: spolia.albumID, certID: "", tier: spolia.tier,
                            offeredCount: items.count, createdAt: spolia.createdAt
                        ))
                        if items.isEmpty {
                            Text("相册暂无影像").font(.caption).foregroundColor(XTheme.text2)
                                .padding(.vertical, 30)
                        } else {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 6)], spacing: 6) {
                                ForEach(items) { a in
                                    Button { preview = a } label: {
                                        XSpoliaReadOnlyThumb(asset: a)
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }.padding(16)
                }
            }
            .navigationTitle("战利品（只读）")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }.foregroundColor(XTheme.blue)
                }
            }
            .sheet(item: $preview) { a in
                NavigationStack {
                    ZStack {
                        XTheme.bg.ignoresSafeArea()
                        if let img = secureImage(a) {
                            Image(uiImage: img).resizable().scaledToFit().padding()
                        } else {
                            Text("影像不可用").foregroundColor(XTheme.text2)
                        }
                    }
                    .navigationTitle("战利品").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("完成") { preview = nil }.foregroundColor(XTheme.blue)
                        }
                    }
                }
            }
        }
    }

    /// 只读缩略图：只内存解密，不落盘，不调用任何 temporaryPlainURL。
    private func secureImage(_ a: MediaAsset) -> UIImage? {
        if let data = try? StorageManager.shared.temporaryPlainThumb(for: a),
           let img = UIImage(data: data) { return img }
        guard let key = try? CryptoManager.shared.albumKey(for: a.albumID, create: false),
              let raw = try? Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)),
              let plain = try? CryptoManager.shared.open(raw, using: key) else { return nil }
        return UIImage(data: plain)
    }
}

struct XSpoliaReadOnlyThumb: View {
    let asset: MediaAsset
    var body: some View {
        ZStack {
            if let key = try? CryptoManager.shared.albumKey(for: asset.albumID, create: false),
               let d = try? CryptoManager.shared.open(
                   Data(contentsOf: StorageManager.shared.mediaURL(for: asset.encryptedFileName)), using: key),
               let img = UIImage(data: d) {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(height: 100).clipped()
            } else {
                Rectangle().fill(XTheme.surface).frame(height: 100)
                    .overlay(Image(systemName: "photo").foregroundColor(XTheme.text2))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

/// 战利品推文评论：X 用户评论，天体教金标博主可回复。
struct XSpoliaCommentsView: View {
    @StateObject private var x = XManager.shared
    let postID: String
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    private var tops: [XComment] { x.comments(for: postID).filter { $0.replyTo == nil } }

    var body: some View {
        NavigationStack {
            ZStack {
                XTheme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            if tops.isEmpty {
                                Text("还没有评论，来说点什么吧").foregroundColor(XTheme.text2).padding(30)
                            }
                            ForEach(tops) { c in XCommentRow(comment: c, setID: postID) }
                        }.padding(16)
                    }
                    HStack {
                        TextField("发表评论…", text: $text)
                            .textFieldStyle(.plain).foregroundColor(XTheme.text)
                            .padding(10).background(XTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                        Button("发送") {
                            let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !t.isEmpty else { return }
                            x.addComment(setID: postID, text: t)
                            text = ""
                        }.foregroundColor(XTheme.blue).disabled(text.isEmpty)
                    }.padding(12).background(XTheme.surface)
                }
            }
            .navigationTitle("评论")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }.foregroundColor(XTheme.blue)
                }
            }
        }
    }
}
