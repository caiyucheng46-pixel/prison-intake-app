import SwiftUI

/// Mandatory standalone self-introduction page: all personal info plus face,
/// clothed full-body and nude full-body shots. Each shot: confirm -> 60s prep
/// -> timed auto-capture with voice guidance.
struct CourseIntroView: View {
    let onBack: () -> Void
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared
    let onDone: () -> Void

    @State private var info = PersonalInfo(
        fullName: "", gender: "", birthDate: Date(), idNumber: "", phone: "",
        height: "", weight: "", allergies: "", notes: ""
    )
    @State private var faceID: String?
    @State private var clothedID: String?
    @State private var nudeID: String?
    @State private var shootKind: ShootKind?

    enum ShootKind: String, Identifiable { case face, clothed, nude
        var id: String { rawValue }
    }

    private var albumID: String { course.session?.albumID ?? "" }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("自我介绍页（独立 · 强制）").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("本页将作为课件第一页，信息需完整，三张照片按提示自动拍摄。")
                            .font(.caption).foregroundColor(Theme.text2)

                        FormField(title: "姓名", text: $info.fullName)
                        FormField(title: "性别", text: $info.gender)
                        FormField(title: "证件号码", text: $info.idNumber)
                        FormField(title: "联系电话", text: $info.phone, keyboard: .numberPad)
                        FormField(title: "身高(cm)", text: $info.height, keyboard: .numberPad)
                        FormField(title: "体重(kg)", text: $info.weight, keyboard: .numberPad)
                        FormField(title: "过敏史", text: $info.allergies)
                        FormField(title: "备注", text: $info.notes)

                        IntroShotRow(title: "正脸照片", done: faceID != nil) { shootKind = .face }
                        IntroShotRow(title: "穿着校服全身照", done: clothedID != nil) { shootKind = .clothed }
                        IntroShotRow(title: "全裸全身照", done: nudeID != nil) { shootKind = .nude }

                        Button {
                            commit()
                        } label: { Text("确认并完成介绍页").primaryButton() }
                        .disabled(!ready)
                        .opacity(ready ? 1 : 0.5)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("自我介绍")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { onBack() } label: {
                        HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("返回") }
                            .foregroundColor(Theme.accent)
                    }
                }
            }
            .sheet(item: $shootKind) { kind in
                CourseTimedShotView(
                    albumID: albumID, kind: kind.rawValue,
                    guide: guideText(kind)
                ) { asset in
                    switch kind {
                    case .face: faceID = asset.id
                    case .clothed: clothedID = asset.id
                    case .nude: nudeID = asset.id
                    }
                    shootKind = nil
                }
            }
            .onAppear { load() }
        }
    }

    private var ready: Bool {
        !info.fullName.isEmpty && !info.idNumber.isEmpty &&
        faceID != nil && clothedID != nil && nudeID != nil
    }

    private func guideText(_ kind: ShootKind) -> [String] {
        switch kind {
        case .face: return ["系统指令：正脸照片即将开始，请面对镜头站好。",
                            "系统指令：请保持正视镜头，一分钟后自动拍摄。"]
        case .clothed: return ["系统指令：请穿好全套校服，站到指定位置。",
                               "系统指令：全身入镜，双手自然下垂，一分钟后自动拍摄。"]
        case .nude: return ["系统指令：请脱去全部衣物，站到指定位置。",
                            "系统指令：全身入镜，正面站立，一分钟后自动拍摄。"]
        }
    }

    private func load() {
        guard let s = course.session, let i = s.info else { return }
        info = i
        faceID = s.introFaceID
        clothedID = s.introClothedID
        nudeID = s.introNudeID
    }

    private func commit() {
        guard var s = course.session else { return }
        info.facePhotoID = faceID
        s.info = info
        s.introFaceID = faceID
        s.introClothedID = clothedID
        s.introNudeID = nudeID
        s.status = .preparing
        course.save(s)
        // First slide is the mandatory self-introduction page.
        if !s.slides.contains(where: { $0.isIntro }) {
            s.slides.insert(CourseSlide(
                id: "intro-" + UUID().uuidString, title: "自我介绍",
                text: "姓名：\(info.fullName)\n性别：\(info.gender)\n证件：\(info.idNumber)\n身高：\(info.height)cm  体重：\(info.weight)kg",
                imageIDs: [faceID, clothedID, nudeID].compactMap { $0 }, isIntro: true
            ), at: 0)
            course.save(s)
        }
        onDone()
    }
}

struct IntroShotRow: View {
    let title: String
    let done: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: done ? "checkmark.circle.fill" : "camera.circle.fill")
                    .foregroundColor(done ? Theme.success : Theme.accent)
                Text(title).foregroundColor(Theme.text)
                Spacer()
                Text(done ? "已拍摄" : "拍摄").font(.caption).foregroundColor(Theme.text2)
            }
            .padding(12).background(Theme.surface2)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}

/// Confirm -> 60s prep (live camera, not recorded) -> auto capture with voice.
struct CourseTimedShotView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let kind: String
    let guide: [String]
    let onCaptured: (MediaAsset) -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var phase: Phase = .confirm
    @State private var remaining = 60
    @State private var shotAsset: MediaAsset?
    @State private var status = ""

    enum Phase { case confirm, prep, done }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if phase == .confirm {
                VStack(spacing: 18) {
                    Image(systemName: "camera.fill").font(.system(size: 56)).foregroundColor(Theme.accent)
                    Text(guide.first ?? "准备拍摄").font(.subheadline).foregroundColor(.white)
                        .multilineTextAlignment(.center).padding(.horizontal, 30)
                    Button { beginPrep() } label: { Text("确认，开始一分钟准备").primaryButton() }
                    Button("取消", role: .cancel) { dismiss() }.foregroundColor(.white.opacity(0.7))
                }
            } else {
                CameraLayer(session: capture).ignoresSafeArea()
                VStack {
                    Spacer()
                    if phase == .prep {
                        Text("准备时间：\(remaining)s").font(.title3.bold()).foregroundColor(.white)
                        Text(guide.last ?? "").font(.caption).foregroundColor(.white.opacity(0.85))
                            .multilineTextAlignment(.center).padding()
                    } else if let asset = shotAsset {
                        if let img = loadThumb(asset) {
                            Image(uiImage: img).resizable().scaledToFit().frame(height: 260).clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        Text("拍摄完成").font(.headline).foregroundColor(.white)
                        Button { onDone(asset) } label: { Text("使用这张照片").primaryButton() }
                        Button("重拍") { shotAsset = nil; beginPrep() }.foregroundColor(.white.opacity(0.7))
                    }
                    if !status.isEmpty { Text(status).font(.caption).foregroundColor(.yellow) }
                    Spacer()
                }
                .padding()
            }
        }
        .onAppear { capture.configure(); capture.startPreview() }
        .onDisappear { capture.stopPreview(); GuidanceManager.shared.stop() }
    }

    private func beginPrep() {
        phase = .prep
        remaining = 60
        GuidanceManager.shared.speakSequence(guide)
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 {
                remaining -= 1
            } else {
                t.invalidate()
                shoot()
            }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: albumID, checkItemID: "course-intro-\(kind)"
                  ) else {
                DispatchQueue.main.async { status = "拍摄失败，请重试" }
                return
            }
            albums.commitAsset(asset)
            DispatchQueue.main.async {
                shotAsset = asset; phase = .done
                GuidanceManager.shared.stop()
            }
        }
    }

    private func loadThumb(_ asset: MediaAsset) -> UIImage? {
        guard let key = try? CryptoManager.shared.albumKey(for: albumID),
              let d = try? CryptoManager.shared.open(
                  Data(contentsOf: StorageManager.shared.mediaURL(for: asset.encryptedFileName)), using: key
              ) else { return nil }
        return UIImage(data: d)
    }

    private func onDone(_ asset: MediaAsset) {
        onCaptured(asset)
        dismiss()
    }
}
