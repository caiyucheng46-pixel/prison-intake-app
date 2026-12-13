import SwiftUI
import AVKit

/// Lecture zone: 20-minute delivery using the self-made deck. No recording.
/// Starts in full uniform for a greeting, then undresses and lectures.
struct CourseLectureView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared
    let onExit: () -> Void

    @State private var phase: Phase = .uniform
    @State private var remaining = 20 * 60
    @State private var page = 0
    @State private var showExitGate = false
    @State private var timer: Timer?

    enum Phase { case uniform, undress, presentation, lecturing, finished }

    private var slides: [CourseSlide] { course.session?.slides ?? [] }
    private var lectureInProgress: Bool { phase == .lecturing }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { showExitGate = true } label: {
                        Image(systemName: "lock.fill").foregroundColor(Theme.accent)
                    }.frame(width: 44, height: 44)
                    Spacer()
                    Text("上课区").font(.headline).foregroundColor(Theme.text)
                    Spacer()
                    Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                        .font(.system(size: 17, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.text)
                        .frame(width: 80, alignment: .trailing)
                }.padding(.horizontal, 12).padding(.top, 8)

                switch phase {
                case .uniform:
                    LecturePrepView(
                        title: "全套校服问好",
                        detail: "请穿好全套校服，面向镜头问好，随后点击开始脱衣。",
                        button: "问好完成，开始脱衣"
                    ) { phase = .undress }
                case .undress:
                    LecturePrepView(
                        title: "脱去全套校服",
                        detail: "请脱去全部衣物，随后进行 5 分钟个人展示。全程不录制视频。",
                        button: "准备完成，开始个人展示"
                    ) { startPresentation() }
                case .presentation:
                    presentationView
                case .lecturing, .finished:
                    if page < slides.count { slideView(slides[page]) }
                    else { finishedView }
                    lectureControls
                }
            }
        }
        .fullScreenCover(isPresented: $showExitGate) {
            ExitGateView(onVerified: {
                showExitGate = false
                timer?.invalidate()
                GuidanceManager.shared.stop()
                onExit()
            }, onCancel: { showExitGate = false })
        }
        .onAppear {
            if let s = course.session {
                if s.presentationDone == false, s.presentationElapsed > 0 {
                    phase = .presentation
                    remaining = max(0, 5 * 60 - s.presentationElapsed)
                } else if s.lectureElapsed > 0 {
                    phase = .lecturing
                    remaining = max(0, 20 * 60 - s.lectureElapsed)
                }
            }
        }
        .onDisappear { timer?.invalidate() }
    }

    @ViewBuilder
    private func slideView(_ slide: CourseSlide) -> some View {
        GeometryReader { geo in
            let canvas = CGSize(width: geo.size.width, height: geo.size.width * 9 / 16)
            ZStack(alignment: .topLeading) {
                Color(uiColor: UIColor(hex: slide.backgroundHex.isEmpty ? "#FFFFFF" : slide.backgroundHex))
                if slide.elements.isEmpty {
                    VStack(spacing: 12) {
                        Text(slide.title).font(.title.bold()).foregroundColor(.black)
                        Text(slide.text).font(.body).foregroundColor(.black)
                        ForEach(slide.imageIDs, id: \.self) { id in
                            if let img = image(for: id) {
                                Image(uiImage: img).resizable().scaledToFit().frame(maxHeight: 300)
                            }
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ForEach(slide.elements.sorted { $0.z < $1.z }) { el in
                        LectureElementView(element: el, assets: albumAssets, parentSize: canvas, albums: albums)
                            .position(
                                x: el.x * canvas.width + el.w * canvas.width / 2,
                                y: el.y * canvas.height + el.h * canvas.height / 2
                            )
                    }
                }
            }
            .frame(width: canvas.width, height: canvas.height)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }

    private var albumAssets: [MediaAsset] {
        guard let s = course.session else { return [] }
        return albums.assets(in: s.albumID)
    }

    /// Five-minute personal display: the self-introduction page prepared
    /// during prep is shown first, with a live countdown. No recording.
    private var presentationView: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if let intro = slides.first(where: { $0.isIntro }) ?? slides.first {
                VStack(spacing: 16) {
                    HStack {
                        Label("个人展示页 · 自我介绍", systemImage: "person.crop.rectangle.fill")
                            .foregroundColor(Theme.accent)
                        Spacer()
                        Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                            .font(.system(size: 20, weight: .bold, design: .monospaced))
                            .foregroundColor(Theme.text)
                    }
                    ScrollView {
                        if intro.elements.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                Text(intro.title.isEmpty ? "自我介绍" : intro.title)
                                    .font(.title2.bold()).foregroundColor(Theme.text)
                                if !intro.text.isEmpty {
                                    Text(intro.text).font(.body).foregroundColor(Theme.text)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                ForEach(intro.imageIDs, id: \.self) { id in
                                    if let img = image(for: id) {
                                        Image(uiImage: img).resizable().scaledToFit()
                                            .clipShape(RoundedRectangle(cornerRadius: 12))
                                    }
                                }
                            }
                        } else {
                            GeometryReader { g in
                                let canvas = CGSize(width: g.size.width, height: g.size.width * 9 / 16)
                                ZStack(alignment: .topLeading) {
                                    Color(uiColor: UIColor(hex: intro.backgroundHex.isEmpty ? "#FFFFFF" : intro.backgroundHex))
                                    ForEach(intro.elements.sorted { $0.z < $1.z }) { el in
                                        LectureElementView(element: el, assets: albumAssets, parentSize: canvas, albums: albums)
                                            .position(x: el.x * canvas.width + el.w * canvas.width / 2,
                                                      y: el.y * canvas.height + el.h * canvas.height / 2)
                                    }
                                }
                                .frame(width: canvas.width, height: canvas.height)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                    Text("展示 5 分钟后自动进入授课 · 不录制")
                        .font(.caption).foregroundColor(Theme.text2)
                }
                .padding(20)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "person.crop.rectangle").font(.system(size: 60)).foregroundColor(Theme.text2)
                    Text("个人展示页尚未准备").foregroundColor(Theme.text2)
                    Text("请在备课区完成自我介绍页").font(.caption).foregroundColor(Theme.text2)
                }
            }
        }
    }

    private var finishedView: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "checkmark.seal.fill").font(.system(size: 70)).foregroundColor(Theme.success)
            Text("授课完成").font(.title.bold()).foregroundColor(Theme.text)
            Text("20 分钟授课结束，本轮流程已完成。").foregroundColor(Theme.text2)
            Spacer()
        }
    }

    private var lectureControls: some View {
        HStack {
            Button { if page > 0 { page -= 1 } } label: {
                Image(systemName: "chevron.left.circle.fill").font(.title2).foregroundColor(Theme.accent)
            }.disabled(page == 0)
            Spacer()
            Text("第 \(min(page + 1, slides.count))/\(slides.count) 页").font(.caption).foregroundColor(Theme.text2)
            Spacer()
            Button {
                if page + 1 < slides.count { page += 1 }
                else { phase = .finished; complete() }
            } label: {
                Image(systemName: "chevron.right.circle.fill").font(.title2).foregroundColor(Theme.accent)
            }
        }
        .padding(16)
    }

    private func startPresentation() {
        phase = .presentation
        remaining = 5 * 60
        GuidanceManager.shared.speak("个人展示开始，请介绍自己，五分钟后进入正式授课")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if remaining > 0 {
                remaining -= 1
                if var s = course.session {
                    s.presentationElapsed = 5 * 60 - remaining
                    course.save(s)
                }
            } else {
                timer?.invalidate()
                if var s = course.session {
                    s.presentationDone = true
                    s.presentationElapsed = 5 * 60
                    course.save(s)
                }
                startLecture()
            }
        }
    }

    private func startLecture() {
        phase = .lecturing
        remaining = 20 * 60
        GuidanceManager.shared.speak("授课开始，请使用自己的课件讲解")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if remaining > 0 {
                remaining -= 1
                if var s = course.session {
                    s.lectureElapsed = 20 * 60 - remaining
                    course.save(s)
                }
            } else {
                timer?.invalidate()
                phase = .finished
                complete()
            }
        }
    }

    private func complete() {
        guard var s = course.session else { return }
        s.lectureDone = true
        s.status = .finished
        s.greetedInUniform = true
        course.save(s)
    }

    private func image(for id: String) -> UIImage? {
        guard let s = course.session,
              let a = albums.asset(id: id, albumID: s.albumID),
              let key = try? CryptoManager.shared.albumKey(for: s.albumID),
              let d = try? CryptoManager.shared.open(
                  Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key
              ) else { return nil }
        return UIImage(data: d)
    }

    private func videoItem(for id: String) -> AVPlayerItem? {
        guard let s = course.session,
              let a = albums.asset(id: id, albumID: s.albumID) else { return nil }
        return EncryptedResourceLoader.playerItem(for: a)
    }
}

struct LecturePrepView: View {
    let title: String
    let detail: String
    let button: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "person.and.background.dotted").font(.system(size: 70)).foregroundColor(Theme.accent)
            Text(title).font(.title.bold()).foregroundColor(Theme.text)
            Text(detail).font(.subheadline).foregroundColor(Theme.text2)
                .multilineTextAlignment(.center).padding(.horizontal, 30)
            Button(action: action) { Text(button).primaryButton() }.padding(.horizontal, 30)
            Spacer()
        }
    }
}

/// Read-only rendering of one slide element during lecture.
struct LectureElementView: View {
    let element: SlideElement
    let assets: [MediaAsset]
    let parentSize: CGSize
    let albums: AlbumManager

    private var w: CGFloat { element.w * parentSize.width }
    private var h: CGFloat { element.h * parentSize.height }

    var body: some View {
        ZStack {
            switch element.kind {
            case .text:
                Text(element.text)
                    .font(.system(size: max(10, element.fontSize * min(1, w / 320))))
                    .fontWeight(element.bold ? .bold : .regular)
                    .foregroundColor(Color(uiColor: UIColor(hex: element.colorHex)))
                    .multilineTextAlignment(element.align == 0 ? .leading : (element.align == 1 ? .center : .trailing))
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: element.align == 0 ? .topLeading : (element.align == 1 ? .top : .topTrailing))
            case .image:
                if let id = element.assetID, let img = image(for: id) {
                    Image(uiImage: img).resizable().scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            case .video:
                if let id = element.assetID, let item = playerItem(for: id) {
                    VideoPlayer(player: AVPlayer(playerItem: item))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(width: w, height: h)
    }

    private func image(for id: String) -> UIImage? {
        guard let a = assets.first(where: { $0.id == id }),
              let key = try? CryptoManager.shared.albumKey(for: a.albumID),
              let d = try? CryptoManager.shared.open(
                  Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key
              ) else { return nil }
        return UIImage(data: d)
    }

    private func playerItem(for id: String) -> AVPlayerItem? {
        guard let a = assets.first(where: { $0.id == id }) else { return nil }
        return EncryptedResourceLoader.playerItem(for: a)
    }
}
