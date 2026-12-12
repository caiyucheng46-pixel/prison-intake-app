import SwiftUI

struct DressingWaitView: View {
    let onNext: () -> Void
    @State private var remaining = 180
    @State private var timer: Timer?

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "clock.badge.checkmark")
                .font(.system(size: 60)).foregroundColor(Theme.accent2)
            Text("请穿上衣服、鞋袜，做好准备").font(.title2.bold()).foregroundColor(Theme.text)
                .multilineTextAlignment(.center)

            Text("为确保流程完整，请等待倒计时结束后开始入监检查")
                .font(.subheadline).foregroundColor(Theme.text2).multilineTextAlignment(.center)

            ZStack {
                Circle().stroke(Theme.surface2, lineWidth: 12).frame(width: 200, height: 200)
                Circle()
                    .trim(from: 0, to: 1 - Double(remaining) / 180)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 200, height: 200)
                    .rotationEffect(.degrees(-90))
                VStack {
                    Text("\(remaining / 60):\(String(format: "%02d", remaining % 60))")
                        .font(.system(size: 44, weight: .bold, design: .monospaced)).foregroundColor(Theme.text)
                    Text("秒后开始").font(.caption).foregroundColor(Theme.text2)
                }
            }

            Text("请保持环境私密，确认镜头与光线")
                .font(.caption).foregroundColor(Theme.text2)
            Spacer()
        }
        .padding(24)
        .onAppear {
            GuidanceManager.shared.speak("请穿上衣服和鞋袜做好准备，三分钟后开始入监检查")
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
                if remaining > 0 { remaining -= 1 }
                else {
                    timer?.invalidate(); timer = nil
                    GuidanceManager.shared.speak("准备时间结束，开始脱衣记录")
                    onNext()
                }
            }
        }
        .onDisappear { timer?.invalidate(); timer = nil }
    }
}
