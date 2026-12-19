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
            Text("请用后置摄像头逐件拍下脱衣过程，从穿着完整到全部脱下。张数不限，拍完点完成继续。")
                .font(.subheadline).foregroundColor(Theme.text2)
                .multilineTextAlignment(.center).padding(.horizontal)

            VStack(alignment: .leading, spacing: 10) {
                RequirementRow(text: "从所有衣物穿整齐开始，逐件拍下")
                RequirementRow(text: "动作清晰，全身始终入镜")
                RequirementRow(text: "之后全程保持全裸，仅系统允许时可穿袜子")
                RequirementRow(text: "张数不限，拍完点“完成”即可继续")
            }
            .padding(18).cardBackground().padding(.horizontal, 20)

            Button { showCapture = true } label: {
                Label("开始脱衣记录拍摄", systemImage: "camera.circle.fill").primaryButton()
            }
            .padding(.horizontal, 20)
            Spacer()
        }
        .fullScreenCover(isPresented: $showCapture) {
            ManualPhotoUploadView(
                title: "脱衣记录", albumID: albumID, checkItemID: nil,
                hint: "从穿着完整开始，逐件拍摄脱下过程，张数不限，拍完点“完成”。",
                buttonTitle: "完成，继续下一步"
            ) { _ in onNext() }
        }
    }
}
