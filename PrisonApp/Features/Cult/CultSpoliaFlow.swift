import SwiftUI
import AVFoundation
import CoreImage.CIFilterBuiltins
import PhotosUI

/// QR payload is an opaque random token with no private data, no hash, no
/// encryption — only this app's registry can resolve it to a trophy album.
struct CultSpoliaQR: View {
    let token: String
    var body: some View {
        VStack(spacing: 12) {
            if let img = generateQR(token) {
                Image(uiImage: img).interpolation(.none).resizable().scaledToFit()
                    .frame(width: 220, height: 220)
                    .padding().background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            Text(token).font(.caption2).foregroundColor(Theme.text2)
                .textSelection(.enabled)
            Text("仅本 App 扫码有效 · 二维码不含任何隐私、哈希或加密内容")
                .font(.caption2).foregroundColor(Theme.text2)
                .multilineTextAlignment(.center)
        }
    }

    private func generateQR(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let out = filter.outputImage else { return nil }
        let scale = 8
        let scaled = out.transformed(by: CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale)))
        return UIImage(ciImage: scaled)
    }
}

/// Scan a spolia QR — camera or photo library import.
struct CultQRScanner: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var spolia = CultSpoliaManager.shared
    @State private var scannedToken = ""
    @State private var showPhotoPicker = false
    @State private var message = ""
    @State private var resolved: CultSpolia?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 18) {
                    Text("扫码进入战利品相册").font(.title2.bold()).foregroundColor(Theme.text)
                    CameraQRView { code in
                        scannedToken = code
                        resolve(code)
                    }
                    .frame(height: 320)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    HStack(spacing: 14) {
                        Button { showPhotoPicker = true } label: {
                            Label("从相册导入二维码", systemImage: "photo.on.rectangle")
                        }.foregroundColor(Theme.accent)
                    }
                    TextField("或手动输入二维码字符", text: $scannedToken)
                        .textFieldStyle(.plain).foregroundColor(Theme.text)
                        .padding(10).background(Theme.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Button("进入") { resolve(scannedToken) }.primaryButton()
                    if !message.isEmpty { Text(message).font(.caption).foregroundColor(Theme.danger) }
                    if let s = resolved {
                        NavigationLink("进入相册：\(s.tier)") {
                            CultSpoliaAlbumView(spolia: s)
                        }.foregroundColor(Theme.success)
                    }
                }.padding(20)
            }
            .navigationTitle("扫码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { dismiss() } } }
            .sheet(isPresented: $showPhotoPicker) {
                QRPhotoPicker { img in
                    if let code = decodeQR(img) { scannedToken = code; resolve(code) }
                    else { message = "图片中未识别到二维码" }
                }
            }
        }
    }

    private func resolve(_ token: String) {
        if let s = spolia.find(token: token) {
            resolved = s
            message = ""
        } else {
            resolved = nil
            message = "无效二维码或相册已删除"
        }
    }

    private func decodeQR(_ image: UIImage) -> String? {
        guard let cg = image.cgImage else { return nil }
        let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil,
                                  options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        let ci = CIImage(cgImage: cg)
        return detector?.features(in: ci).compactMap { ($0 as? CIQRCodeFeature)?.messageString }.first
    }
}

struct CameraQRView: UIViewRepresentable {
    let onCode: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.backgroundColor = UIColor.black
        let layer = AVCaptureVideoPreviewLayer(session: context.coordinator.session)
        layer.frame = .zero
        layer.videoGravity = .resizeAspectFill
        v.layer.addSublayer(layer)
        context.coordinator.layer = layer
        // Ask permission first, then configure — otherwise the first (and any
        // subsequent) open shows a black screen because the input is nil.
        context.coordinator.requestAndSetup()
        return v
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.layer?.frame = uiView.bounds
        if context.coordinator.layer?.frame == .zero {
            context.coordinator.layer?.frame = uiView.bounds
        }
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.teardown()
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        let onCode: (String) -> Void
        let session = AVCaptureSession()
        var layer: AVCaptureVideoPreviewLayer?
        private var configured = false
        private var lastCode = ""
        private var lastTime: TimeInterval = 0

        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func requestAndSetup() {
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized:
                setup()
            case .notDetermined:
                AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                    guard granted else { return }
                    DispatchQueue.main.async { self?.setup() }
                }
            default:
                break
            }
        }

        private func setup() {
            guard !configured else { return }
            configured = true
            session.beginConfiguration()
            guard let cam = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: cam),
                  session.canAddInput(input) else {
                session.commitConfiguration(); return
            }
            session.addInput(input)
            let out = AVCaptureMetadataOutput()
            out.setMetadataObjectsDelegate(self, queue: .main)
            if session.canAddOutput(out) {
                session.addOutput(out)
                if out.availableMetadataObjectTypes.contains(.qr) {
                    out.metadataObjectTypes = [.qr]
                }
            }
            session.commitConfiguration()
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self, !self.session.isRunning else { return }
                self.session.startRunning()
            }
        }

        func metadataOutput(_ o: AVCaptureMetadataOutput,
                            didOutput objects: [AVMetadataObject],
                            from connection: AVCaptureConnection) {
            guard let obj = objects.first as? AVMetadataMachineReadableCodeObject,
                  let code = obj.stringValue else { return }
            let now = Date().timeIntervalSince1970
            guard code != lastCode || now - lastTime > 2 else { return }
            lastCode = code; lastTime = now
            onCode(code)
        }

        func teardown() {
            if session.isRunning { session.stopRunning() }
            layer?.removeFromSuperlayer()
            layer = nil
        }
    }
}

struct QRPhotoPicker: View {
    @Environment(\.dismiss) private var dismiss
    let onPick: (UIImage) -> Void
    @State private var item: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 18) {
                    PhotosPicker(selection: $item, matching: .images) {
                        Label("选择含二维码的图片", systemImage: "photo")
                            .foregroundColor(Theme.accent)
                    }
                    Text("选一张保存的二维码图片，App 会自动识别。")
                        .font(.caption).foregroundColor(Theme.text2)
                }.padding()
            }
            .navigationTitle("导入二维码")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { dismiss() } } }
            .onChange(of: item) { _, new in
                guard let new else { return }
                Task {
                    if let data = try? await new.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        await MainActor.run { onPick(img); dismiss() }
                    }
                }
            }
        }
    }
}

/// Bribe 斯波莉娅 before the certificate: select at least three nude images
/// from the round album as offerings. More is allowed but gives no extra
/// reward beyond a higher certificate tier.
struct SpoliaBribeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    let cert: CultCertificate
    let onDone: ([String]) -> Void
    @State private var selected: Set<String> = []
    @State private var message = ""

    private var candidates: [MediaAsset] {
        albums.assets(in: cert.albumID).filter { $0.kind == .photo }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("上供斯波莉娅").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("至少选 3 张裸照作为贡品。她阅毕大悦，赐二维码与分级证书。多供无额外奖励，只提升证书等级。")
                            .font(.caption).foregroundColor(Theme.text2)
                        Text("已选 \(selected.count) 张").font(.subheadline).foregroundColor(Theme.accent)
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
                                            Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.success)
                                                .padding(4)
                                        }
                                    }
                                }
                            }
                        }
                        if !message.isEmpty { Text(message).font(.caption).foregroundColor(Theme.danger) }
                        Button {
                            if selected.count < 3 { message = "至少上供 3 张"; return }
                            onDone(Array(selected)); dismiss()
                        } label: { Text("献上 \(selected.count) 张贡品").primaryButton() }
                            .disabled(selected.count < 3).opacity(selected.count >= 3 ? 1 : 0.5)
                    }.padding(20)
                }
            }
            .navigationTitle("上供")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("取消") { dismiss() } } }
        }
    }
}
