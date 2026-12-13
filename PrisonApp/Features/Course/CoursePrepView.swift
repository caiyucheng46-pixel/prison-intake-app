import SwiftUI

/// Preparation zone: 45-minute countdown, no in-app hints, password-gated exit
/// with progress preserved. Three tools: camera, encrypted album, slide editor.
struct CoursePrepView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared
    let onExit: () -> Void

    @State private var tool: Tool = .menu
    @State private var remaining = 45 * 60
    @State private var showExitGate = false
    @State private var timer: Timer?

    enum Tool: String { case menu, camera, album, editor }

    private var s: CourseSession? { course.session }
    private var finished: Bool { remaining <= 0 }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                if tool == .menu { menu }
                else if tool == .camera { CourseCameraView(albumID: s?.albumID ?? "") { tool = .menu } }
                else if tool == .album { CourseAlbumView { tool = .menu } }
                else { SlideEditorView { tool = .menu } }
            }
        }
        .fullScreenCover(isPresented: $showExitGate) {
            ExitGateView(onVerified: {
                showExitGate = false
                timer?.invalidate()
                onExit()
            }, onCancel: { showExitGate = false })
        }
        .onAppear {
            if let e = s?.prepElapsed { remaining = max(0, 45 * 60 - e) }
            startTimer()
        }
        .onDisappear { timer?.invalidate() }
    }

    private var header: some View {
        HStack {
            Button { showExitGate = true } label: {
                Image(systemName: "lock.fill").foregroundColor(Theme.accent)
            }.frame(width: 44, height: 44)
            Spacer()
            Text("备课区").font(.headline).foregroundColor(Theme.text)
            Spacer()
            Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                .font(.system(size: 18, weight: .bold, design: .monospaced))
                .foregroundColor(remaining < 300 ? Theme.danger : Theme.text)
                .frame(width: 80, alignment: .trailing)
        }
        .padding(.horizontal, 12).padding(.top, 8)
    }

    private var menu: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("课题：《拥抱成年——青春期健康与自我认知》")
                    .font(.subheadline).foregroundColor(Theme.text2)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 14) {
                    CourseToolCard(icon: "camera.fill", title: "相机", detail: "原生拍照与视频 · 自动连拍") { tool = .camera }
                    CourseToolCard(icon: "photo.stack.fill", title: "相册", detail: "本机真加密 · 仅自建素材") { tool = .album }
                }
                CourseToolCard(icon: "rectangle.stack.badge.plus", title: "备课平台", detail: "课件编辑 · 文本 / 图片 / 视频") { tool = .editor }

                HStack {
                    Image(systemName: finished ? "checkmark.circle.fill" : "lock.circle.fill")
                        .foregroundColor(finished ? Theme.success : Theme.accent2)
                    Text(finished ? "45 分钟已完成，可进入上课区" : "倒计时进行中，进度会自动保留")
                        .font(.caption).foregroundColor(Theme.text2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding().cardBackground()
            }
            .padding(20)
        }
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if remaining > 0 {
                remaining -= 1
                if var s = course.session {
                    s.prepElapsed = 45 * 60 - remaining
                    course.save(s)
                }
            } else {
                timer?.invalidate()
                if var s = course.session {
                    s.prepDone = true
                    s.status = .ready
                    course.save(s)
                }
            }
        }
    }
}

struct CourseToolCard: View {
    let icon: String
    let title: String
    let detail: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: icon).font(.title2).foregroundColor(Theme.accent)
                Text(title).font(.headline).foregroundColor(Theme.text)
                Text(detail).font(.caption).foregroundColor(Theme.text2)
            }
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
            .padding(14).background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .accessibilityLabel(title)
    }
}

