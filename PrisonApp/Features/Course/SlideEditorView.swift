import SwiftUI
import AVKit

/// PowerPoint-style slide editor: thumbnail rail, 16:9 canvas with movable /
/// resizable objects, formatting toolbar and inspector. Media comes only from
/// the course album (self-created); no external import.
struct SlideEditorView: View {
    let onBack: () -> Void
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared

    @State private var selectedPage = 0
    @State private var selectedElement: String?
    @State private var showMediaPicker = false
    @State private var pickerKind: SlideElement.Kind = .image

    private var slides: [CourseSlide] { course.session?.slides ?? [] }
    private var assets: [MediaAsset] {
        guard let s = course.session else { return [] }
        return albums.assets(in: s.albumID).filter { $0.checkItemID?.hasPrefix("course") == true }
    }
    private var current: CourseSlide? {
        guard selectedPage < slides.count else { return nil }
        return slides[selectedPage]
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                toolbar
                HStack(spacing: 0) {
                    thumbnailRail
                    Divider().background(Theme.surface2)
                    canvasArea
                    Divider().background(Theme.surface2)
                    inspector
                }
            }
        }
        .sheet(isPresented: $showMediaPicker) {
            CourseMediaPicker(assets: assets.filter { $0.kind == (pickerKind == .image ? .photo : .video) }) { id in
                addElement(kind: pickerKind, assetID: id)
            }
        }
        .onAppear { if slides.isEmpty { addPage() } }
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack(spacing: 12) {
            Button { onBack() } label: {
                HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("返回备课") }
                    .foregroundColor(Theme.accent)
            }
            Divider().frame(height: 22).background(Theme.surface2)
            Button { addText() } label: { Label("文本框", systemImage: "textbox") }
            Button { pickerKind = .image; showMediaPicker = true } label: { Label("图片", systemImage: "photo") }
            Button { pickerKind = .video; showMediaPicker = true } label: { Label("视频", systemImage: "video") }
            Divider().frame(height: 22).background(Theme.surface2)
            Menu {
                Button { duplicatePage() } label: { Label("复制当前页", systemImage: "doc.on.doc") }
                Button { movePage(-1) } label: { Label("上移一页", systemImage: "arrow.up") }
                Button { movePage(1) } label: { Label("下移一页", systemImage: "arrow.down") }
                Button(role: .destructive) { deletePage() } label: { Label("删除当前页", systemImage: "trash") }
            } label: { Image(systemName: "ellipsis.circle") }
            Spacer()
            Text("备课平台 · \(slides.count) 页").font(.caption).foregroundColor(Theme.text2)
            Button { addPage() } label: { Image(systemName: "plus.circle.fill").font(.title3) }
        }
        .foregroundColor(Theme.accent)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Theme.surface.opacity(0.7))
    }

    // MARK: - Slide thumbnails

    private var thumbnailRail: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(slides.indices, id: \.self) { i in
                    Button { selectedPage = i; selectedElement = nil } label: {
                        VStack(spacing: 4) {
                            SlideThumbnail(slide: slides[i], albums: albums)
                                .frame(width: 130, height: 74)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                                .overlay(RoundedRectangle(cornerRadius: 4)
                                    .stroke(selectedPage == i ? Theme.accent : Theme.surface2,
                                            lineWidth: selectedPage == i ? 2.5 : 1))
                            Text("\(i + 1)\(slides[i].isIntro ? " · 介绍" : "")")
                                .font(.caption2).foregroundColor(Theme.text2)
                        }
                    }
                }
            }.padding(10)
        }
        .frame(width: 152)
    }

    // MARK: - Canvas

    private var canvasArea: some View {
        GeometryReader { geo in
            ZStack {
                Color(white: 0.92)
                if let slide = current {
                    SlideCanvas(
                        slide: slide,
                        assets: assets,
                        selected: $selectedElement,
                        onChange: { updateSlide($0) }
                    )
                    .padding(20)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    // MARK: - Inspector

    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("属性").font(.headline).foregroundColor(Theme.text)
                if let slide = current {
                    HStack {
                        Text("背景").font(.caption).foregroundColor(Theme.text2)
                        ForEach(["#FFFFFF", "#F2F2F2", "#1A1A1A", "#2B3A67"], id: \.self) { c in
                            Button { var s = slide; s.backgroundHex = c; updateSlide(s) } label: {
                                Circle().fill(Color(uiColor: UIColor(hex: c))).frame(width: 22, height: 22)
                                    .overlay(Circle().stroke(Theme.text2, lineWidth: 1))
                            }
                        }
                    }
                }
                if let aid = selectedElement, let slide = current,
                   let el = slide.elements.first(where: { $0.id == aid }) {
                    elementInspector(el, slide: slide)
                } else {
                    Text("选中对象后编辑属性；拖动对象移动，拖右下角缩放。")
                        .font(.caption).foregroundColor(Theme.text2)
                }
            }
            .padding(14)
        }
        .frame(width: 248)
    }

    @ViewBuilder
    private func elementInspector(_ el: SlideElement, slide: CourseSlide) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(el.kind == .text ? "文本" : (el.kind == .image ? "图片" : "视频"))
                .font(.subheadline.bold()).foregroundColor(Theme.text)
            if el.kind == .text {
                TextEditor(text: Binding(get: { el.text }, set: { v in patch(el) { $0.text = v } }))
                    .frame(minHeight: 80).colorScheme(.dark)
                    .foregroundColor(Theme.text).padding(6).background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                HStack {
                    Button { patch(el) { $0.fontSize = max(12, $0.fontSize - 2) } } label: { Image(systemName: "minus") }
                    Text("\(Int(el.fontSize))pt").font(.caption).foregroundColor(Theme.text2)
                    Button { patch(el) { $0.fontSize = min(96, $0.fontSize + 2) } } label: { Image(systemName: "plus") }
                    Toggle("粗体", isOn: Binding(get: { el.bold }, set: { v in patch(el) { $0.bold = v } })).labelsHidden()
                }.foregroundColor(Theme.accent)
                HStack {
                    ForEach(["#1A1A1A", "#FFFFFF", "#C0392B", "#2980B9", "#27AE60"], id: \.self) { c in
                        Button { patch(el) { $0.colorHex = c } } label: {
                            Circle().fill(Color(uiColor: UIColor(hex: c))).frame(width: 20, height: 20)
                                .overlay(Circle().stroke(el.colorHex == c ? Theme.accent : Theme.text2, lineWidth: 1.5))
                        }
                    }
                }
                Picker("对齐", selection: Binding(get: { el.align }, set: { v in patch(el) { $0.align = v } })) {
                    Text("左").tag(0); Text("中").tag(1); Text("右").tag(2)
                }.pickerStyle(.segmented).colorScheme(.dark)
            }
            HStack {
                Button { patch(el) { $0.z += 1 } } label: { Label("上移层", systemImage: "square.stack.3d.up") }
                Button { patch(el) { $0.z = max(0, $0.z - 1) } } label: { Label("下移层", systemImage: "square.stack.3d.down") }
            }.font(.caption).foregroundColor(Theme.accent)
            Button(role: .destructive) {
                var s = slide; s.elements.removeAll { $0.id == el.id }; updateSlide(s); selectedElement = nil
            } label: { Label("删除对象", systemImage: "trash").font(.caption) }
        }
    }

    // MARK: - Helpers

    private func patch(_ el: SlideElement, _ block: (inout SlideElement) -> Void) {
        guard var s = current, let i = s.elements.firstIndex(where: { $0.id == el.id }) else { return }
        block(&s.elements[i]); updateSlide(s)
    }

    private func updateSlide(_ slide: CourseSlide) {
        guard var s = course.session, selectedPage < s.slides.count else { return }
        s.slides[selectedPage] = slide
        course.save(s)
    }

    private func addText() {
        guard var s = current else { return }
        var el = SlideElement(kind: .text); el.text = "在此编辑文字"; el.z = s.elements.count
        s.elements.append(el); updateSlide(s); selectedElement = el.id
    }

    private func addElement(kind: SlideElement.Kind, assetID: String) {
        guard var s = current else { return }
        var el = SlideElement(kind: kind); el.assetID = assetID
        el.w = 0.42; el.h = 0.42; el.z = s.elements.count
        s.elements.append(el); updateSlide(s); selectedElement = el.id
    }

    private func addPage() {
        guard var s = course.session else { return }
        s.slides.append(CourseSlide(id: UUID().uuidString))
        course.save(s); selectedPage = s.slides.count - 1; selectedElement = nil
    }

    private func duplicatePage() {
        guard var s = course.session, selectedPage < s.slides.count else { return }
        var copy = s.slides[selectedPage]; copy.id = UUID().uuidString; copy.isIntro = false
        copy.elements = copy.elements.map { e in var x = e; x.id = UUID().uuidString; return x }
        s.slides.insert(copy, at: selectedPage + 1); course.save(s); selectedPage += 1
    }

    private func deletePage() {
        guard var s = course.session, selectedPage < s.slides.count, !s.slides[selectedPage].isIntro else { return }
        s.slides.remove(at: selectedPage); selectedPage = max(0, selectedPage - 1)
        selectedElement = nil; course.save(s)
    }

    private func movePage(_ delta: Int) {
        guard var s = course.session else { return }
        let j = selectedPage + delta
        guard j >= 0, j < s.slides.count else { return }
        s.slides.swapAt(selectedPage, j); selectedPage = j; course.save(s)
    }
}

// MARK: - Canvas rendering

struct SlideThumbnail: View {
    let slide: CourseSlide
    let albums: AlbumManager
    private let w: CGFloat = 130
    private let h: CGFloat = 74
    private var allCourseAssets: [MediaAsset] {
        albums.albums.filter { $0.owner == .course }.flatMap { albums.assets(in: $0.id) }
    }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(uiColor: UIColor(hex: slide.backgroundHex.isEmpty ? "#FFFFFF" : slide.backgroundHex))
            if slide.elements.isEmpty {
                Text(slide.title.isEmpty ? "自我介绍" : slide.title)
                    .font(.system(size: 9)).foregroundColor(.black).padding(4)
            } else {
                ForEach(slide.elements.sorted { $0.z < $1.z }) { el in
                    thumbElement(el)
                }
            }
        }.clipped()
    }

    @ViewBuilder
    private func thumbElement(_ el: SlideElement) -> some View {
        let ew = w * el.w; let eh = h * el.h
        Group {
            switch el.kind {
            case .text:
                Text(el.text).font(.system(size: max(4, min(13, el.fontSize * 0.25))))
                    .fontWeight(el.bold ? .bold : .regular)
                    .foregroundColor(Color(uiColor: UIColor(hex: el.colorHex)))
                    .frame(width: ew, height: eh, alignment: el.align == 0 ? .topLeading : (el.align == 1 ? .top : .topTrailing))
            case .image, .video:
                if let id = el.assetID, let img = loadThumb(id) {
                    Image(uiImage: img).resizable().scaledToFit().frame(width: ew, height: eh)
                } else {
                    Rectangle().fill(Color.gray.opacity(0.3)).frame(width: ew, height: eh)
                }
            }
        }
        .position(x: w * el.x + ew / 2, y: h * el.y + eh / 2)
    }

    private func loadThumb(_ id: String) -> UIImage? {
        guard let a = allCourseAssets.first(where: { $0.id == id }),
              let key = try? CryptoManager.shared.albumKey(for: a.albumID),
              let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key) else { return nil }
        return UIImage(data: d)
    }
}

struct SlideCanvas: View {
    let slide: CourseSlide
    let assets: [MediaAsset]
    @Binding var selected: String?
    let onChange: (CourseSlide) -> Void

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Color(uiColor: UIColor(hex: slide.backgroundHex.isEmpty ? "#FFFFFF" : slide.backgroundHex))
                let canvas = CGSize(width: geo.size.width, height: geo.size.width * 9 / 16)
                ForEach(slide.elements.sorted { $0.z < $1.z }) { el in
                    SlideElementView(
                        element: el, assets: assets, parentSize: canvas,
                        selected: Binding(get: { selected == el.id }, set: { if $0 { selected = el.id } }),
                        onChange: { changed in
                            var s = slide
                            if let i = s.elements.firstIndex(where: { $0.id == changed.id }) { s.elements[i] = changed }
                            onChange(s)
                        }
                    )
                    .position(
                        x: el.x * canvas.width + el.w * canvas.width / 2,
                        y: el.y * canvas.height + el.h * canvas.height / 2
                    )
                }
            }
            .clipped()
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(width: geo.size.width, height: geo.size.width * 9 / 16)
        }
    }
}

struct SlideElementView: View {
    let element: SlideElement
    let assets: [MediaAsset]
    let parentSize: CGSize
    @Binding var selected: Bool
    let onChange: (SlideElement) -> Void

    private var w: CGFloat { element.w * parentSize.width }
    private var h: CGFloat { element.h * parentSize.height }

    var body: some View {
        ZStack(alignment: .topLeading) {
            elementContent
            if selected {
                Rectangle().stroke(Color.accentColor, lineWidth: 2)
                Circle().fill(Color.accentColor).frame(width: 12, height: 12)
                    .position(x: w, y: h)
                    .gesture(DragGesture().onChanged { g in
                        var e = element
                        e.w = max(0.08, min(1 - e.x, e.w + g.translation.width / max(1, parentSize.width)))
                        e.h = max(0.05, min(1 - e.y, e.h + g.translation.height / max(1, parentSize.height)))
                        onChange(e)
                    })
            }
        }
        .frame(width: w, height: h)
        .contentShape(Rectangle())
        .onTapGesture { selected = true }
        .gesture(DragGesture(minimumDistance: 4).onChanged { g in
            var e = element
            e.x = min(1 - e.w, max(0, e.x + g.translation.width / max(1, parentSize.width)))
            e.y = min(1 - e.h, max(0, e.y + g.translation.height / max(1, parentSize.height)))
            onChange(e)
        })
    }

    @ViewBuilder
    private var elementContent: some View {
        switch element.kind {
        case .text:
            Text(element.text)
                .font(.system(size: max(8, element.fontSize * min(1, w / 320))))
                .fontWeight(element.bold ? .bold : .regular)
                .foregroundColor(Color(uiColor: UIColor(hex: element.colorHex)))
                .multilineTextAlignment(element.align == 0 ? .leading : (element.align == 1 ? .center : .trailing))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: element.align == 0 ? .topLeading : (element.align == 1 ? .top : .topTrailing))
        case .image, .video:
            if let id = element.assetID, let a = assets.first(where: { $0.id == id }), let img = thumb(a) {
                Image(uiImage: img).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
                if element.kind == .video {
                    Image(systemName: "play.circle.fill").font(.title2).foregroundColor(.white.opacity(0.85))
                }
            } else {
                Rectangle().fill(Color.gray.opacity(0.25))
                Image(systemName: element.kind == .video ? "video" : "photo").foregroundColor(.gray)
            }
        }
    }

    private func thumb(_ a: MediaAsset) -> UIImage? {
        guard let key = try? CryptoManager.shared.albumKey(for: a.albumID),
              let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key) else { return nil }
        return UIImage(data: d)
    }
}

struct CourseMediaPicker: View {
    @Environment(\.dismiss) private var dismiss
    let assets: [MediaAsset]
    let onPick: (String) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                        ForEach(assets) { a in
                            Button { onPick(a.id); dismiss() } label: { CourseThumb(asset: a) }
                        }
                    }.padding()
                }
            }
            .navigationTitle("选择自建素材")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { dismiss() } } }
        }
    }
}
