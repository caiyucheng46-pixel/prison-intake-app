import SwiftUI

struct UndressView: View {
    @EnvironmentObject var albums: AlbumManager
    let albumID: String
    let onNext: () -> Void
    @State private var showCapture = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "arrow.down.circle")
                .font(.system(size: 60)).foregroundColor(Theme.accent)
            Text("脱衣过程记录").font(.title2.bold()).foregroundColor(Theme.text)
            Text("请上传一段至少 5 分钟的全程脱衣视频：从穿着完整衣物到全部脱下，全程记录。")
                .font(.subheadline).foregroundColor(Theme.text2)
                .multilineTextAlignment(.center).padding(.horizontal)

            VStack(alignment: .leading, spacing: 10) {
                RequirementRow(text: "从所有衣物穿整齐开始拍摄，不要中途暂停")
                RequirementRow(text: "逐件脱下，动作清晰，全身始终入镜")
                RequirementRow(text: "之后全程保持全裸，仅系统允许时可穿袜子")
                RequirementRow(text: "时长至少 5 分钟，不足会要求补拍")
            }
            .padding(18).cardBackground().padding(.horizontal, 20)

            Button { showCapture = true } label: {
                Label("开始脱衣记录拍摄", systemImage: "video.circle.fill").primaryButton()
            }
            .padding(.horizontal, 20)
            Spacer()
        }
        .fullScreenCover(isPresented: $showCapture) {
            CaptureView(
                capture: VideoCaptureSession(), title: "脱衣记录",
                instruction: "请从穿着完整开始，逐件脱下衣物，全程全身入镜，至少 5 分钟。",
                minSeconds: 300, albumID: albumID, checkItemID: nil,
                captions: [
                    "请从穿着完整开始，全身入镜",
                    "逐件脱下衣物，动作清晰",
                    "请保持镜头稳定，光线充足",
                    "脱完后请正对镜头站好",
                    "之后全程保持全裸，仅可穿袜子"
                ],
                onComplete: { asset in albums.commitAsset(asset); onNext() },
            )
        }
    }
}
