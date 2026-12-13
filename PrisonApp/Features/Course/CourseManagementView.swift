import SwiftUI
import Photos

/// Course management — built on the exact prison management pattern:
/// the album list is the main, largest view. Reporting is a separate page
/// opened from the top-right pencil; documents from the top-right doc icon.
struct CourseManagementView: View {
    let onExit: () -> Void
    @EnvironmentObject var albums: AlbumManager
    @EnvironmentObject var sync: NetworkSync
    @StateObject private var course = CourseManager.shared

    @State private var search = ""
    @State private var showReport = false
    @State private var showDocs = false
    @State private var status = ""

    private var filtered: [ExamAlbum] {
        albums.albums.filter { $0.owner == .course }
            .filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    HStack {
                        Text("管理端").font(.largeTitle.bold()).foregroundColor(Theme.text)
                        Spacer()
                        HStack(spacing: 14) {
                            Button { showReport = true } label: {
                                Image(systemName: "square.and.pencil").font(.title2).foregroundColor(Theme.accent)
                            }.accessibilityLabel("撰写报告")
                            Button { showDocs = true } label: {
                                Image(systemName: "doc.text.magnifyingglass").font(.title2).foregroundColor(Theme.accent)
                            }.accessibilityLabel("教学文档")
                        }
                    }
                    .padding(.horizontal, 20).padding(.top, 12)

                    HStack {
                        Image(systemName: "magnifyingglass").foregroundColor(Theme.text2)
                        TextField("搜索相册", text: $search)
                            .foregroundColor(Theme.text).textFieldStyle(.plain)
                    }
                    .padding(12).background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 20).padding(.top, 8)

                    List {
                        ForEach(filtered) { album in
                            NavigationLink(value: album.id) { CourseAlbumRow(album: album) }
                                .listRowBackground(Theme.surface)
                        }
                        .onDelete { idx in
                            let targets = idx.map { filtered[$0] }
                            for a in targets { albums.deleteAlbum(id: a.id) }
                        }
                    }
                    .listStyle(.plain).scrollContentBackground(.hidden)

                    if !status.isEmpty {
                        Text(status).font(.caption).foregroundColor(Theme.accent).padding(.top, 4)
                    }
                    Button { sync.syncQuietly() } label: {
                        Label(sync.isSyncing ? "同步中" : "备份到笔记本", systemImage: "icloud.and.arrow.up")
                            .font(.subheadline).foregroundColor(Theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Theme.surface2).clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.horizontal, 20).padding(.bottom, 8)
                }
            }
            .navigationTitle("教学管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("完成") { onExit() } } }
            .navigationDestination(for: String.self) { id in
                if let album = albums.albums.first(where: { $0.id == id }), album.owner == .course {
                    CourseAlbumDetailView(album: album)
                }
            }
            .fullScreenCover(isPresented: $showReport) { CourseReportPage() }
            .fullScreenCover(isPresented: $showDocs) { CourseDocumentsEditorView() }
            .onAppear { _ = course.ensureSession() }
        }
    }
}

/// Album row identical in spirit to the prison management album row.
struct CourseAlbumRow: View {
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    var body: some View {
        let count = albums.assets(in: album.id).count
        HStack(spacing: 14) {
            Image(systemName: count == 0 ? "folder" : "folder.fill")
                .font(.title2).foregroundColor(Theme.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(album.name).font(.subheadline.bold()).foregroundColor(Theme.text)
                Text("\(count) 个影像 · \(album.startTime.formatted())")
                    .font(.caption).foregroundColor(Theme.text2)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundColor(Theme.text2)
        }
        .padding(.vertical, 6)
    }
}

/// Album detail: grouped thumbnails, tappable to view, like prison album view.
struct CourseAlbumDetailView: View {
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    @State private var selectedKind: MediaKind? = nil
    @State private var preview: MediaAsset?

    private var allAssets: [MediaAsset] { albums.assets(in: album.id) }
    private var filtered: [MediaAsset] {
        guard let k = selectedKind else { return allAssets }
        return allAssets.filter { $0.kind == k }
    }
    private var grouped: [(key: String, assets: [MediaAsset])] {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"
        var out: [(String, [MediaAsset])] = []
        for a in filtered {
            let key = f.string(from: a.createdAt)
            if let i = out.firstIndex(where: { $0.0 == key }) { out[i].1.append(a) }
            else { out.append((key, [a])) }
        }
        return out.map { (key: $0.0, assets: $0.1) }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(album.name).font(.title2.bold()).foregroundColor(Theme.text)
                    Text("开始时间：\(album.startTime.formatted()) · 共 \(allAssets.count) 项")
                        .font(.caption).foregroundColor(Theme.text2)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            FilterChip(title: "全部", active: selectedKind == nil) { selectedKind = nil }
                            ForEach([MediaKind.photo, .video, .reportLong, .reportShort], id: \.self) { k in
                                FilterChip(title: kindName(k), active: selectedKind == k) { selectedKind = k }
                            }
                        }
                    }
                    ForEach(grouped, id: \.key) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group.key).font(.headline).foregroundColor(Theme.accent)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                                ForEach(group.assets) { a in
                                    Button { preview = a } label: { CourseThumb(asset: a) }
                                }
                            }
                        }
                    }
                    if allAssets.isEmpty {
                        Text("本轮暂无影像，请在备课区拍摄。").font(.caption).foregroundColor(Theme.text2)
                            .padding().cardBackground()
                    }
                }
                .padding(20)
            }
        }
        .sheet(item: $preview) { a in CourseAssetPreview(asset: a) }
    }
}

private func kindName(_ k: MediaKind) -> String {
    switch k {
    case .photo: return "照片"
    case .video: return "视频"
    case .signature: return "签名"
    case .reportLong: return "长图"
    case .reportShort: return "报告页"
    }
}

/// Independent report page: progress checklist + reflection + long image.
struct CourseReportPage: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared
    @State private var status = ""

    private var s: CourseSession? { course.session }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("撰写报告").font(.title2.bold()).foregroundColor(Theme.text)
                        VStack(alignment: .leading, spacing: 8) {
                            StatusRow(title: "自我介绍页", ok: s?.introDone == true)
                            StatusRow(title: "45 分钟备课", ok: s?.prepDone == true)
                            StatusRow(title: "5 分钟个人展示", ok: s?.presentationDone == true)
                            StatusRow(title: "20 分钟授课", ok: s?.lectureDone == true)
                            StatusRow(title: "教学反思", ok: (s?.reflections.count ?? 0) > 0)
                            StatusRow(title: "教学长图", ok: s?.longImageID != nil)
                        }.padding().cardBackground()

                        Text("教学反思").font(.headline).foregroundColor(Theme.text)
                        ForEach(course.documents.reflectionPrompts, id: \.self) { p in
                            Text("· \(p)").font(.caption).foregroundColor(Theme.text2)
                        }
                        ReflectionEditor()

                        Divider().background(Theme.surface2)
                        Text("教学长图").font(.headline).foregroundColor(Theme.text)
                        Text("包含：教学反思 + 个人展示页 + 全部课件页。")
                            .font(.caption).foregroundColor(Theme.text2)
                        Button { generateLong() } label: { Label("生成教学长图", systemImage: "photo.stack.fill").primaryButton() }
                        if let longID = s?.longImageID {
                            Button { exportLong(longID) } label: {
                                Label("导出长图到相册", systemImage: "square.and.arrow.down").foregroundColor(Theme.accent)
                            }
                        }
                        if !status.isEmpty { Text(status).font(.caption).foregroundColor(Theme.accent) }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("撰写报告")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { dismiss() } } }
        }
    }

    private func generateLong() {
        guard let s = s else { return }
        do {
            let id = try CourseReportRenderer.shared.render(session: s, docs: course.documents)
            var u = s; u.longImageID = id; course.save(u)
            status = "教学长图已生成"
        } catch { status = "生成失败：\(error.localizedDescription)" }
    }

    private func exportLong(_ id: String) {
        guard let s = s,
              let key = try? CryptoManager.shared.albumKey(for: s.albumID),
              let a = albums.asset(id: id, albumID: s.albumID),
              let d = try? CryptoManager.shared.open(Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key),
              let img = UIImage(data: d) else { status = "长图解密失败"; return }
        PHPhotoLibrary.requestAuthorization { st in
            DispatchQueue.main.async {
                if st == .authorized || st == .limited {
                    UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil); status = "已导出到相册"
                } else { status = "相册权限未授权" }
            }
        }
    }
}

struct ReflectionEditor: View {
    @StateObject private var course = CourseManager.shared
    @State private var strengths = ""
    @State private var improvements = ""
    @State private var notes = ""
    @State private var saved = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("教学亮点").font(.caption).foregroundColor(Theme.text2)
            TextEditor(text: $strengths).frame(height: 90).colorScheme(.dark)
                .foregroundColor(Theme.text).padding(8).background(Theme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("改进方向").font(.caption).foregroundColor(Theme.text2)
            TextEditor(text: $improvements).frame(height: 90).colorScheme(.dark)
                .foregroundColor(Theme.text).padding(8).background(Theme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("补充说明").font(.caption).foregroundColor(Theme.text2)
            TextEditor(text: $notes).frame(height: 70).colorScheme(.dark)
                .foregroundColor(Theme.text).padding(8).background(Theme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Button { save() } label: { Text(saved ? "已保存" : "保存反思").primaryButton() }
        }
        .onAppear {
            if let last = course.session?.reflections.last {
                strengths = last.strengths; improvements = last.improvements; notes = last.notes
            }
        }
    }

    private func save() {
        guard var s = course.session else { return }
        if s.reflections.isEmpty { s.reflections.append(CourseSession.Reflection()) }
        s.reflections[s.reflections.count - 1].strengths = strengths
        s.reflections[s.reflections.count - 1].improvements = improvements
        s.reflections[s.reflections.count - 1].notes = notes
        course.save(s); saved = true
    }
}

struct CourseExportSheet: View {
    let image: UIImage
    let done: () -> Void
    var body: some View {
        NavigationStack {
            ZStack { Theme.bg.ignoresSafeArea(); ScrollView { Image(uiImage: image).resizable().scaledToFit() } }
            .navigationTitle("导出长图")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { done() } } }
        }
    }
}

struct StatusRow: View {
    let title: String
    let ok: Bool
    var body: some View {
        HStack {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle")
                .foregroundColor(ok ? Theme.success : Theme.text2)
            Text(title).foregroundColor(Theme.text)
            Spacer()
        }
    }
}
