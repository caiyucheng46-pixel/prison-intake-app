import SwiftUI
import AVKit

/// Simplified slide editor: each page supports text, images and video. All
/// media must come from the course album (self-created); no external import.
struct SlideEditorView: View {
    let onBack: () -> Void
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared
    @State private var selectedPage = 0
    @State private var showMediaPicker = false
    @State private var pickerKind: PickerKind?
    @State private var backFromTool = false

    enum PickerKind { case image, video }

    private var slides: [CourseSlide] { course.session?.slides ?? [] }
    private var assets: [MediaAsset] {
        guard let s = course.session else { return [] }
        return albums.assets(in: s.albumID).filter { $0.checkItemID?.hasPrefix("course") == true }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { onBack() } label: {
                        HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("返回备课") }
                            .foregroundColor(Theme.accent)
                    }
                    Spacer()
                    Text("备课平台").font(.headline).foregroundColor(Theme.text)
                    Spacer()
                    Button { addPage() } label: { Image(systemName: "plus.circle").foregroundColor(Theme.accent) }
                }.padding()

                if slides.isEmpty {
                    Spacer()
                    Text("尚无页面，点击右上角 + 添加").foregroundColor(Theme.text2)
                    Spacer()
                } else {
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(slides.indices, id: \.self) { i in
                                Button("第 \(i + 1) 页") {
                                    selectedPage = i
                                }
                                .foregroundColor(selectedPage == i ? Theme.accent : Theme.text2)
                                .padding(.horizontal, 8)
                            }
                        }
                    }.padding(.horizontal)

                    if selectedPage < slides.count {
                        PageEditor(
                            slide: binding(for: selectedPage),
                            isIntro: slides[selectedPage].isIntro,
                            assets: assets,
                            onPick: { kind in pickerKind = kind; showMediaPicker = true }
                        )
                    }
                }
            }
        }
        .sheet(isPresented: $showMediaPicker) {
            CourseMediaPicker(assets: assets.filter { a in
                pickerKind == .video ? a.kind == .video : a.kind == .photo
            }) { id in
                guard var s = course.session, selectedPage < s.slides.count else { return }
                if pickerKind == .video { s.slides[selectedPage].videoIDs.append(id) }
                else { s.slides[selectedPage].imageIDs.append(id) }
                course.save(s)
            }
        }
        .onAppear { if slides.isEmpty { addPage() } }
    }

    private func binding(for index: Int) -> Binding<CourseSlide> {
        Binding(
            get: { course.session?.slides[index] ?? CourseSlide(id: "x") },
            set: { v in
                guard var s = course.session, index < s.slides.count else { return }
                s.slides[index] = v
                course.save(s)
            }
        )
    }

    private func addPage() {
        guard var s = course.session else { return }
        s.slides.append(CourseSlide(id: UUID().uuidString))
        course.save(s)
        selectedPage = s.slides.count - 1
    }
}

struct PageEditor: View {
    @Binding var slide: CourseSlide
    let isIntro: Bool
    let assets: [MediaAsset]
    let onPick: (SlideEditorView.PickerKind) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(isIntro ? "自我介绍页（固定 · 不可删除）" : "页面 \(UUID().uuidString.prefix(4))")
                    .font(.caption).foregroundColor(Theme.text2)

                TextField("页面标题", text: $slide.title)
                    .textFieldStyle(.plain).foregroundColor(Theme.text)
                    .padding(12).background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                Text("文本").font(.caption).foregroundColor(Theme.text2)
                TextEditor(text: $slide.text)
                    .frame(minHeight: 120).colorScheme(.dark)
                    .foregroundColor(Theme.text)
                    .padding(8).background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                HStack {
                    Button { onPick(.image) } label: {
                        Label("插入图片", systemImage: "photo").foregroundColor(Theme.accent)
                    }
                    Button { onPick(.video) } label: {
                        Label("插入视频", systemImage: "video").foregroundColor(Theme.accent)
                    }
                }

                if !slide.imageIDs.isEmpty {
                    Text("图片 \(slide.imageIDs.count) 张").font(.caption).foregroundColor(Theme.text2)
                    ForEach(slide.imageIDs, id: \.self) { id in
                        HStack {
                            Text(id.prefix(12)).font(.caption2).foregroundColor(Theme.text2)
                            Spacer()
                            Button { slide.imageIDs.removeAll { $0 == id } } label: {
                                Image(systemName: "trash").foregroundColor(Theme.danger)
                            }
                        }
                    }
                }
                if !slide.videoIDs.isEmpty {
                    Text("视频 \(slide.videoIDs.count) 段").font(.caption).foregroundColor(Theme.text2)
                    ForEach(slide.videoIDs, id: \.self) { id in
                        HStack {
                            Text(id.prefix(12)).font(.caption2).foregroundColor(Theme.text2)
                            Spacer()
                            Button { slide.videoIDs.removeAll { $0 == id } } label: {
                                Image(systemName: "trash").foregroundColor(Theme.danger)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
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
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
