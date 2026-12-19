import SwiftUI

/// 创作区：接单后进入，不可直接退出（只能交付或放弃扣违约金）。
/// 两个入口：相机（拍照/视频，自定义准备时间、张数、间隔）/ 相册（本单相册，可编辑）。
struct AgencyOrderSubmitView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var ag = AgencyManager.shared
    let order: AgencyOrder
    let onClose: () -> Void

    @State private var tab = 0
    @State private var showAbortConfirm = false
    @State private var note = ""
    @State private var delivered = false
    @State private var oweDebt = false

    private var albumID: String { order.albumID ?? "agency-\(order.id)" }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if oweDebt {
                    DebtObligationView(note: note, onDone: onClose)
                } else if delivered {
                    VStack(spacing: 18) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 60)).foregroundColor(Theme.success)
                        Text("创作完成").font(.title2.bold()).foregroundColor(Theme.text)
                        if !note.isEmpty { Text(note).font(.subheadline).foregroundColor(Theme.accent) }
                        Button("返回") { onClose() }.primaryButton()
                    }.padding()
                } else {
                    VStack(spacing: 0) {
                        Picker("入口", selection: $tab) {
                            Text("相机").tag(0)
                            Text("相册").tag(1)
                        }.pickerStyle(.segmented).padding()

                        if tab == 0 {
                            AgencyCreateCameraView(albumID: albumID, order: order)
                        } else {
                            AgencyCreateAlbumView(albumID: albumID)
                        }

                        // 本单信息 + 交付/放弃，常驻底部
                        VStack(spacing: 8) {
                            Text("\(order.id) · \(order.specSummary)").font(.caption2).foregroundColor(Theme.text2)
                            HStack(spacing: 12) {
                                Button {
                                    if let result = ag.complete(orderID: order.id) {
                                        note = result.message
                                    }
                                    delivered = true
                                } label: { Text("交付此单").primaryButton() }
                                Button(role: .destructive) { showAbortConfirm = true } label: {
                                    Text("放弃").foregroundColor(Theme.danger)
                                }
                            }
                        }.padding(12)
                    }
                }
            }
            .navigationTitle("创作区")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Text("不可退出").font(.caption).foregroundColor(Theme.danger)
                }
            }
            .alert("放弃此单", isPresented: $showAbortConfirm) {
                Button("继续创作", role: .cancel) {}
                Button("确认放弃", role: .destructive) {
                    let penalty = ag.abandon(orderID: order.id)
                    note = "已放弃，扣违约金 \(String(format: "%.0f", penalty)) USDT"
                    if ag.debtOwed { oweDebt = true } else { delivered = true }
                }
            } message: {
                Text("中途退出视为放弃，扣订单价 20% 违约金；扣成负数须提交至少 20 张裸照与 5 分钟视频。")
            }
        }
    }
}

/// 相机入口：拍照（自定义准备时间/张数/间隔）或视频。
struct AgencyCreateCameraView: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    var order: AgencyOrder? = nil

    @StateObject private var capture = VideoCaptureSession()
    @State private var mode = 0                 // 0 拍照, 1 视频
    @State private var prepSeconds = 20
    @State private var photoCount = 5
    @State private var interval = 5
    @State private var phase = 0                // 0 设置, 1 预览, 2 倒计时/拍摄, 3 完成
    @State private var prep = 0
    @State private var taken = 0
    @State private var shooting = false
    @State private var nextShotIn = 0
    @State private var timer: Timer?

    var body: some View {
        ZStack {
            if phase == 0 {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("拍摄类型", selection: $mode) {
                            Text("拍照").tag(0)
                            Text("视频").tag(1)
                        }.pickerStyle(.segmented)
                        if mode == 0 {
                            Stepper("准备时间：\(prepSeconds) 秒", value: $prepSeconds, in: 0...120)
                            Stepper("拍摄张数：\(photoCount) 张", value: $photoCount, in: 1...60)
                            Stepper("间隔：\(interval) 秒", value: $interval, in: 1...60)
                        } else {
                            Stepper("准备时间：\(prepSeconds) 秒", value: $prepSeconds, in: 0...120)
                        }
                        Text(order?.talentSummary ?? "自由创作 · 数量不限").font(.caption).foregroundColor(Theme.text2)
                        Button { phase = 1 } label: { Text("进入相机").primaryButton() }
                    }.padding(20)
                }
            } else if phase == 1 {
                CameraLayer(session: capture).ignoresSafeArea()
                VStack {
                    Spacer()
                    Button { mode == 0 ? beginPhotos() : recordVideo() } label: {
                        Text(mode == 0 ? "开始拍摄 \(photoCount) 张" : "开始录像")
                            .font(.subheadline.bold()).foregroundColor(.white)
                            .padding().background(Theme.danger.opacity(0.8))
                            .clipShape(Capsule())
                    }
                    .padding(.bottom, 20)
                }
                .onAppear { capture.configure(); capture.startPreview() }
            } else if phase == 2 {
                CameraLayer(session: capture).ignoresSafeArea()
                VStack {
                    Spacer()
                    if prep > 0 { Text("准备 \(prep)s").font(.title2.bold()).foregroundColor(.white) }
                    else if mode == 1 {
                        // 视频模式：显示录制状态，绝不能显示拍照计数的 0/5。
                        VStack {
                            Text("录像中…").font(.title2.bold()).foregroundColor(.red)
                            Text("录完点下方“结束并保存”").font(.caption).foregroundColor(.white.opacity(0.8))
                        }
                    } else {
                        VStack {
                            Text("已拍 \(taken)/\(photoCount)").font(.title2.bold()).foregroundColor(.white)
                            if nextShotIn > 0 { Text("下一张 \(nextShotIn)s").font(.caption).foregroundColor(.white.opacity(0.8)) }
                        }
                    }
                    Spacer()
                    if mode == 1 && prep <= 0 {
                        Button { capture.stopRecording() } label: {
                            Text("结束并保存").font(.subheadline.bold()).foregroundColor(.white)
                                .padding().background(Color.red.opacity(0.85)).clipShape(Capsule())
                        }
                        .padding(.bottom, 20)
                    }
                }
            } else {
                VStack(spacing: 14) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 50)).foregroundColor(Theme.success)
                    Text("已存入本单相册 \(taken) 项").foregroundColor(Theme.text)
                    Button { phase = 0; taken = 0 } label: { Text("继续创作").foregroundColor(Theme.accent) }
                }
            }
        }
        .onDisappear { capture.stopPreview(); timer?.invalidate() }
    }

    private func beginPhotos() {
        phase = 2
        prep = prepSeconds
        taken = 0
        nextShotIn = 0
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if prep > 0 { prep -= 1; return }
            if taken >= photoCount { t.invalidate(); phase = 3; return }
            if nextShotIn > 0 { nextShotIn -= 1; return }
            if !shooting {
                shooting = true
                nextShotIn = interval
                takePhoto()
            }
        }
    }

    private func takePhoto() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: albumID, checkItemID: "agency-create"
                  ) else { shooting = false; return }
            albums.commitAsset(asset)
            DispatchQueue.main.async {
                taken += 1
                shooting = false
                // 下一次拍摄在 interval 秒后由计时器驱动（此处提前设置间隔）
            }
        }
    }

    private func recordVideo() {
        phase = 2
        prep = prepSeconds
        taken = 0
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if prep > 0 { prep -= 1; return }
            t.invalidate()
            let raw = StorageManager.shared.tempURL(for: "agency-\(UUID().uuidString).mov")
            capture.startRecording(to: raw) { result in
                guard result != nil else {
                    DispatchQueue.main.async { phase = 1; taken = 0 }
                    return
                }
                Task {
                    if let asset = try? await VideoPipeline.shared.finalize(
                        rawURLs: [raw], albumID: albumID, checkItemID: "agency-create-video",
                        captions: ["创作"], audioURL: nil, duration: 60
                    ) {
                        await MainActor.run {
                            albums.commitAsset(asset)
                            taken = 1
                            phase = 3
                        }
                    }
                }
            }
        }
    }
}

/// 相册入口：直接调取本单相册，可编辑（删除单张）。
struct AgencyCreateAlbumView: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    @State private var preview: MediaAsset?
    @State private var confirmDelete: MediaAsset?

    private var items: [MediaAsset] { albums.assets(in: albumID) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("本单相册（可编辑）").font(.headline).foregroundColor(Theme.text)
                Text("共 \(items.count) 项影像，长按可删除。")
                    .font(.caption).foregroundColor(Theme.text2)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                    ForEach(items) { a in
                        ZStack(alignment: .topTrailing) {
                            Button { preview = a } label: {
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
                            Button { confirmDelete = a } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(Theme.danger).padding(4)
                            }
                        }
                    }
                }
                if items.isEmpty { Text("本单暂无影像，去相机拍摄。").font(.caption).foregroundColor(Theme.text2) }
            }.padding(20)
        }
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
        .alert("删除该影像", isPresented: Binding(
            get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }
        )) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                if let a = confirmDelete {
                    CryptoManager.shared.secureWipe(StorageManager.shared.mediaURL(for: a.encryptedFileName))
                    StorageManager.shared.deleteIndex("asset.\(a.id)")
                    StorageManager.shared.purgeTempDirectory()
                    var all = albums.albums
                    if let i = all.firstIndex(where: { $0.id == albumID }) {
                        all[i].assetIDs.removeAll { $0 == a.id }
                        albums.albums = all
                    }
                }
            }
        }
    }
}

/// 余额为负时的强制素材义务：至少 20 张裸照 + 5 分钟视频，
/// 全部加密存入系统义务相册后才算清偿。
struct DebtObligationView: View {
    @EnvironmentObject var albums: AlbumManager
    let note: String
    let onDone: () -> Void
    @StateObject private var capture = VideoCaptureSession()
    @State private var phase = 0
    @State private var prep = 0
    @State private var photos = 0
    @State private var videoSecs = 0
    @State private var mode = 0
    @State private var timer: Timer?
    private let albumID = "agency-debt-obligation"

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if phase == 0 {
                    VStack(spacing: 18) {
                        Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 56)).foregroundColor(Theme.danger)
                        Text("强制素材义务").font(.title2.bold()).foregroundColor(Theme.text)
                        Text(note).font(.caption).foregroundColor(Theme.danger)
                        Text("余额为负。须提交至少 20 张裸照与 5 分钟视频用于系统存档，方可解除义务。")
                            .font(.subheadline).foregroundColor(Theme.text2)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        HStack {
                            VStack { Text("\(photos)/20").font(.title3.bold()).foregroundColor(Theme.accent); Text("裸照").font(.caption).foregroundColor(Theme.text2) }
                            VStack { Text("\(videoSecs)/300").font(.title3.bold()).foregroundColor(Theme.accent); Text("视频秒").font(.caption).foregroundColor(Theme.text2) }
                        }
                        Button { start() } label: { Text(fulfilled ? "义务完成，退出" : "开始拍摄（20 秒准备）").primaryButton() }
                        if !fulfilled && photos + videoSecs > 0 {
                            Button("继续拍摄") { start() }.foregroundColor(Theme.accent)
                        }
                    }.padding()
                } else {
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        if phase == 1 { Text("准备 \(prep)s").font(.title2.bold()).foregroundColor(.white) }
                        else { Text(mode == 0 ? "拍裸照 \(photos)/20" : "录视频 \(videoSecs)/300s").font(.title3.bold()).foregroundColor(.white) }
                        Spacer()
                    }
                }
            }
            .onAppear { capture.configure(); capture.startPreview() }
            .onDisappear { capture.stopPreview(); timer?.invalidate() }
        }
    }

    private var fulfilled: Bool { photos >= 20 && videoSecs >= 300 }

    private func start() {
        guard !fulfilled else { onDone(); return }
        mode = photos < 20 ? 0 : 1
        phase = 1; prep = 20
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if prep > 0 { prep -= 1 } else { t.invalidate(); take() }
        }
    }

    private func take() {
        if mode == 0 {
            capture.captureStill { data in
                guard let data,
                      let asset = try? VideoPipeline.shared.savePhoto(
                          data: data, albumID: albumID, checkItemID: "debt-nude"
                      ) else { return }
                albums.commitAsset(asset)
                DispatchQueue.main.async { photos += 1; phase = 0 }
            }
        } else {
            let raw = StorageManager.shared.tempURL(for: "debt-\(UUID().uuidString).mov")
            capture.startRecording(to: raw) { result in
                guard result != nil else {
                    DispatchQueue.main.async { phase = 0 }
                    return
                }
                Task {
                    if let asset = try? await VideoPipeline.shared.finalize(
                        rawURLs: [raw], albumID: albumID, checkItemID: "debt-video",
                        captions: ["强制素材"], audioURL: nil, duration: 60
                    ) {
                        await MainActor.run { albums.commitAsset(asset); videoSecs += 60; phase = 0 }
                    }
                }
            }
        }
    }
}
