import SwiftUI

/// The QR-linked independent trophy album. Photos here are hidden from the
/// normal management album list; only here can they be edited / cleared, and
/// deleting the album invalidates the QR.
struct CultSpoliaAlbumView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var spoliaMgr = CultSpoliaManager.shared
    @State var spolia: CultSpolia
    @State private var needCapture = false
    @State private var preview: MediaAsset?
    @State private var showDeleteConfirm = false
    @State private var showClearConfirm = false
    @State private var message = ""

    private var items: [MediaAsset] { spoliaMgr.assets(for: spolia) }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("斯波莉娅 · 战利品相册").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("等级：\(spolia.tier) · 上供 \(items.count) 张 · 二维码 \(spolia.id)")
                        .font(.caption).foregroundColor(Theme.text2)
                        .textSelection(.enabled)

                    if spoliaMgr.needLivePhotoToday(spolia) {
                        VStack(spacing: 10) {
                            Text("今日尚未向斯波莉娅现场上供。请拍一张全裸照片：确认后二十秒准备，自动拍摄。上供后当日十二点前再入此相册无需重拍。")
                                .font(.subheadline).foregroundColor(Theme.text2)
                            Button { needCapture = true } label: {
                                Label("现场上供（20 秒准备自动拍）", systemImage: "camera.fill").primaryButton()
                            }
                        }.padding().cardBackground()
                    } else {
                        Text("今日已上供，无需重拍。").font(.caption).foregroundColor(Theme.success)
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                        ForEach(items) { a in
                            Button { preview = a } label: {
                                if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                                   let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                                   let img = UIImage(data: d) {
                                    Image(uiImage: img).resizable().scaledToFill()
                                        .frame(height: 100).clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                } else {
                                    Rectangle().fill(Theme.surface2).frame(height: 100)
                                }
                            }
                        }
                    }

                    HStack(spacing: 14) {
                        Button("清空照片") { showClearConfirm = true }
                            .foregroundColor(Theme.danger)
                        Button("删除相册（二维码失效）") { showDeleteConfirm = true }
                            .foregroundColor(Theme.danger)
                    }
                    if !message.isEmpty { Text(message).font(.caption).foregroundColor(Theme.accent) }
                }.padding(20)
            }
        }
        .sheet(isPresented: $needCapture) {
            SpoliaLiveCapture(albumID: spolia.albumID) { asset in
                spoliaMgr.addLivePhoto(asset, to: spolia)
                if let updated = spoliaMgr.find(token: spolia.id) { spolia = updated }
                message = "上供已录，等级 \(spolia.tier)"
            }
        }
        .sheet(item: $preview) { a in
            NavigationStack {
                if let key = try? CryptoManager.shared.albumKey(for: a.albumID),
                   let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
                   let img = UIImage(data: d) {
                    Image(uiImage: img).resizable().scaledToFit()
                        .navigationTitle("战利品").navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .navigationBarTrailing) {
                                Button(role: .destructive) {
                                    deletePhoto(a)
                                } label: { Image(systemName: "trash") }
                            }
                        }
                }
            }
        }
        .alert("清空相册", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) { spoliaMgr.clearPhotos(spolia); message = "已清空" }
        }
        .alert("删除相册", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                spoliaMgr.delete(spolia)
                message = "相册与二维码已删除"
            }
        } message: {
            Text("将连带删除所有战利品照片，二维码立即失效。")
        }
    }

    private func deletePhoto(_ a: MediaAsset) {
        try? FileManager.default.removeItem(
            at: StorageManager.shared.mediaURL(for: a.encryptedFileName)
        )
        try? FileManager.default.removeItem(
            at: StorageManager.shared.indexURLForDelete("asset.\(a.id)")
        )
        var all = albums.albums
        if let i = all.firstIndex(where: { $0.id == spolia.albumID }) {
            all[i].assetIDs.removeAll { $0 == a.id }
            albums.albums = all
        }
        preview = nil
        message = "已删除该照片"
    }
}

/// Live offering capture: confirm -> 20s prep -> auto shot, stored in spolia album.
struct SpoliaLiveCapture: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let onDone: (MediaAsset) -> Void
    @StateObject private var capture = VideoCaptureSession()
    @State private var phase = 0
    @State private var prep = 20

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if phase == 0 {
                    VStack(spacing: 18) {
                        Image(systemName: "camera.circle.fill").font(.system(size: 56)).foregroundColor(Theme.accent)
                        Text("现场上供").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("全身赤裸面对镜头。确认后二十秒准备，到点自动拍摄一张。")
                            .font(.subheadline).foregroundColor(Theme.text2)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        Button { start() } label: { Text("确认，开始准备").primaryButton() }
                    }.padding()
                } else {
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        if phase == 1 { Text("准备 \(prep)s").font(.title2.bold()).foregroundColor(.white) }
                        else { Text("上供已毕").font(.title2.bold()).foregroundColor(.white) }
                        Spacer()
                    }
                }
            }
            .navigationTitle("现场上供")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { dismiss() } } }
            .onAppear { capture.configure(); capture.startPreview() }
            .onDisappear { capture.stopPreview() }
        }
    }

    private func start() {
        phase = 1; prep = 20
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if prep > 0 { prep -= 1 } else { t.invalidate(); shoot() }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let key = try? CryptoManager.shared.albumKey(for: albumID) else { return }
            let id = "spolia-live-\(UUID().uuidString)"
            let name = "\(id).enc"
            guard let enc = try? CryptoManager.shared.seal(data, using: key) else { return }
            try? enc.write(to: StorageManager.shared.mediaURL(for: name), options: .atomic)
            let asset = MediaAsset(
                id: id, albumID: albumID, kind: .photo,
                encryptedFileName: name, thumbFileName: nil, duration: nil,
                createdAt: Date(), checkItemID: "spolia-live", stepIndex: 0, segmentIndex: 0,
                caption: "现场上供"
            )
            DispatchQueue.main.async {
                albums.commitAsset(asset)
                phase = 2
                onDone(asset)
            }
        }
    }
}
