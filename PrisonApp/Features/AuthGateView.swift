import SwiftUI
import LocalAuthentication

/// Presented ONLY when leaving the exam/report modules. Entering is always
/// frictionless. Provides a cancel button and keeps the footnote out of the
/// keyboard area by using safeAreaInset instead of pinning it to the bottom.
struct ExitGateView: View {
    @EnvironmentObject var auth: AuthManager
    let onVerified: () -> Void
    let onCancel: () -> Void

    @State private var code = ""
    @State private var confirm = ""
    @State private var settingUp = false
    @State private var message = ""

    private var isSetup: Bool { settingUp || !auth.isPasscodeSet }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    Spacer(minLength: 30)

                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(LinearGradient(colors: [Theme.accent, Theme.accent2],
                                                        startPoint: .topLeading, endPoint: .bottomTrailing))

                    Text(isSetup ? "设置退出密钥" : "验证后退出")
                        .font(.title2.bold()).foregroundColor(Theme.text)
                    Text(isSetup ? "首次退出需设置至少 6 位密钥，请牢记" : "请输入密钥或验证生物识别以退出当前模块")
                        .font(.subheadline).foregroundColor(Theme.text2)
                        .multilineTextAlignment(.center)

                    VStack(spacing: 14) {
                        SecureField("密钥", text: $code)
                            .textContentType(.password).keyboardType(.numberPad)
                            .padding(14).background(Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .foregroundColor(Theme.text)
                            .accessibilityLabel("密钥输入框")

                        if isSetup {
                            SecureField("再次确认密钥", text: $confirm)
                                .textContentType(.password).keyboardType(.numberPad)
                                .padding(14).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .foregroundColor(Theme.text)
                                .accessibilityLabel("确认密钥输入框")
                        }

                        if !message.isEmpty {
                            Text(message).font(.footnote).foregroundColor(Theme.danger)
                        }

                        Button(action: submit) {
                            Text(isSetup ? "设置并退出" : "验证并退出").primaryButton()
                        }

                        if auth.biometricAvailable() && !isSetup {
                            Button {
                                Task {
                                    do {
                                        try await auth.authenticateBiometric(reason: "验证身份以退出当前模块")
                                        onVerified()
                                    } catch {
                                        message = "生物识别未通过，请用密钥"
                                    }
                                }
                            } label: {
                                Label(auth.biometryType() == .faceID ? "使用面容 ID 退出" : "使用触控 ID 退出",
                                      systemImage: auth.biometryType() == .faceID ? "faceid" : "touchid")
                                .foregroundColor(Theme.accent)
                                .frame(maxWidth: .infinity, minHeight: 44)
                            }
                        }

                        if auth.isLockedOut(), let deadline = auth.lockoutDeadline() {
                            Text("尝试次数过多，请等待 \(deadline, style: .time) 后重试")
                                .font(.footnote).foregroundColor(Theme.danger)
                        }
                    }

                    // Explicit cancel: stay in the current module.
                    Button(action: onCancel) {
                        Text("取消，返回当前模块").foregroundColor(Theme.text2)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .accessibilityLabel("取消退出")

                    Spacer(minLength: 20)
                }
                .padding(.horizontal, 28)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func submit() {
        if isSetup {
            guard code.count >= 6 else { message = "密钥至少 6 位"; return }
            guard code == confirm else { message = "两次输入不一致"; return }
            do {
                try auth.setPasscode(code)
                onVerified()
            } catch { message = "设置失败" }
        } else {
            if auth.verifyPasscode(code) {
                onVerified()
            } else {
                message = "密钥错误，剩余 \(auth.remainingAttempts()) 次"
                code = ""
            }
        }
    }
}
