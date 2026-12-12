import SwiftUI

/// Brand intro: "维兰德体检中心",然后淡出进入验证/主界面。
/// Tappable to skip. Runs once per app launch.
struct LaunchAnimationView: View {
    let onFinish: () -> Void
    @State private var phase = 0

    var body: some View {
        ZStack {
            LinearGradient(colors: [
                Color(UIColor(red: 0.04, green: 0.05, blue: 0.10, alpha: 1)),
                Color(UIColor(red: 0.09, green: 0.13, blue: 0.26, alpha: 1)),
                Color(UIColor(red: 0.16, green: 0.09, blue: 0.30, alpha: 1)),
            ], startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()

            // soft glow
            RadialGradient(colors: [
                Color(UIColor(red: 0.31, green: 0.55, blue: 1.0, alpha: 0.35)),
                Color.clear
            ], center: .center, startRadius: 20, endRadius: 320)
            .ignoresSafeArea()

            VStack(spacing: 26) {
                Spacer()

                ZStack {
                    RoundedRectangle(cornerRadius: 30)
                        .fill(LinearGradient(colors: [Theme.accent, Theme.accent2],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 108, height: 108)
                        .shadow(color: Theme.accent.opacity(0.5), radius: 30)
                        .scaleEffect(phase >= 1 ? 1 : 0.6)
                        .opacity(phase >= 1 ? 1 : 0)

                    Image(systemName: "shield.checkered")
                        .font(.system(size: 52, weight: .semibold))
                        .foregroundColor(.white)
                        .scaleEffect(phase >= 1 ? 1 : 0.6)
                        .opacity(phase >= 2 ? 1 : 0)
                }

                VStack(spacing: 8) {
                    Text("维兰德体检中心")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .opacity(phase >= 2 ? 1 : 0)
                        .offset(y: phase >= 2 ? 0 : 12)
                    Text("W E I L A N D   H E A L T H")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.65))
                        .opacity(phase >= 3 ? 1 : 0)
                        .tracking(3)
                }

                Capsule().fill(Color.white.opacity(0.35))
                    .frame(width: 180, height: 1)
                    .scaleEffect(phase >= 3 ? 1 : 0.1)
                    .opacity(phase >= 3 ? 1 : 0)

                Text("隐私 · 精准 · 专属")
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
