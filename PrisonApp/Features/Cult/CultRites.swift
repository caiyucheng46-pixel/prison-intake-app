import SwiftUI
import AVKit

/// Opening creed — displayed at the very beginning before any rite.
struct CreedView: View {
    let creed: String
    let gods: [CultGod]
    let onNext: () -> Void
    @State private var acknowledged = false
    @State private var godIndex = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("天体教 · 教义卷轴").font(.title2.bold()).foregroundColor(Theme.text)
                Text(creed).font(.body).foregroundColor(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding().cardBackground()

                Text("六大主神").font(.headline).foregroundColor(Theme.text)
                if godIndex < gods.count {
                    let g = gods[godIndex]
                    VStack(alignment: .leading, spacing: 8) {
                        if let img = loadImage(g.imageName) {
                            Image(uiImage: img).resizable().scaledToFit()
                                .frame(maxHeight: 260).clipShape(RoundedRectangle(cornerRadius: 10))
                        } else {
                            Rectangle().fill(Theme.surface2).frame(height: 200)
                            Image(systemName: "moon.stars.fill").foregroundColor(Theme.text2)
                        }
                        Text("\(g.name) · \(g.latin)").font(.headline).foregroundColor(Theme.accent)
                        Text(g.title).font(.subheadline).foregroundColor(Theme.text)
                        Text(g.appetite).font(.caption).foregroundColor(Theme.text2)
                    }
                    .padding().cardBackground()
                    HStack {
                        Button("上一位") { godIndex = max(0, godIndex - 1) }.disabled(godIndex == 0)
                        Spacer()
                        Button("下一位") { godIndex = min(gods.count - 1, godIndex + 1) }.disabled(godIndex == gods.count - 1)
                    }.foregroundColor(Theme.accent)
                }
                Toggle("我承认我以恶为本，愿脱下伪装受六神审视", isOn: $acknowledged)
                    .colorScheme(.dark)
                Button { onNext() } label: { Text("进入净土").primaryButton() }
                    .disabled(!acknowledged).opacity(acknowledged ? 1 : 0.5)
            }
            .padding(20)
        }
    }

    private func loadImage(_ name: String) -> UIImage? {
        let fm = FileManager.default
        let candidates = [
            Bundle.main.bundleURL.appendingPathComponent("\(name).png"),
            Bundle.main.resourceURL?.appendingPathComponent("\(name).png"),
        ].compactMap { $0 }
        for u in candidates where fm.fileExists(atPath: u.path) {
            if let d = try? Data(contentsOf: u) { return UIImage(data: d) }
        }
        return nil
    }
}

/// Identity: personal info + face photo + nude-with-socks full-body.
/// Each photo: 20-second preparation countdown, then single auto capture.
struct CultIdentityView: View {
    @EnvironmentObject var albums: AlbumManager
    @Binding var info: PersonalInfo
    @Binding var faceID: String?
    @Binding var nudeSocksID: String?
    let albumID: String
    let onDone: () -> Void

    @State private var shooting: ShootKind?
    @State private var ready = false

    enum ShootKind: String, Identifiable {
        var id: String { rawValue }
        case face, nudeSocks
    }
    private var allDone: Bool { faceID != nil && nudeSocksID != nil && !info.fullName.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("留影 · 证书所需").font(.title2.bold()).foregroundColor(Theme.text)
                Text("参拜结束后，证书只保存：个人信息、正脸照、裸体穿袜全身照。其余过程不记录。")
                    .font(.caption).foregroundColor(Theme.text2)

                CultField(title: "姓名", text: $info.fullName)
                CultField(title: "性别", text: $info.gender)
                CultField(title: "证件号码", text: $info.idNumber)
                CultField(title: "联系电话", text: $info.phone, keyboard: .numberPad)
                CultField(title: "身高(cm)", text: $info.height, keyboard: .numberPad)
                CultField(title: "体重(kg)", text: $info.weight, keyboard: .numberPad)

                CultShotRow(title: "正脸照", done: faceID != nil) { shooting = .face }
                CultShotRow(title: "裸体穿袜全身照", done: nudeSocksID != nil) { shooting = .nudeSocks }

                Button { onDone() } label: { Text("进入净土").primaryButton() }
                    .disabled(!allDone).opacity(allDone ? 1 : 0.5)
            }
            .padding(20)
        }
        .sheet(item: $shooting) { kind in
            CultTimedCaptureView(
                albumID: albumID,
                kind: kind,
                guide: kind == .face
                    ? ["系统指令：正脸照即将拍摄，请面对镜头站好。", "系统指令：二十秒准备后自动拍摄一张。"]
                    : ["系统指令：请脱去全部衣物，保留袜子。", "系统指令：全身入镜、正面站立，二十秒后自动拍摄。"]
            ) { id in
                if kind == .face { faceID = id } else { nudeSocksID = id }
                shooting = nil
            }
        }
    }
}

struct CultField: View {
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

struct CultShotRow: View {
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

/// Confirm -> 20s prep (live camera) -> single auto capture.
struct CultTimedCaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let kind: CultIdentityView.ShootKind
    let guide: [String]
    let onCaptured: (String) -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var phase: Phase = .confirm
    @State private var remaining = 20
    @State private var status = ""
    enum Phase { case confirm, prep, done }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if phase == .confirm {
                    VStack(spacing: 18) {
                        Image(systemName: "camera.fill").font(.system(size: 56)).foregroundColor(Theme.accent)
                        Text(guide.first ?? "").font(.subheadline).foregroundColor(.white)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        Button { begin() } label: { Text("确认，开始二十秒准备").primaryButton() }
                        Button("取消", role: .cancel) { dismiss() }.foregroundColor(.white.opacity(0.7))
                    }
                } else {
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        if phase == .prep {
                            Text("准备 \(remaining)s").font(.title2.bold()).foregroundColor(.white)
                            Text(guide.last ?? "").font(.caption).foregroundColor(.white.opacity(0.85))
                                .multilineTextAlignment(.center).padding()
                        } else {
                            Text("已拍摄").font(.headline).foregroundColor(.white)
                        }
                        if !status.isEmpty { Text(status).font(.caption).foregroundColor(.yellow) }
                        Spacer()
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }.foregroundColor(.white)
                }
            }
            .onAppear { capture.configure(); capture.startPreview() }
            .onDisappear { capture.stopPreview(); GuidanceManager.shared.stop() }
        }
    }

    private func begin() {
        phase = .prep
        remaining = 20
        GuidanceManager.shared.speakSequence(guide)
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 }
            else { t.invalidate(); shoot() }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: albumID,
                      checkItemID: "cult-\(kind.rawValue)"
                  ) else {
                DispatchQueue.main.async { status = "拍摄失败，请重试" }
                return
            }
            albums.commitAsset(asset)
            DispatchQueue.main.async {
                phase = .done
                GuidanceManager.shared.stop()
                onCaptured(asset.id)
                dismiss()
            }
        }
    }
}

/// Net-earth: remove shoes, keep socks, remove lower garments.
struct PurityRiteView: View {
    let onNext: () -> Void
    @State private var step = 0
    @State private var remaining = 0
    @State private var timer: Timer?

    private let steps = [
        "净土之门 · 库斯托迪娅宣读门训：脱下你的鞋，足不触土。",
        "佩达侍女引你净足。袜不得脱，袜是守净之器。",
        "脱去下半身所有衣物，保留袜子。上身着衣，以示敬天；下身赤露，以示卑身。",
    ]

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "figure.stand").font(.system(size: 60)).foregroundColor(Theme.accent)
            Text(step < steps.count ? steps[step] : "净土礼成")
                .font(.subheadline).foregroundColor(Theme.text)
                .multilineTextAlignment(.center).padding(.horizontal, 30)
            if remaining > 0 {
                Text("静立 \(remaining)s").font(.title3.bold()).foregroundColor(Theme.accent)
            }
            if step < steps.count {
                Button(step == steps.count - 1 ? "净土礼成，前往祠堂" : "下一步") {
                    if step == steps.count - 1 { onNext() }
                    else { step += 1; startWait() }
                }.primaryButton()
            }
            Spacer()
        }
        .onAppear { GuidanceManager.shared.speakSequence(steps); startWait() }
        .onDisappear { timer?.invalidate(); GuidanceManager.shared.stop() }
    }

    private func startWait() {
        timer?.invalidate()
        remaining = 60
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 } else { t.invalidate() }
        }
    }
}

/// 参拜须知 — formal notice shown before the creed scroll.
struct CultNoticesView: View {
    let onNext: () -> Void
    @State private var agreed = false

    private let notices = [
        ("一", "衣衫是善的伪装，会遮蔽六神审视恶的目光。参拜全程不得穿着衣服，唯袜按各圣所之礼处置。"),
        ("二", "足袜是人与地之间的介，为守净之器。除面对执掌鞋袜的佩达神使外，任何圣所皆不得脱袜；六大主神之前尤然。"),
        ("三", "全程遵从设备语音导引，按圣所次序参拜：净土 → 祠堂 → 还愿长廊 → 圣殿，不得跳次。"),
        ("四", "试炼以题型定罚，答错即受对应之罚：掌嘴、罚跪、罚站（双脚）、罚没、诵罚。不得规避。"),
        ("五", "参拜中若仪轨未达（如该高潮而未达、令守戒而泄身、未坚持满指定时间），视为不完美，将加重惩罚。"),
        ("六", "本设备仅为导引之器，不录像外传；参拜所摄之影像加密存于本机，仅用于证书与本轮相册。"),
        ("七", "经书可随时点开，按章法诵读，不得乱读跳篇。"),
        ("八", "进入后进度会实时保存，中途退出可继承；完成参拜方可归档证书。"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Image(systemName: "scroll.fill").font(.system(size: 44)).foregroundColor(Theme.accent)
                    VStack(alignment: .leading) {
                        Text("参拜须知").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("Ordo Caelestis · 入圣地前请细读").font(.caption).foregroundColor(Theme.text2)
                    }
                }
                ForEach(notices, id: \.0) { item in
                    HStack(alignment: .top, spacing: 12) {
                        Text(item.0).font(.headline).foregroundColor(Theme.accent)
                        Text(item.1).font(.body).foregroundColor(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12).cardBackground()
                }
                Toggle("我已阅读并谨守以上须知", isOn: $agreed).colorScheme(.dark)
                Button { onNext() } label: { Text("进入教义卷轴").primaryButton() }
                    .disabled(!agreed).opacity(agreed ? 1 : 0.5)
            }
            .padding(20)
        }
    }
}
