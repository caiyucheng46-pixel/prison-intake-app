import SwiftUI
import Photos

/// Celestial Church management: only documents and completed certificates.
/// No intermediate process records are kept — mirroring the exam app.
struct CultManagementView: View {
    let onExit: () -> Void
    @EnvironmentObject var albums: AlbumManager
    @EnvironmentObject var sync: NetworkSync
    @StateObject private var cult = CultManager.shared
    @StateObject private var spoliaMgr = CultSpoliaManager.shared

    @State private var showDocs = false
    @State private var selected: CultCertificate?
    @State private var selectedAlbum: ExamAlbum?
    @State private var showQRScanner = false
    @State private var status = ""

    private var cultAlbums: [ExamAlbum] {
        albums.albums.filter { $0.owner == .cult }.sorted { $0.startTime > $1.startTime }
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
                            Button { showQRScanner = true } label: {
                                Image(systemName: "qrcode.viewfinder").font(.title2).foregroundColor(Theme.accent)
                            }.accessibilityLabel("扫码")
                            Button { showDocs = true } label: {
                                Image(systemName: "doc.text.magnifyingglass").font(.title2).foregroundColor(Theme.accent)
                            }.accessibilityLabel("文档")
                        }
                    }.padding(.horizontal, 20).padding(.top, 12)

                    List {
                        Section("本轮相册（按参拜轮次）") {
                            ForEach(cultAlbums) { a in
                                Button { selectedAlbum = a } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "folder.fill").foregroundColor(Theme.accent)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(a.name).font(.subheadline.bold()).foregroundColor(Theme.text)
                                            Text("\(albums.assets(in: a.id).count) 个影像 · \(a.startTime.formatted())")
                                                .font(.caption).foregroundColor(Theme.text2)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right").foregroundColor(Theme.text2)
                                    }
                                }
                            }
                            .onDelete { idx in
                                let targets = idx.map { cultAlbums[$0] }
                                for a in targets { albums.deleteAlbum(id: a.id) }
                            }
                        }
                        Section("历史证书（仅完成的参拜）") {
                            ForEach(cult.certificates) { c in
                                Button { selected = c } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "seal.fill").foregroundColor(Theme.accent)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(c.info.fullName.isEmpty ? "未署名" : c.info.fullName)
                                                .font(.subheadline.bold()).foregroundColor(Theme.text)
                                            Text("完成于 \(c.completedAt.formatted())")
                                                .font(.caption).foregroundColor(Theme.text2)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right").foregroundColor(Theme.text2)
                                    }
                                }
                            }
                            .onDelete { idx in
                                for i in idx { cult.certificates.remove(at: i) }
                                try? StorageManager.shared.saveCodable(cult.certificates, as: "cult-certificates")
                            }
                        }
                    }.listStyle(.plain).scrollContentBackground(.hidden)

                    if !status.isEmpty { Text(status).font(.caption).foregroundColor(Theme.accent) }
                    Button { sync.syncQuietly() } label: {
                        Label(sync.isSyncing ? "同步中" : "备份到笔记本", systemImage: "icloud.and.arrow.up")
                            .font(.subheadline).foregroundColor(Theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Theme.surface2).clipShape(RoundedRectangle(cornerRadius: 12))
                    }.padding(.horizontal, 20).padding(.bottom, 8)
                }
            }
            .navigationTitle("天体教管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("完成") { onExit() } } }
            .fullScreenCover(isPresented: $showDocs) { CultDocumentsEditorView() }
            .sheet(item: $selected) { c in CultCertificateView(cert: c) }
            .sheet(item: $selectedAlbum) { a in CultAlbumDetailView(album: a) }
            .fullScreenCover(isPresented: $showQRScanner) { CultQRScanner() }
        }
    }
}

/// Album detail — same prison pattern: grouped thumbnails, tappable to view.
struct CultAlbumDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    @State private var preview: MediaAsset?
    private var assets: [MediaAsset] { albums.assets(in: album.id) }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(album.name).font(.title2.bold()).foregroundColor(Theme.text)
                        Text("共 \(assets.count) 项 · 开始 \(album.startTime.formatted())")
                            .font(.caption).foregroundColor(Theme.text2)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                            ForEach(assets) { a in
                                Button { preview = a } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        ZStack {
                                            if let img = thumb(a) {
                                                Image(uiImage: img).resizable().scaledToFill()
                                            } else {
                                                Rectangle().fill(Theme.surface2)
                                                Image(systemName: a.kind == .video ? "video" : "photo").foregroundColor(Theme.text2)
                                            }
                                        }
                                        .frame(maxWidth: .infinity)
                                        .aspectRatio(3/4, contentMode: .fill)
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                        Text(a.checkItemID ?? a.kind.rawValue).font(.caption2).foregroundColor(Theme.text2)
                                    }
                                }
                            }
                        }
                        if assets.isEmpty {
                            Text("本轮暂无影像，参拜中拍摄的照片会存于此处。")
                                .font(.caption).foregroundColor(Theme.text2).padding().cardBackground()
                        }
                    }.padding(20)
                }
            }
            .navigationTitle("相册")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { dismiss() } } }
            .fullScreenCover(item: $preview) { a in
                MediaFullscreenView(assets: assets, index: max(0, assets.firstIndex(where: { $0.id == a.id }) ?? 0))
            }
        }
    }

    private func thumb(_ a: MediaAsset) -> UIImage? {
        // 缩略图优先（视频是分块加密，不能用 open 解主密文）
        if let data = try? StorageManager.shared.temporaryPlainThumb(for: a),
           let img = UIImage(data: data) { return img }
        guard a.kind != .video,
              let key = try? CryptoManager.shared.albumKey(for: a.albumID, create: false),
              let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key) else { return nil }
        return UIImage(data: d)
    }
}

/// Certificate detail: personal info, face, nude-with-socks full-body, timestamp.
struct CultCertificateView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var cult = CultManager.shared
    @StateObject private var spoliaMgr = CultSpoliaManager.shared
    let cert: CultCertificate
    @State private var showExport = false
    @State private var showPicker = false
    @State private var showBribe = false
    @State private var bribeDone = false
    @State private var message = ""

    private var allCultAssets: [MediaAsset] {
        albums.assets(in: cert.albumID)
    }
    /// Mandatory two shots are always first and cannot be removed.
    private var mandatory: [String] { [cert.faceID, cert.nudeSocksID] }
    private var selected: [String] {
        var c = cert
        return mandatory + c.extraAssetIDs.filter { !mandatory.contains($0) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("参拜证书").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("完成时间：\(cert.completedAt.formatted())").font(.caption).foregroundColor(Theme.text2)
                        VStack(alignment: .leading, spacing: 6) {
                            CultInfoRow(k: "姓名", v: cert.info.fullName)
                            CultInfoRow(k: "性别", v: cert.info.gender)
                            CultInfoRow(k: "证件号码", v: cert.info.idNumber)
                            CultInfoRow(k: "联系电话", v: cert.info.phone)
                            CultInfoRow(k: "身高", v: cert.info.height + " cm")
                            CultInfoRow(k: "体重", v: cert.info.weight + " kg")
                        }.padding().cardBackground()

                        HStack {
                            Text("证书影像（\(selected.count) 张）").font(.headline).foregroundColor(Theme.text)
                            Spacer()
                            Button { showPicker = true } label: {
                                Label("添加图片", systemImage: "plus.circle.fill").foregroundColor(Theme.accent)
                            }
                        }
                        Text("正脸照与裸体穿袜全身照为必需，不可移除；其余可任意添加 n 张。")
                            .font(.caption).foregroundColor(Theme.text2)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                            ForEach(selected, id: \.self) { id in
                                ZStack(alignment: .topTrailing) {
                                    thumb(id).frame(height: 100).clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    if mandatory.contains(id) {
                                        Image(systemName: "lock.fill").font(.caption)
                                            .foregroundColor(.white).padding(4)
                                            .background(Color.black.opacity(0.5))
                                            .clipShape(Circle()).padding(4)
                                    } else {
                                        Button { remove(id) } label: {
                                            Image(systemName: "xmark.circle.fill").foregroundColor(.white)
                                        }.padding(4)
                                    }
                                }
                            }
                        }

                        Divider().background(Theme.surface2)
                        Text("斯波莉娅 · 上供与证书").font(.headline).foregroundColor(Theme.text)
                        Text("发证前须向斯波莉娅上供至少三张裸照。她嗜看信徒裸照，阅毕大悦，赐二维码与分级证书。凭二维码扫码可进入她的战利品相册。")
                            .font(.caption).foregroundColor(Theme.text2)
                        Button { showBribe = true } label: {
                            Label("上供裸照（至少 3 张）", systemImage: "gift.fill").foregroundColor(Theme.accent)
                        }
                        if let sp = spoliaMgr.spolia.first(where: { $0.albumID.hasPrefix("spolia-") && $0.tier != "" }) {
                            VStack(spacing: 8) {
                                Text("证书等级：\(sp.tier)").font(.subheadline.bold()).foregroundColor(Theme.success)
                                CultSpoliaQR(token: sp.id)
                            }.padding().cardBackground()
                        }
                        Button { showExport = true } label: {
                            Label("导出证书长图", systemImage: "square.and.arrow.up").foregroundColor(Theme.accent)
                        }
                        if !message.isEmpty { Text(message).font(.caption).foregroundColor(Theme.accent) }
                    }.padding(20)
                }
            }
            .navigationTitle("证书")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { dismiss() } } }
            .sheet(isPresented: $showPicker) {
                CultCertImagePicker(assets: allCultAssets.filter { !selected.contains($0.id) }) { id in add(id) }
            }
            .sheet(isPresented: $showBribe) {
                SpoliaBribeSheet(cert: cert, onDone: { ids in
                    spoliaMgr.create(forCertificate: cert.id, offerAssetIDs: ids, sourceAlbumID: cert.albumID)
                    bribeDone = true
                    message = "斯波莉娅大悦，已赐二维码"
                })
            }
            .sheet(isPresented: $showExport) {
                if let img = renderCertificate() { CultExportSheet(image: img) }
            }
        }
    }

    private func thumb(_ id: String) -> some View {
        Group {
            if let a = albums.asset(id: id, albumID: cert.albumID),
               let key = try? CryptoManager.shared.albumKey(for: cert.albumID),
               let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
               let img = UIImage(data: d) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                Rectangle().fill(Theme.surface2)
                Image(systemName: "photo").foregroundColor(Theme.text2)
            }
        }
    }

    private func add(_ id: String) {
        guard var c = cult.certificates.first(where: { $0.id == cert.id }) else { return }
        if !c.extraAssetIDs.contains(id) && !mandatory.contains(id) { c.extraAssetIDs.append(id) }
        cult.updateCertificate(c)
        message = "已添加（共 \(mandatory.count + c.extraAssetIDs.count) 张）"
    }

    private func remove(_ id: String) {
        guard var c = cult.certificates.first(where: { $0.id == cert.id }) else { return }
        c.extraAssetIDs.removeAll { $0 == id }
        cult.updateCertificate(c)
        message = "已移除"
    }

    /// 证书里嵌的影像：缩略图优先（视频分块加密，open 解不了主密文）。
    private func certificateThumb(_ a: MediaAsset) -> UIImage? {
        if let data = try? StorageManager.shared.temporaryPlainThumb(for: a),
           let img = UIImage(data: data) { return img }
        guard a.kind != .video,
              let key = try? CryptoManager.shared.albumKey(for: a.albumID, create: false),
              let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key) else { return nil }
        return UIImage(data: d)
    }

    /// Adaptive long image: header + info + all selected images laid out in
    /// a grid that never overlaps and keeps each image legible.
    private func renderCertificate() -> UIImage? {
        let w: CGFloat = 1242
        let pad: CGFloat = 60
        let cols = 2
        let gap: CGFloat = 24
        let cellW = (w - pad * 2 - gap * CGFloat(cols - 1)) / CGFloat(cols)
        let cellH: CGFloat = cellW * 1.25
        let ids = selected
        let rows = max(1, (ids.count + cols - 1) / cols)
        let headerH: CGFloat = 380
        let h = headerH + pad + CGFloat(rows) * (cellH + gap) + 80
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: fmt).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            UIColor(white: 0.1, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: w, height: 220))
            "天体教 · 参拜证书".draw(at: CGPoint(x: pad, y: 60), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 52), .foregroundColor: UIColor.white
            ])
            "完成时间：\(cert.completedAt.formatted())".draw(at: CGPoint(x: pad, y: 140), withAttributes: [
                .font: UIFont.systemFont(ofSize: 24), .foregroundColor: UIColor(white: 0.8, alpha: 1)
            ])
            let lines = ["姓名：\(cert.info.fullName)", "性别：\(cert.info.gender)",
                         "证件：\(cert.info.idNumber)", "电话：\(cert.info.phone)",
                         "身高：\(cert.info.height)cm  体重：\(cert.info.weight)kg",
                         "证书影像：\(ids.count) 张"]
            var y: CGFloat = 250
            for line in lines {
                line.draw(at: CGPoint(x: pad, y: y), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 26), .foregroundColor: UIColor.black
                ])
                y += 40
            }
            y = headerH + pad
            for (i, id) in ids.enumerated() {
                let col = i % cols
                let row = i / cols
                let rect = CGRect(x: pad + CGFloat(col) * (cellW + gap),
                                  y: y + CGFloat(row) * (cellH + gap),
                                  width: cellW, height: cellH)
                UIColor(white: 0.94, alpha: 1).setFill(); ctx.fill(rect)
                // 缩略图优先（视频是分块加密，open 解不了主密文）
                if let a = albums.asset(id: id, albumID: cert.albumID),
                   let img = certificateThumb(a) {
                    let scale = min(rect.width / img.size.width, rect.height / img.size.height)
                    let dw = img.size.width * scale, dh = img.size.height * scale
                    img.draw(in: CGRect(x: rect.midX - dw / 2, y: rect.midY - dh / 2, width: dw, height: dh))
                }
                let label = mandatory.contains(id) ? "必需 · \(id == cert.faceID ? "正脸" : "全裸全身")" : "自选影像"
                label.draw(at: CGPoint(x: rect.minX + 8, y: rect.maxY - 30), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 18), .foregroundColor: UIColor.darkGray
                ])
            }
        }
    }
}

struct CultCertImagePicker: View {
    @Environment(\.dismiss) private var dismiss
    let assets: [MediaAsset]
    let onPick: (String) -> Void
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    if assets.isEmpty {
                        Text("没有更多可添加的影像").foregroundColor(Theme.text2).padding()
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                        ForEach(assets) { a in
                            Button { onPick(a.id); dismiss() } label: {
                                if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                                   let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                                   let img = UIImage(data: d) {
                                    Image(uiImage: img).resizable().scaledToFill().frame(height: 100).clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                } else {
                                    Rectangle().fill(Theme.surface2).frame(height: 100)
                                }
                            }
                        }
                    }.padding()
                }
            }
            .navigationTitle("添加证书图片")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { dismiss() } } }
        }
    }
}

struct CultInfoRow: View {
    let k: String; let v: String
    var body: some View {
        HStack { Text(k).foregroundColor(Theme.text2); Spacer(); Text(v).foregroundColor(Theme.text) }
            .font(.subheadline)
    }
}

struct CultExportSheet: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss
    @State private var msg = ""
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView { Image(uiImage: image).resizable().scaledToFit() }
            }
            .navigationTitle("导出证书")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存到相册") {
                        PHPhotoLibrary.requestAuthorization { st in
                            DispatchQueue.main.async {
                                if st == .authorized || st == .limited {
                                    UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil); msg = "已保存"
                                } else { msg = "无相册权限" }
                            }
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) { Button("关闭") { dismiss() } }
            }
            .overlay(VStack { Spacer(); Text(msg).font(.caption).foregroundColor(Theme.accent).padding() })
        }
    }
}
