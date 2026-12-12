import SwiftUI

// MARK: - Rules reading

struct RulesView: View {
    @EnvironmentObject var albums: AlbumManager
    let lines: [String]
    let onNext: () -> Void
    @State private var checked = false
    @State private var scrolled = false
    @State private var speakingIndex = 0

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 14) {
                Text("监规告知").font(.title2.bold()).foregroundColor(Theme.text)
                Text("请完整阅读以下监狱管理规定").font(.caption).foregroundColor(Theme.text2)
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(lines.indices, id: \.self) { i in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(i + 1).").font(.subheadline.bold()).foregroundColor(Theme.accent)
                                Text(lines[i]).font(.subheadline).foregroundColor(Theme.text)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding().cardBackground()
                }
                Toggle("本人已完整阅读并理解上述监规", isOn: $checked)
                    .colorScheme(.dark).padding(.horizontal)
                Button(action: onNext) { Text("确认并进入下一步").primaryButton() }
                    .disabled(!checked).opacity(checked ? 1 : 0.5)
                    .padding(.horizontal)
            }
            .padding(.vertical)
        }
        .onAppear { speakRules() }
    }

    /// Read every rule aloud, not just the first line. Queue each rule as a
    /// separate utterance so the speech engine never truncates long text.
    private func speakRules() {
        guard !lines.isEmpty else { return }
        GuidanceManager.shared.speak("请完整阅读以下监狱管理规定")
        var script = lines
        func next() {
            guard !script.isEmpty else { return }
            let line = script.removeFirst()
            DispatchQueue.main.async { speakingIndex += 1 }
            GuidanceManager.shared.speak(line)
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { next() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { next() }
    }
}

// MARK: - Timed instruction (camera + mic live, guidance overlay not recorded)

struct TimedInstructionView: View {
    let title: String
    let seconds: Int
    let lines: [String]
    let buttonTitle: String
    let onNext: () -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var remaining = 0
    @State private var lineIndex = 0

    var body: some View {
        ZStack {
            // Live camera, never recorded on this stage.
            Color.black.ignoresSafeArea()
            CameraLayer(session: capture).ignoresSafeArea()

            VStack {
                HStack {
                    Text(title).font(.headline).foregroundColor(.white).shadow(radius: 3)
                    Spacer()
                    Text("倒计时 \(max(0, remaining))s").font(.caption).foregroundColor(.white)
                        .padding(6).background(.black.opacity(0.5)).clipShape(Capsule())
                }
                .padding()

                Spacer()

                // Non-burned-in guidance overlay.
                if lineIndex < lines.count {
                    Text(lines[lineIndex])
                        .font(.system(size: 15)).foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding().background(.black.opacity(0.62))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal, 24)
                }

                Text("摄像头与麦克风已开启 · 本阶段不录制")
                    .font(.caption2).foregroundColor(.white.opacity(0.7))
                    .padding(.top, 8)

                Button {
                    guard remaining <= 0 else { return }
                    onNext()
                } label: {
                    Text(remaining <= 0 ? buttonTitle : "请等待 \(remaining) 秒")
                        .primaryButton()
                }
                .disabled(remaining > 0).opacity(remaining > 0 ? 0.5 : 1)
                .padding()
            }
        }
        .onAppear {
            capture.configure(); capture.startPreview()
            remaining = seconds
            speakCurrent()
            Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
                if remaining > 0 { remaining -= 1 }
                else { t.invalidate() }
            }
        }
        .onDisappear { capture.stopPreview() }
    }

    private func speakCurrent() {
        guard lineIndex < lines.count else { return }
        GuidanceManager.shared.speak(lines[lineIndex])
        if lineIndex + 1 < lines.count {
            let delay = Double(seconds / max(1, lines.count))
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                lineIndex += 1; speakCurrent()
            }
        }
    }
}

// MARK: - Personal info with face capture

struct IntakePersonalView: View {
    @Binding var info: PersonalInfo
    @Binding var faceTaken: Bool
    let albumID: String
    let onNext: () -> Void

    @State private var showFace = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    Text("第一步 · 个人资料与正脸").font(.title2.bold()).foregroundColor(Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    FormField(title: "姓名", text: $info.fullName)
                    FormField(title: "性别", text: $info.gender)
                    FormField(title: "证件号码", text: $info.idNumber)
                    FormField(title: "联系电话", text: $info.phone, keyboard: .numberPad)
                    FormField(title: "身高(cm)", text: $info.height, keyboard: .numberPad)
                    FormField(title: "体重(kg)", text: $info.weight, keyboard: .numberPad)
                    FormField(title: "过敏史", text: $info.allergies)
                    FormField(title: "备注", text: $info.notes)

                    Button {
                        showFace = true
                    } label: {
                        Label(faceTaken ? "正脸已拍摄 · 重新拍摄" : "拍摄正脸照片",
                              systemImage: faceTaken ? "checkmark.circle.fill" : "camera.fill")
                            .primaryButton()
                    }
                    Button(action: onNext) { Text("确认资料并继续").primaryButton() }
                        .disabled(!faceTaken || info.fullName.isEmpty || info.idNumber.isEmpty)
                        .opacity(faceTaken && !info.fullName.isEmpty && !info.idNumber.isEmpty ? 1 : 0.5)
                }
                .padding(20)
            }
        }
        .sheet(isPresented: $showFace) {
            PhotoCaptureView(albumID: albumID) { asset in
                info.facePhotoID = asset.id
                faceTaken = true
            }
        }
    }
}

// MARK: - Inventory form

struct InventoryView: View {
    let fields: [String]
    @Binding var values: [String: Bool]
    let onNext: () -> Void

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    Text("物品寄存登记").font(.title2.bold()).foregroundColor(Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("请勾选已寄存的全部衣物与个人物品，确认后进入答辩。")
                        .font(.caption).foregroundColor(Theme.text2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(fields, id: \.self) { f in
                        HStack {
                            Image(systemName: values[f] == true ? "checkmark.square.fill" : "square")
                                .foregroundColor(values[f] == true ? Theme.success : Theme.text2)
                            Text(f).foregroundColor(Theme.text)
                            Spacer()
                        }
                        .padding(12).background(Theme.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .contentShape(Rectangle())
                        .onTapGesture { values[f] = !(values[f] ?? false) }
                    }
                    Button(action: onNext) { Text("确认寄存完成").primaryButton() }
                }
                .padding(20)
            }
        }
    }
}

// MARK: - Completion notice

struct CompletionView: View {
    let text: String
    let onDone: () -> Void
    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 24) {
                Spacer()
                Image(systemName: "checkmark.seal.fill").font(.system(size: 80)).foregroundColor(Theme.success)
                Text("入监程序完成").font(.title.bold()).foregroundColor(Theme.text)
                Text(text).font(.subheadline).foregroundColor(Theme.text2)
                    .multilineTextAlignment(.center).padding(.horizontal, 30)
                Button(action: onDone) { Text("返回入口").primaryButton() }.padding(.horizontal, 30)
                Spacer()
            }
        }
        .onAppear { GuidanceManager.shared.speak(text) }
    }
}
