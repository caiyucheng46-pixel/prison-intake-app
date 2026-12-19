import SwiftUI
import AVFoundation

/// 自主拍照上传：后置摄像头预览，用户自己点快门，不限张数，
/// 每一张都即时加密存入本机相册。点「完成」即继续下一步，不设数量门槛。
/// 与旧版「准备 N 秒 + 倒计时自动连拍」不同，这里完全由用户掌控节奏，
/// 也不会因为计时器/会话未就绪而卡在 0/N。
struct ManualPhotoUploadView: View {
    @EnvironmentObject var albums: AlbumManager
    @Environment(\.dismiss) private var dismiss
    let title: String
    let albumID: String
    let checkItemID: String?
    let hint: String
    let buttonTitle: String
    let onDone: ([String]) -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var assetIDs: [String] = []
    @State private var status = ""
    @State private var showFinish = false
    @State private var busy = false

    init(title: String, albumID: String, checkItemID: String? = nil,
         hint: String = "", buttonTitle: String = "完成，继续下一步",
         onDone: @escaping ([String]) -> Void) {
        self.title = title
        self.albumID = albumID
        self.checkItemID = checkItemID
        self.hint = hint
        self.buttonTitle = buttonTitle
        self.onDone = onDone
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraLayer(session: capture).ignoresSafeArea()

            VStack {
                // 顶部：返回 + 标题 + 后置摄像头标识
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left.circle.fill")
                            .font(.title).foregroundColor(.white).shadow(radius: 3)
                    }
                    Spacer()
                    Text(title).font(.subheadline.bold()).foregroundColor(.white).shadow(radius: 3)
                    Spacer()
                    Label("后置", systemImage: "camera.fill")
                        .font(.caption).foregroundColor(.white.opacity(0.85))
                }
                .padding(.horizontal, 20).padding(.top, 12)

                Spacer()

                // 底部操作区
                VStack(spacing: 12) {
                    if !hint.isEmpty {
                        Text(hint).font(.system(size: 14)).foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 18).padding(.vertical, 8)
                            .background(.black.opacity(0.55)).clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    if !status.isEmpty {
                        Text(status).font(.caption).foregroundColor(.yellow)
                    }

                    // 已拍张数（不限数量，仅作提示）
                    if !assetIDs.isEmpty {
                        Text("已拍 \(assetIDs.count) 张").font(.caption.bold())
                            .foregroundColor(.white).padding(.horizontal, 12).padding(.vertical, 6)
                            .background(.black.opacity(0.55)).clipShape(Capsule())
                    }

                    HStack(spacing: 36) {
                        // 快门
                        Button { shoot() } label: {
                            Image(systemName: "camera.circle.fill")
                                .font(.system(size: 64)).foregroundColor(.white)
                        }
                        .disabled(busy)
                        .opacity(busy ? 0.5 : 1)
                        .accessibilityLabel("拍摄一张")

                        // 完成
                        Button { showFinish = true } label: {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 54)).foregroundColor(Theme.success)
                        }
                        .accessibilityLabel(buttonTitle)
                    }
                    .padding(.bottom, 8)

                    Button(buttonTitle) { showFinish = true }
                        .font(.subheadline.bold()).foregroundColor(.white)
                        .padding(.horizontal, 28).padding(.vertical, 12)
                        .background(Theme.success).clipShape(Capsule())
                        .padding(.bottom, 20)
                }
            }
        }
        .alert("完成拍摄？", isPresented: $showFinish) {
            Button("继续拍", role: .cancel) {}
            Button("完成并继续") { onDone(assetIDs); dismiss() }
        } message: {
            Text(assetIDs.isEmpty ? "尚未拍摄任何照片，将直接进入下一步。" : "将把已拍的 \(assetIDs.count) 张加密存入相册并进入下一步。")
        }
        .onAppear {
            capture.configure(position: .back)   // 后置摄像头
            capture.startPreview()
        }
        .onDisappear { capture.stopPreview() }
    }

    private func shoot() {
        guard !busy else { return }
        busy = true
        capture.captureStill { [weak self] data in
            guard let self else { return }
            DispatchQueue.main.async {
                self.busy = false
                guard let data,
                      let asset = try? VideoPipeline.shared.savePhoto(
                          data: data, albumID: self.albumID, checkItemID: self.checkItemID
                      ) else {
                    self.status = "拍摄失败，请重试"
                    return
                }
                self.albums.commitAsset(asset)
                self.assetIDs.append(asset.id)
                self.status = "第 \(self.assetIDs.count) 张已加密存入"
            }
        }
    }
}
