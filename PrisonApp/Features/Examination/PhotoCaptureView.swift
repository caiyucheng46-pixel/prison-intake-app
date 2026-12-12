import SwiftUI

struct PhotoCaptureView: View {
    let albumID: String
    let onCapture: (MediaAsset) -> Void
    @StateObject private var capture = VideoCaptureSession()
    @EnvironmentObject var albums: AlbumManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button("取消") { dismiss() }.foregroundColor(Theme.text2)
                    Spacer()
                    Text("正脸照片").font(.headline).foregroundColor(Theme.text)
                    Spacer()
                    Button { capture.switchCamera() } label: {
                        Image(systemName: "camera.rotate").foregroundColor(Theme.text)
                    }
                }
                .padding(16)

                CameraLayer(session: capture)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .padding(.horizontal, 16)

                Button { capturePhoto() } label: {
                    Label("拍摄正脸", systemImage: "camera.circle.fill").primaryButton()
                }
                .padding(24)
            }
        }
        .onAppear { capture.configure(); capture.startPreview() }
        .onDisappear { capture.stopPreview() }
    }

    private func capturePhoto() {
        capture.captureStill { data in
            guard let data,
                  var asset = try? VideoPipeline.shared.savePhoto(data: data, albumID: albumID, checkItemID: nil) else { return }
            asset.caption = "正脸照片"
            albums.commitAsset(asset)
            onCapture(asset)
            dismiss()
        }
    }
}
