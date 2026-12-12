import SwiftUI

struct PersonalInfoView: View {
    @EnvironmentObject var albums: AlbumManager
    let session: ExamSession
    let onNext: (PersonalInfo) -> Void

    @State private var info = PersonalInfo(
        fullName: "", gender: "男", birthDate: Date(), idNumber: "", phone: "",
        height: "", weight: "", allergies: "", notes: "",
        facePhotoID: nil, dressedVideoID: nil, verificationVideoID: nil
    )
    @State private var faceTaken = false
    @State private var dressedDone = false
    @State private var showFace = false
    @State private var showDressed = false

    private var canSubmit: Bool {
        !info.fullName.isEmpty && !info.idNumber.isEmpty && !info.phone.isEmpty && faceTaken && dressedDone
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("填写个人信息").font(.title2.bold()).foregroundColor(Theme.text).padding(.top, 16)
            ScrollView {
                VStack(spacing: 16) {
                    FormField(title: "姓名", text: $info.fullName)
                    GenderPicker(gender: $info.gender)
                    DatePicker("出生日期", selection: $info.birthDate, displayedComponents: .date)
                        .colorScheme(.dark).font(.subheadline).foregroundColor(Theme.text)
                    FormField(title: "证件号码", text: $info.idNumber)
                    FormField(title: "联系电话", text: $info.phone, keyboard: .numberPad)
                    HStack(spacing: 12) {
                        FormField(title: "身高(cm)", text: $info.height, keyboard: .decimalPad)
                        FormField(title: "体重(kg)", text: $info.weight, keyboard: .decimalPad)
                    }
                    FormField(title: "过敏史（选填）", text: $info.allergies)
                    FormField(title: "备注（选填）", text: $info.notes)

                    CaptureRequirement(
                        done: faceTaken, icon: "faceid", title: "正脸照片",
                        subtitle: "上传一张清晰正脸照片"
                    ) { showFace = true }

                    CaptureRequirement(
                        done: dressedDone, icon: "video", title: "穿着衣服展示视频",
                        subtitle: "至少 1 分钟，穿着完整衣物"
                    ) { showDressed = true }
                }
                .padding(20)
            }

            Button(action: submit) { Text("下一步 · 真人验证").primaryButton(disabled: !canSubmit) }
                .disabled(!canSubmit).padding(.horizontal, 20).padding(.vertical, 14)
        }
        .sheet(isPresented: $showFace) {
            PhotoCaptureView(albumID: session.albumID) { asset in
                info.facePhotoID = asset.id
                faceTaken = true
            }
        }
        .fullScreenCover(isPresented: $showDressed) {
            CaptureView(
                capture: VideoCaptureSession(), title: "穿着展示视频",
                instruction: "请穿着完整衣物，正对镜头缓慢转身，展示全身。至少 1 分钟。",
                minSeconds: 60, albumID: session.albumID, checkItemID: nil,
                captions: ["请穿着完整衣物正对镜头", "缓慢转身，展示全身", "保持光照充足，画面清晰"],
                onComplete: { asset in albums.commitAsset(asset); info.dressedVideoID = asset.id; dressedDone = true },
            )
        }
    }

    private func submit() { onNext(info) }
}

struct FormField: View {
    let title: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundColor(Theme.text2)
            TextField(title, text: $text)
                .keyboardType(keyboard)
                .textFieldStyle(.plain)
                .foregroundColor(Theme.text)
                .padding(12).background(Theme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel(title)
        }
    }
}

struct GenderPicker: View {
    @Binding var gender: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("性别").font(.caption).foregroundColor(Theme.text2)
            Picker("性别", selection: $gender) {
                Text("男").tag("男")
                Text("女").tag("女")
            }
            .pickerStyle(.segmented).colorScheme(.dark)
        }
    }
}

struct CaptureRequirement: View {
    let done: Bool
    let icon: String
    let title: String
    let subtitle: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: done ? "checkmark.circle.fill" : icon)
                    .font(.title2).foregroundColor(done ? Theme.success : Theme.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.subheadline.bold()).foregroundColor(Theme.text)
                    Text(subtitle).font(.caption).foregroundColor(Theme.text2)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(Theme.text2)
            }
            .padding(14).background(Theme.surface2)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .accessibilityLabel("\(title)，\(done ? "已完成" : "待完成")")
    }
}
