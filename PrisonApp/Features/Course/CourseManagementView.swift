import SwiftUI
import Photos

/// Course management: documents, timestamped album groups, reflections,
/// long-image generation and export to Photos. Mirrors prison management.
struct CourseManagementView: View {
    let onExit: () -> Void
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared

    @State private var tab: Tab = .record
    @State private var showDocs = false
    @State private var showReset = false
    @State private var status = ""
    @State private var showExport = false
    @State private var exportImage: UIImage?
    @State private var preview: MediaAsset?

    enum Tab: String { case record, report, docs }

    private var s: CourseSession? { course.session }
    private var assets: [MediaAsset] {
        guard let s else { return [] }
        return albums.assets(in: s.albumID).sorted { $0.createdAt > $1.createdAt }
    }
    private var grouped: [(String, [MediaAsset])] {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"
        var out: [(String, [MediaAsset])] = []
        for a in assets {
            let key = f.string(from: a.createdAt)
            if let i = out.firstIndex(where: { $0.0 == key }) { out[i].1.append(a) }
            else { out.append((key, [a])) }
        }
        return out
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    Picker("管理", selection: $tab) {
                        Text("授课记录").tag(Tab.record)
                        Text("撰写报告").tag(Tab.report)
                        Text("文档").tag(Tab.docs)
                    }.pickerStyle(.segmented).padding()

                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            Text("性教育公开课 · 管理区").font(.title2.bold()).foregroundColor(Theme.text)
                            VStack(alignment: .leading, spacing: 8) {
                                StatusRow(title: "自我介绍页", ok: s?.introDone == true)
                                StatusRow(title: "45 分钟备课", ok: s?.prepDone == true)
                                StatusRow(title: "5 分钟个人展示", ok: s?.presentationDone == true)
                                StatusRow(title: "20 分钟授课", ok: s?.lectureDone == true)
                                StatusRow(title: "教学反思", ok: (s?.reflections.count ?? 0) > 0)
                                StatusRow(title: "教学长图", ok: s?.longImageID != nil)
                            }.padding().cardBackground()

                            if tab == .record { recordSection }
                            if tab == .report { reportSection }
                            if tab == .docs { docsSection }

                            if !status.isEmpty {
                                Text(status).font(.caption).foregroundColor(Theme.accent)
                            }

                            Button { generateLong() } label: {
                                Label("生成教学长图（反思 + 展示页 + 全部课件）", systemImage: "photo.stack.fill").primaryButton()
                            }
                            if let longID = s?.longImageID {
                                Button { exportLong(longID) } label: {
                                    Label("导出长图到相册", systemImage: "square.and.arrow.down").foregroundColor(Theme.accent)
                                }
                            }
                            Button(role: .destructive) { showReset = true } label: {
                                Label("重置本轮", systemImage: "trash").foregroundColor(Theme.danger)
                            }
                        }
                        .padding(20)
                    }
                }
            }
            .navigationTitle("教学管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("完成") { onExit() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showDocs = true } label: { Image(systemName: "doc.text") }
                }
            }
            .fullScreenCover(isPresented: $showDocs) { CourseDocumentsEditorView() }
            .sheet(item: $preview) { a in CourseAssetPreview(asset: a) }
            .sheet(isPresented: $showExport) {
                if let img = exportImage { CourseExportSheet(image: img) { showExport = false } }
            }
            .alert("确认重置", isPresented: $showReset) {
                Button("取消", role: .cancel) {}
                Button("重置", role: .destructive) {
                    if let s { albums.deleteAlbum(id: s.albumID) }
                    course.reset()
                }
            } message: { Text("将销毁本轮全部加密影像、课件与进度，不可撤销。") }
        }
    }

    private var recordSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("授课记录 · 按轮次相册").font(.headline).foregroundColor(Theme.text)
            Text("每一轮授课的影像独立成册，点开可查看。").font(.caption).foregroundColor(Theme.text2)
            ForEach(grouped, id: \.0) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Text("轮次 \(group.0)").font(.subheadline.bold()).foregroundColor(Theme.accent)
                    ForEach(group.1) { a in
                        Button { preview = a } label: {
                            HStack {
                                Image(systemName: a.kind == .video ? "video.fill" : "photo.fill").foregroundColor(Theme.accent2)
                                Text(a.caption ?? a.checkItemID ?? a.kind.rawValue)
                                    .font(.caption).foregroundColor(Theme.text)
                                Spacer()
                                Image(systemName: "chevron.right").foregroundColor(Theme.text2)
                            }
                        }
                    }
                }
                .padding(12).background(Theme.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private var reportSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("撰写教学反思报告").font(.headline).foregroundColor(Theme.text)
            ForEach(course.documents.reflectionPrompts, id: \.self) { p in
                Text("· \(p)").font(.caption).foregroundColor(Theme.text2)
            }
            ReflectionEditor()
        }
    }

    private var docsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("教学文档").font(.headline).foregroundColor(Theme.text)
            Text("课题：\(course.documents.topic)").font(.subheadline).foregroundColor(Theme.text)
            Text("教学目标：\(course.documents.teachingGoal)").font(.caption).foregroundColor(Theme.text2)
            ForEach(course.documents.lectureNotes, id: \.self) { n in
                Text("· \(n)").font(.caption).foregroundColor(Theme.text2)
            }
            Button("编辑全部文档") { showDocs = true }.foregroundColor(Theme.accent)
        }
        .padding().cardBackground()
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
              let d = try? CryptoManager.shared.open(
                  Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key
              ),
              let img = UIImage(data: d) else { status = "长图解密失败"; return }
        PHPhotoLibrary.requestAuthorization { st in
            DispatchQueue.main.async {
                if st == .authorized || st == .limited {
                    UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
                    status = "已导出到相册"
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
            Text("撰写本次教学反思").font(.headline).foregroundColor(Theme.text)
            Text("教学亮点").font(.caption).foregroundColor(Theme.text2)
            TextEditor(text: $strengths).frame(minHeight: 90).colorScheme(.dark)
                .foregroundColor(Theme.text).padding(8).background(Theme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("改进方向").font(.caption).foregroundColor(Theme.text2)
            TextEditor(text: $improvements).frame(minHeight: 90).colorScheme(.dark)
                .foregroundColor(Theme.text).padding(8).background(Theme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("补充说明").font(.caption).foregroundColor(Theme.text2)
            TextEditor(text: $notes).frame(minHeight: 70).colorScheme(.dark)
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
        course.save(s)
        saved = true
    }
}

struct CourseExportSheet: View {
    let image: UIImage
    let done: () -> Void
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView { Image(uiImage: image).resizable().scaledToFit() }
            }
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
