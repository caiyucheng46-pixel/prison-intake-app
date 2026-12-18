import SwiftUI

/// 个人中心（推特式主页）：艺名、认证标识、正脸/裸照展示、收入统计。
struct AgencyProfileView: View {
    @StateObject private var ag = AgencyManager.shared
    @State private var showVerify = false
    @State private var showGalleryEdit = false

    private var profileAvatarImage: UIImage? {
        if let id = ag.profile.avatarID, let img = ag.imageForAsset(id) { return img }
        return ag.profileFaceImage
    }
    private var profileBannerImage: UIImage? {
        if let id = ag.profile.bannerID, let img = ag.imageForAsset(id) { return img }
        return ag.profileNudeImage
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Banner — nude photo, Twitter-like cover
                ZStack(alignment: .bottomLeading) {
                    if let img = profileBannerImage {
                        Image(uiImage: img).resizable().scaledToFill()
                            .frame(height: 190).clipped()
                    } else {
                        Rectangle().fill(Theme.surface2).frame(height: 190)
                        Image(systemName: "photo").foregroundColor(Theme.text2)
                    }
                    LinearGradient(colors: [.clear, Theme.bg.opacity(0.8)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 190)
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        // Avatar — face photo
                        if let img = profileAvatarImage {
                            Image(uiImage: img).resizable().scaledToFill()
                                .frame(width: 84, height: 84).clipped()
                                .clipShape(Circle())
                                .overlay(Circle().stroke(Theme.bg, lineWidth: 3))
                        } else {
                            Circle().fill(Theme.surface2).frame(width: 84, height: 84)
                            Image(systemName: "person.fill").foregroundColor(Theme.text2)
                        }
                        Spacer()
                        Button { showVerify = true } label: {
                            Image(systemName: ag.verified ? "checkmark.seal.fill" : "person.crop.circle.badge.questionmark")
                                .foregroundColor(ag.verified ? Theme.success : Theme.accent)
                        }
                    }
                    HStack(spacing: 6) {
                        Text(ag.displayName).font(.title2.bold()).foregroundColor(Theme.text)
                        if ag.verified {
                            Image(systemName: "checkmark.seal.fill").foregroundColor(Theme.success)
                        }
                    }
                    Text("@\(ag.profile.idNumber.isEmpty ? "unverified" : String(ag.profile.idNumber.prefix(6)))")
                        .font(.caption).foregroundColor(Theme.text2)
                    if !ag.profile.tagline.isEmpty {
                        Text(ag.profile.tagline).font(.subheadline).foregroundColor(Theme.text)
                    }
                    HStack(spacing: 16) {
                        Text("收入 \(String(format: "%.0f", ag.balance)) USDT")
                        Text("订单 \(ag.orders.filter { $0.state == .completed }.count)")
                        Text(ag.profile.city.isEmpty ? "城市未填" : ag.profile.city)
                    }.font(.caption).foregroundColor(Theme.text2)

                    if !ag.verified {
                        Button { showVerify = true } label: {
                            Label("实名认证（接私密单前必须）", systemImage: "exclamationmark.triangle.fill").primaryButton()
                        }
                    }

                    Divider().background(Theme.surface2)
                    Text("展示影像").font(.headline).foregroundColor(Theme.text)
                    HStack(alignment: .top, spacing: 12) {
                        ProfilePhotoTile(title: "正脸照", image: ag.profileFaceImage)
                        ProfilePhotoTile(title: "裸照", image: ag.profileNudeImage)
                    }
                    if !ag.verified {
                        Text("完成实名认证后展示正脸照与裸照。")
                            .font(.caption).foregroundColor(Theme.text2)
                    }

                    Button { showGalleryEdit = true } label: {
                        Label("编辑主页图片（头像/页顶/额外图库）", systemImage: "photo.stack")
                            .foregroundColor(Theme.accent)
                    }
                    Text("实名认证的正脸照与裸照已锁定，不可编辑。")
                        .font(.caption2).foregroundColor(Theme.text2)
                }.padding(20)
            }
        }
        .sheet(isPresented: $showVerify) { AgencyVerificationView() }
        .sheet(isPresented: $showGalleryEdit) { AgencyGalleryEditView() }
    }
}

struct ProfilePhotoTile: View {
    let title: String
    let image: UIImage?
    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                if let img = image {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: 140, height: 186).clipped()
                } else {
                    Rectangle().fill(Theme.surface2).frame(width: 140, height: 186)
                    Image(systemName: "photo").foregroundColor(Theme.text2)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
            Text(title).font(.caption).foregroundColor(Theme.text2)
        }
    }
}

/// 实名认证：个人信息 + 正脸照 + 裸照，两张照加密存本机个人档案相册。
struct AgencyVerificationView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var ag = AgencyManager.shared

    @State private var name = ""
    @State private var idNumber = ""
    @State private var phone = ""
    @State private var city = ""
    @State private var birthday = ""
    @State private var faceID: String?
    @State private var nudeID: String?
    @State private var shooting: ShootTarget? = nil
    @State private var note = ""

    private var canSubmit: Bool {
        !name.isEmpty && !idNumber.isEmpty && faceID != nil && nudeID != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("实名认证").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("接私密单前须实名。个人信息与两张照片仅存本机，用于个人中心展示。")
                        .font(.caption).foregroundColor(Theme.text2)
                    Field(title: "真实姓名", text: $name)
                    Field(title: "证件号码", text: $idNumber)
                    Field(title: "联系电话", text: $phone, keyboard: .numberPad)
                    Field(title: "城市", text: $city)
                    Field(title: "生日", text: $birthday)

                    Button {
                        shooting = ShootTarget(kind: 0)
                    } label: {
                        HStack {
                            Image(systemName: faceID == nil ? "camera.circle.fill" : "checkmark.circle.fill")
                            Text(faceID == nil ? "拍摄正脸照" : "正脸照已拍（点击重拍）")
                        }.foregroundColor(faceID == nil ? Theme.accent : Theme.success)
                    }
                    Button {
                        shooting = ShootTarget(kind: 1)
                    } label: {
                        HStack {
                            Image(systemName: nudeID == nil ? "camera.circle.fill" : "checkmark.circle.fill")
                            Text(nudeID == nil ? "拍摄裸照" : "裸照已拍（点击重拍）")
                        }.foregroundColor(nudeID == nil ? Theme.accent : Theme.success)
                    }

                    Button {
                        ag.saveVerification(name: name, id: idNumber, phone: phone,
                                            city: city, birthday: birthday,
                                            faceID: faceID!, nudeID: nudeID!)
                        note = "认证通过"
                        dismiss()
                    } label: { Text("提交认证").primaryButton() }
                        .disabled(!canSubmit).opacity(canSubmit ? 1 : 0.5)
                    if !note.isEmpty { Text(note).foregroundColor(Theme.success) }
                }.padding(20)
            }
            .navigationTitle("实名认证")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("取消") { dismiss() } } }
            .sheet(item: $shooting) { target in
                AgencyVerifyCapture(albumID: ag.profile.albumID, isFace: target.kind == 0) { aid in
                    if target.kind == 0 { faceID = aid } else { nudeID = aid }
                    shooting = nil
                }
            }
        }
    }
}

struct ShootTarget: Identifiable {
    let kind: Int
    var id: Int { kind }
}

struct Field: View {
    let title: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(Theme.text2)
            TextField(title, text: $text).keyboardType(keyboard)
                .textFieldStyle(.plain).foregroundColor(Theme.text)
                .padding(10).background(Theme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

struct AgencyVerifyCapture: View, Identifiable {
    let albumID: String
    let isFace: Bool
    let onDone: (String) -> Void
    var id: Int { isFace ? 0 : 1 }
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var capture = VideoCaptureSession()
    @State private var phase = 0
    @State private var prep = 20

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if phase == 0 {
                    VStack(spacing: 18) {
                        Image(systemName: "camera.fill").font(.system(size: 56)).foregroundColor(Theme.accent)
                        Text(isFace ? "正脸照" : "裸照").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("确认后二十秒准备，自动拍摄一张，加密存本机。")
                            .font(.caption).foregroundColor(Theme.text2)
                        Button { start() } label: { Text("确认，开始准备").primaryButton() }
                    }.padding()
                } else {
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        if phase == 1 { Text("准备 \(prep)s").font(.title2.bold()).foregroundColor(.white) }
                        else { Text("已拍摄").font(.title2.bold()).foregroundColor(.white) }
                        Spacer()
                    }
                }
            }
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
            guard let data else { return }
            // 相册必须在保存前就存在：commitAsset -> addAsset 只会把 assetID
            // 登记进已存在的相册 roster，否则照片加密写入了却永远不进 assetIDs，
            // 个人中心 decryptedImage 用 album.assetIDs.contains(id) 查找必然失败。
            albums.ensureAlbum(
                id: albumID, name: "星寰娱乐 · 实名认证档案",
                startTime: Date(), sessionID: "profile", owner: .agency
            )
            _ = try? CryptoManager.shared.albumKey(for: albumID)
            guard let asset = try? VideoPipeline.shared.savePhoto(
                data: data, albumID: albumID,
                checkItemID: isFace ? "profile-face" : "profile-nude"
            ) else { return }
            albums.commitAsset(asset)
            DispatchQueue.main.async { phase = 2; onDone(asset.id); dismiss() }
        }
    }
}

/// 编辑主页图片：头像、页顶图、额外图库。实名正脸/裸照锁死。
struct AgencyGalleryEditView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var ag = AgencyManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var target = 0   // 0 avatar, 1 banner, 2 gallery
    @State private var showCapture = false

    private var candidates: [MediaAsset] {
        var out: [MediaAsset] = []
        for a in albums.albums where a.owner == .agency || a.owner == .spolia {
            out.append(contentsOf: albums.assets(in: a.id))
        }
        return out
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("编辑主页图片").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("实名认证的正脸照与裸照已锁定，不能编辑。以下可自由添加/编辑。")
                        .font(.caption).foregroundColor(Theme.text2)
                    Picker("编辑对象", selection: $target) {
                        Text("头像").tag(0); Text("页顶图").tag(1); Text("额外图库").tag(2)
                    }.pickerStyle(.segmented)

                    Button { showCapture = true } label: {
                        Label("拍摄新图加入图库", systemImage: "camera.fill").foregroundColor(Theme.accent)
                    }

                    Text(target == 2 ? "点击图片加入额外图库；已加入的点击移除。" : "点击图片设为\(target == 0 ? "头像" : "页顶图")。")
                        .font(.caption).foregroundColor(Theme.text2)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                        ForEach(candidates) { a in
                            Button { pick(a.id, albumID: a.albumID) } label: {
                                ZStack(alignment: .topTrailing) {
                                    if let img = ag.imageForAsset(a.id) {
                                        Image(uiImage: img).resizable().scaledToFill()
                                            .frame(height: 100).clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    } else {
                                        Rectangle().fill(Theme.surface2).frame(height: 100)
                                    }
                                    if isSelected(a.id) {
                                        Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.success).padding(4)
                                    }
                                }
                            }
                        }
                    }
                }.padding(20)
            }
            .navigationTitle("主页图片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { dismiss() } } }
            .sheet(isPresented: $showCapture) {
                AgencyGalleryCapture { id in
                    ag.addGallery(id)
                }
            }
        }
    }

    private func isSelected(_ id: String) -> Bool {
        switch target {
        case 0: return ag.profile.avatarID == id
        case 1: return ag.profile.bannerID == id
        default: return ag.profile.galleryIDs.contains(id)
        }
    }

    private func pick(_ id: String, albumID: String) {
        switch target {
        case 0: ag.setAvatar(id)
        case 1: ag.setBanner(id)
        default:
            if ag.profile.galleryIDs.contains(id) { ag.removeGallery(id) } else { ag.addGallery(id) }
        }
    }
}

/// 拍摄新图存进个人档案相册，返回 assetID。
struct AgencyGalleryCapture: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var ag = AgencyManager.shared
    @Environment(\.dismiss) private var dismiss
    @StateObject private var capture = VideoCaptureSession()
    @State private var phase = 0
    @State private var prep = 0
    let onDone: (String) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if phase == 0 {
                    VStack(spacing: 18) {
                        Image(systemName: "camera.fill").font(.system(size: 56)).foregroundColor(Theme.accent)
                        Text("拍摄主页图片").font(.title2.bold()).foregroundColor(Theme.text)
                        Button { phase = 1; prep = 20 } label: { Text("开始（20 秒准备）").primaryButton() }
                    }.padding()
                } else if phase == 1 {
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        Text("准备 \(prep)s").font(.title2.bold()).foregroundColor(.white)
                        Spacer()
                    }
                    .onAppear {
                        capture.configure(); capture.startPreview()
                        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                            if prep > 0 { prep -= 1 } else { t.invalidate(); shoot() }
                        }
                    }
                }
            }
            .navigationTitle("拍摄")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { dismiss() } } }
            .onDisappear { capture.stopPreview() }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: ag.profile.albumID, checkItemID: "profile-extra"
                  ) else { return }
            albums.commitAsset(asset)
            DispatchQueue.main.async { onDone(asset.id); dismiss() }
        }
    }
}
