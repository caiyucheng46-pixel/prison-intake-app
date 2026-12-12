import SwiftUI

struct VerificationView: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let session: ExamSession
    let onNext: (String) -> Void
    @State private var showCapture = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "person.badge.shield.checkmark")
                .font(.system(size: 60)).foregroundColor(Theme.accent)
            Text("真人身份验证").font(.title2.bold()).foregroundColor(Theme.text)
            Text("请上传一段至少 3 分钟的全裸全身展示视频，用于身份核验与后续报告对比。")
                .font(.subheadline).foregroundColor(Theme.text2)
                .multilineTextAlignment(.center).padding(.horizontal)

            VStack(alignment: .leading, spacing: 10) {
                RequirementRow(text: "全身入镜，光线充足，画面稳定")
                RequirementRow(text: "正面、侧面、背面均需展示")
                RequirementRow(text: "时长至少 3 分钟，不足会要求补拍")
                RequirementRow(text: "仅用于本机核验，加密存储")
            }
            .padding(18).cardBackground().padding(.horizontal, 20)

            Button { showCapture = true } label: {
                Label("开始真人验证拍摄", systemImage: "video.circle.fill").primaryButton()
            }
            .padding(.horizontal, 20)

            Text("全程语音引导，请按提示动作")
                .font(.caption).foregroundColor(Theme.text2)
            Spacer()
        }
        .fullScreenCover(isPresented: $showCapture) {
            CaptureView(
                capture: VideoCaptureSession(), title: "真人验证",
                instruction: "请全裸全身正对镜头，按提示缓慢展示正面、侧面与背面。至少 3 分钟。",
                minSeconds: 180, albumID: albumID, checkItemID: nil,
                captions: [
                    "请全身正对镜头站立",
                    "缓慢转向左侧，展示侧面",
                    "继续转向，展示背面",
                    "转回正面，保持全身入镜",
                    "光线不足请靠近光源，画面保持稳定"
                ],
                onComplete: { asset in albums.commitAsset(asset); onNext(asset.id) },
            )
        }
    }
}

struct RequirementRow: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.success).font(.footnote)
            Text(text).font(.footnote).foregroundColor(Theme.text2)
        }
    }
}
