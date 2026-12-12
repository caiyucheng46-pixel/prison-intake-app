import SwiftUI

struct AwaitingDoctorView: View {
    @EnvironmentObject var albums: AlbumManager
    let session: ExamSession
    let onExit: () -> Void

    private var confirmed: Bool { albums.sessions[session.id]?.doctorConfirmed ?? false }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: confirmed ? "checkmark.seal.fill" : "hourglass.circle")
                .font(.system(size: 64)).foregroundColor(confirmed ? Theme.success : Theme.accent2)
            Text(confirmed ? "医生工作站已确认完成" : "请等待医生工作站确认")
                .font(.title2.bold()).foregroundColor(Theme.text)
            Text(confirmed ? "报告已生成，请在报告中心查看" : "你的检查影像已加密保存，医生工作站确认后才会生成本次检查报告。在医生工作站点击“检查结束”前，本次检查会一直保持进行中。")
                .font(.subheadline).foregroundColor(Theme.text2)
                .multilineTextAlignment(.center).padding(.horizontal)
            if confirmed { Label("可前往报告中心查看", systemImage: "doc.text").foregroundColor(Theme.success) }
            Button(action: onExit) { Text("返回").primaryButton() }.padding(.horizontal, 20)
            Spacer()
        }
        .onAppear { GuidanceManager.shared.speak("检查已全部完成，请等待医生工作站确认") }
    }
}
