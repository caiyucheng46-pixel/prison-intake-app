import SwiftUI

struct ReportDetailView: View {
    @EnvironmentObject var albums: AlbumManager
    let report: ExamReport
    @State private var showLong = false
    @State private var longImage: UIImage?
    @State private var shortImages: [(id: String, image: UIImage)] = []
    @State private var exportItems: [UIImage]?
    @State private var sendURL: URL?
    @State private var sendMessage = ""
    @State private var showSendMessage = false

    private func loadImage(_ assetID: String) -> UIImage? {
        guard let key = try? CryptoManager.shared.albumKey(for: report.albumID, create: false),
              let a = albums.asset(id: assetID, albumID: report.albumID),
              let data = try? CryptoManager.shared.open(
                Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key
              ) else { return nil }
        return UIImage(data: data)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("体检报告").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("生成时间：\(report.createdAt.formatted()) · 医师：\(report.author)")
                        .font(.caption).foregroundColor(Theme.text2)

                    if !report.summary.isEmpty {
                        Text(report.summary).font(.subheadline).foregroundColor(Theme.text2)
                            .padding(14).cardBackground()
                    }

                    ForEach(report.entries) { entry in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(entry.itemName).font(.headline).foregroundColor(Theme.accent)
                            Text("检查情况：\(entry.findings)").font(.footnote).foregroundColor(Theme.text2)
                            Text("处理建议：\(entry.recommendation)").font(.footnote).foregroundColor(Theme.text2)
                        }
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading).cardBackground()
                    }

                    if !shortImages.isEmpty {
                        HStack {
                            Text("报告短图").font(.headline).foregroundColor(Theme.text)
                            Spacer()
                            Button("导出全部短图") { exportItems = shortImages.map { $0.image } }
                                .font(.caption).foregroundColor(Theme.accent)
                        }
                        ForEach(shortImages, id: \.id) { pair in
                            VStack(alignment: .leading, spacing: 6) {
                                Image(uiImage: pair.image).resizable().scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                HStack {
                                    Text(pair.id).font(.caption2).foregroundColor(Theme.text2)
                                    Spacer()
                                    Button { exportItems = [pair.image] } label: {
                                        Label("导出此图", systemImage: "square.and.arrow.up")
                                            .font(.caption).foregroundColor(Theme.accent)
                                    }
                                }
                            }
                        }
                    }

                    Button {
                        sendToVidland()
                    } label: {
                        Label("送到维兰德（加密交接）", systemImage: "arrow.triangle.2.circlepath.circle.fill")
                            .font(.subheadline).foregroundColor(Theme.accent2)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    if let longID = report.longImageID {
                        Button {
                            if longImage == nil { longImage = loadImage(longID) }
                            showLong = true
                        } label: { Label("预览报告长图", systemImage: "photo").primaryButton() }
                        Button { if longImage == nil { longImage = loadImage(longID) }; if let i = longImage { exportItems = [i] } } label: {
                            Label("直接导出报告长图", systemImage: "square.and.arrow.up")
                                .font(.subheadline).foregroundColor(Theme.accent)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("报告详情")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showLong) {
            if let longImage {
                NavigationStack {
                    ZoomableImageView(image: longImage).ignoresSafeArea()
                        .toolbar {
                            ToolbarItem(placement: .navigationBarTrailing) {
                                Button("导出") { exportItems = [longImage] }
                            }
                        }
                }
            }
        }
        .sheet(isPresented: Binding(
            get: { exportItems != nil },
            set: { if !$0 { exportItems = nil } }
        )) {
            if let items = exportItems {
                ExportSheet(images: items) { exportItems = nil }
            }
        }
        .sheet(isPresented: Binding(
            get: { sendURL != nil },
            set: { if !$0 { if let u = sendURL { HealthPacketBuilder.shared.cleanup(u) }; sendURL = nil } }
        )) {
            if let u = sendURL {
                PacketShareSheet(url: u) { if let x = sendURL { HealthPacketBuilder.shared.cleanup(x) }; sendURL = nil }
            }
        }
        .alert("体检单交接", isPresented: $showSendMessage) {
            Button("知道了", role: .cancel) {}
        } message: { Text(sendMessage) }
        .onAppear {
            if shortImages.isEmpty {
                for id in report.shortImageIDs {
                    if let img = loadImage(id) { shortImages.append((id, img)) }
                }
            }
        }
    }
}

/// User-triggered export only. Nothing is ever uploaded automatically.
struct ExportSheet: View {
    let images: [UIImage]
    let done: () -> Void
    @State private var showShare = false
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        Text("导出 \(images.count) 张报告图片").font(.headline).foregroundColor(Theme.text)
                        ForEach(images.indices, id: \.self) { i in
                            Image(uiImage: images[i]).resizable().scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }.padding(20)
                }
            }
            .navigationTitle("导出报告")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { done() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button { share(images) } label: {
                    Label("分享 / 保存到相册", systemImage: "square.and.arrow.up").primaryButton()
                }.padding(20)
            }
            .fullScreenCover(isPresented: $showShare) {
                ShareSheetBridge(items: images) { showShare = false }
                    .background(Theme.bg.ignoresSafeArea())
            }
        }
    }

    private func share(_ images: [UIImage]) { showShare = true }
}


extension ReportDetailView {
    private func sendToVidland() {
        var imgs: [UIImage] = shortImages.map { $0.image }
        if let longID = report.longImageID, let img = loadImage(longID) { imgs.insert(img, at: 0) }
        do {
            let url = try HealthPacketBuilder.shared.build(
                images: imgs, subjectRef: report.sessionID,
                note: "报告 \(report.id)")
            sendURL = url
        } catch {
            sendMessage = error.localizedDescription
            showSendMessage = true
        }
    }
}

/// 用系统「打开方式」把 .vdlhealth 交给维兰德。
struct PacketShareSheet: View {
    let url: URL
    let done: () -> Void
    var body: some View {
        ShareSheetBridge(items: [url], onFinish: done)
            .background(Theme.bg.ignoresSafeArea())
    }
}
