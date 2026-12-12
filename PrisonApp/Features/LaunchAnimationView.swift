import SwiftUI

/// Brand intro: "第一监狱入监管理中心",然后淡出进入验证/主界面。
/// Tappable to skip. Runs once per app launch.
struct LaunchAnimationView: View {
    let onFinish: () -> Void
    @State private var phase = 0

    var body: some View {
        ZStack {
            LinearGradient(colors: [
                Color(UIColor(red: 0.06, green: 0.08, blue: 0.10, alpha: 1)),
                Color(UIColor(red: 0.13, green: 0.15, blue: 0.17, alpha: 1)),
                Color(UIColor(red: 0.19, green: 0.16, blue: 0.10, alpha: 1)),
            ], startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()

            // soft glow
            RadialGradient(colors: [
                Color(UIColor(red: 0.78, green: 0.64, blue: 0.29, alpha: 0.28)),
                Color.clear
            ], center: .center, startRadius: 20, endRadius: 320)
            .ignoresSafeArea()

            VStack(spacing: 26) {
                Spacer()

                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(LinearGradient(colors: [Theme.accent, Color(UIColor(hex: "#6E5A22"))],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 108, height: 108)
                        .shadow(color: Theme.accent.opacity(0.5), radius: 30)
                        .scaleEffect(phase >= 1 ? 1 : 0.6)
                        .opacity(phase >= 1 ? 1 : 0)

                    Image(systemName: "building.2.fill")
                        .font(.system(size: 50, weight: .semibold))
                        .foregroundColor(.white)
                        .scaleEffect(phase >= 1 ? 1 : 0.6)
                        .opacity(phase >= 2 ? 1 : 0)
                }

                VStack(spacing: 8) {
                    Text("第一监狱管理局")
                        .font(.system(size: 28, weight: .bold, design: .default))
                        .foregroundColor(.white)
                        .opacity(phase >= 2 ? 1 : 0)
                        .offset(y: phase >= 2 ? 0 : 12)
                    Text("INTAKE MANAGEMENT SYSTEM  ·  v1.0")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.65))
                        .opacity(phase >= 3 ? 1 : 0)
                        .tracking(3)
                }

                Capsule().fill(Color.white.opacity(0.35))
                    .frame(width: 180, height: 1)
                    .scaleEffect(phase >= 3 ? 1 : 0.1)
                    .opacity(phase >= 3 ? 1 : 0)

                Text("监管专用终端 · 全程留痕 · 数据本机加密")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.7))
                    .opacity(phase >= 3 ? 1 : 0)

                Spacer()
                Text("轻触跳过").font(.caption2).foregroundColor(.white.opacity(0.35))
                    .opacity(phase >= 3 ? 1 : 0)
                    .padding(.bottom, 30)
            }
            .animation(.spring(response: 0.55, dampingFraction: 0.75), value: phase)
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onAppear {
            withAnimation { phase = 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { withAnimation { phase = 2 } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { withAnimation { phase = 3 } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { finish() }
        }
    }

    private func finish() { onFinish() }
}
