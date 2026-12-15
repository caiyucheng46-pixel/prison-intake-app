import SwiftUI
import Photos

/// Celestial Church management: only documents and completed certificates.
/// No intermediate process records are kept — mirroring the exam app.
struct CultManagementView: View {
    let onExit: () -> Void
    @EnvironmentObject var albums: AlbumManager
    @EnvironmentObject var sync: NetworkSync
    @StateObject private var cult = CultManager.shared

    @State private var showDocs = false
    @State private var selected: CultCertificate?
    @State private var selectedAlbum: ExamAlbum?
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
                        Button { showDocs = true } label: {
                            Image(systemName: "doc.text.magnifyingglass").font(.title2).foregroundColor(Theme.accent)
                        }.accessibilityLabel("文档")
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
            .onAppear { _ = cult.ensureRound() }
        }
    }
}

/// Album detail — same prison pattern: grouped thumbnails, tappable to view.
struct CultAlbumDetailView: View {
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
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                            ForEach(assets) { a in
                                Button { preview = a } label: {
                                    VStack {
                                        ZStack {
                                            if let img = thumb(a) {
                                                Image(uiImage: img).resizable().scaledToFill()
                                            } else {
                                                Rectangle().fill(Theme.surface2)
                                                Image(systemName: a.kind == .video ? "video" : "photo").foregroundColor(Theme.text2)
                                            }
                                        }
                                        .frame(height: 110).clipped()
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
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { } } }
            .sheet(item: $preview) { a in
                if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                   let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                   let img = UIImage(data: d) {
                    NavigationStack {
                        Image(uiImage: img).resizable().scaledToFit()
                            .navigationTitle("影像").navigationBarTitleDisplayMode(.inline)
                            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { preview = nil } } }
                    }
                }
            }
        }
    }

    private func thumb(_ a: MediaAsset) -> UIImage? {
        guard let key = try? CryptoManager.shared.albumKey(for: a.albumID),
              let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key) else { return nil }
        return UIImage(data: d)
    }
}

/// Certificate detail: personal info, face, nude-with-socks full-body, timestamp.
struct CultCertificateView: View {
    @EnvironmentObject var albums: AlbumManager
    let cert: CultCertificate
    @State private var showExport = false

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

                        Text("正脸照").font(.headline).foregroundColor(Theme.text)
                        photo(cert.faceID)
                        Text("裸体穿袜全身照").font(.headline).foregroundColor(Theme.text)
                        photo(cert.nudeSocksID)

                        Button { showExport = true } label: {
                            Label("导出证书长图", systemImage: "square.and.arrow.up").foregroundColor(Theme.accent)
                        }
                    }.padding(20)
                }
            }
            .navigationTitle("证书")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { } } }
            .sheet(isPresented: $showExport) {
                if let img = renderCertificate() {
                    CultExportSheet(image: img)
                }
            }
        }
    }

    private func photo(_ id: String) -> some View {
        Group {
            if let a = albums.asset(id: id, albumID: cert.albumID),
               let key = try? CryptoManager.shared.albumKey(for: cert.albumID),
               let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
               let img = UIImage(data: d) {
                Image(uiImage: img).resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                Rectangle().fill(Theme.surface2).frame(height: 160)
            }
        }
    }

    private func renderCertificate() -> UIImage? {
        let w: CGFloat = 1242
        let h: CGFloat = 2200
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: fmt).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            UIColor(white: 0.1, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: w, height: 220))
            "天体教 · 参拜证书".draw(at: CGPoint(x: 72, y: 70), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 52), .foregroundColor: UIColor.white
            ])
            "完成时间：\(cert.completedAt.formatted())".draw(at: CGPoint(x: 72, y: 150), withAttributes: [
                .font: UIFont.systemFont(ofSize: 24), .foregroundColor: UIColor(white: 0.8, alpha: 1)
            ])
            var y: CGFloat = 260
            let lines = ["姓名：\(cert.info.fullName)", "性别：\(cert.info.gender)", "证件：\(cert.info.idNumber)",
                         "电话：\(cert.info.phone)", "身高：\(cert.info.height)cm  体重：\(cert.info.weight)kg"]
            for line in lines {
                line.draw(at: CGPoint(x: 72, y: y), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 28), .foregroundColor: UIColor.black
                ])
                y += 50
            }
            y += 30
            for id in [cert.faceID, cert.nudeSocksID] {
                if let a = albums.asset(id: id, albumID: cert.albumID),
                   let key = try? CryptoManager.shared.albumKey(for: cert.albumID),
                   let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                   let img = UIImage(data: d) {
                    let ih: CGFloat = 700
                    let iw = ih * img.size.width / max(1, img.size.height)
                    img.draw(in: CGRect(x: 72, y: y, width: min(iw, 1098), height: ih))
                    y += ih + 40
                }
            }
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
