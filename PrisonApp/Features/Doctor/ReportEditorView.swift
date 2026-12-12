import SwiftUI

struct ReportEditorView: View {
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    @State private var entries: [ReportEntry] = []
    @State private var summary = ""
    @State private var author = "医生"
    @State private var generating = false
    @State private var framePickerFor: String?
    @State private var showFramePicker = false

    private var sessions: [ExamSession] { albums.sessions(in: album.id) }
    private var allAssets: [MediaAsset] { albums.assets(in: album.id) }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("撰写体检报告").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("已按配置生成报告模板，灰色条目为本次未勾选项目，可直接填写。")
                        .font(.caption).foregroundColor(Theme.text2)
                    FormField(title: "报告医师", text: $author)
                    FormField(title: "总体结论（选填）", text: $summary)

                    if entries.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 40)).foregroundColor(Theme.text2)
                            Text("暂无可用检查项目模板")
                                .font(.subheadline).foregroundColor(Theme.text)
                            Text("请在配置里启用至少一项检查项目后重试。")
                                .font(.caption).foregroundColor(Theme.text2)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(24).cardBackground()
                    }

                    ForEach(entries.indices, id: \.self) { i in
                        EntryEditor(
                            entry: $entries[i],
                            availableAssets: allAssets,
                            onPickFrame: { framePickerFor = entries[i].id; showFramePicker = true }
                        )
                    }

                    Button {
                        generate()
                    } label: {
                        Label(generating ? "生成中…" : "生成报告长图与短图", systemImage: "photo.on.rectangle.angled")
                            .primaryButton(disabled: generating)
                    }
                    .disabled(generating)
                    .padding(.bottom, 30)
                }
                .padding(20)
            }
        }
        .navigationTitle("报告编辑")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showFramePicker) {
            FramePickerView(assets: allAssets) { aid in
                if let eid = framePickerFor, let i = entries.firstIndex(where: { $0.id == eid }) {
                    entries[i].frameAssetIDs.append(aid)
                }
            }
        }
        .onAppear { setupEntries() }
        .onReceive(NotificationCenter.default.publisher(for: .configChanged)) { _ in
            entries = []
            setupEntries()
        }
    }

    private func setupEntries() {
        guard entries.isEmpty else { return }
        let selected = sessions.flatMap { $0.selectedItemIDs }
        // Always render a full template from every enabled config item, even
        // when the exam has no recorded selections/media yet. The doctor can
        // type into any row; sessions merely pre-fill which items were chosen.
        let enabled = albums.config.items.filter { $0.isEnabled }
        let configured = enabled.isEmpty ? albums.config.items : enabled
        // Final fallback: if the stored config has no items at all (empty
        // write-back or first launch), use the built-in protocol so the page
        // is never a blank dark screen.
        let source = configured.isEmpty ? SystemConfig.default.items : configured
        entries = source.map { item in
            let frames = allAssets.filter { $0.checkItemID == item.id && $0.kind == .photo }.prefix(3).map { $0.id }
            return ReportEntry(id: UUID().uuidString, checkItemID: item.id, itemName: item.name,
                               findings: "", recommendation: "", frameAssetIDs: Array(frames),
                               wasSelected: selected.contains(item.id))
        }
        // Auto-attach identity frames: face photo + dressed + verification frames.
        guard let s = sessions.first, let info = s.personalInfo else { return }
        var summaryText = "个人信息：\(info.fullName)，\(info.gender)，证件 \(info.idNumber)\n"
        summaryText += "身高 \(info.height)cm，体重 \(info.weight)kg\n"
        if let a = info.facePhotoID { summaryText += "附正脸照与真人核验影像用于身份对比。\n" }
        summary = summaryText
    }

    private func generate() {
        generating = true
        guard let s = sessions.first else { generating = false; return }
        let report = ExamReport(
            id: UUID().uuidString, albumID: album.id, sessionID: s.id,
            createdAt: Date(), author: author, summary: summary,
            entries: entries, longImageID: nil, shortImageIDs: []
        )
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let rendered = try ReportRenderer.shared.render(report: report, session: s, albumID: album.id)
                DispatchQueue.main.async {
                    albums.addReport(rendered)
                    var u = s; u.doctorConfirmed = true; u.status = .completed
                    albums.updateSession(u)
                    generating = false
                    NetworkSync.shared.syncQuietly()
                }
            } catch {
                DispatchQueue.main.async { generating = false }
            }
        }
    }
}


struct EntryEditor: View {
    @Binding var entry: ReportEntry
    let availableAssets: [MediaAsset]
    let onPickFrame: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(entry.itemName).font(.headline)
                    .foregroundColor(entry.wasSelected ? Theme.accent : Theme.text2)
                if !entry.wasSelected {
                    Text("本次未勾选").font(.caption2).foregroundColor(Theme.text2)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Theme.surface2).clipShape(Capsule())
                }
            }
            Text("检查情况").font(.caption).foregroundColor(Theme.text2)
            TextEditor(text: $entry.findings)
                .frame(minHeight: 70).colorScheme(.dark)
                .foregroundColor(Theme.text)
                .padding(8).background(Theme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("处理建议").font(.caption).foregroundColor(Theme.text2)
            TextEditor(text: $entry.recommendation)
                .frame(minHeight: 70).colorScheme(.dark)
                .foregroundColor(Theme.text)
                .padding(8).background(Theme.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Button(action: onPickFrame) {
                Label("选取报告配图（\(entry.frameAssetIDs.count) 帧）", systemImage: "plus.circle")
                    .font(.subheadline).foregroundColor(Theme.accent)
            }
        }
        .padding(14).cardBackground()
    }
}

struct FramePickerView: View {
    @Environment(\.dismiss) private var dismiss
    let assets: [MediaAsset]
    let onPick: (String) -> Void
    private var grid: [GridItem] { [GridItem(.adaptive(minimum: 100), spacing: 8)] }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    LazyVGrid(columns: grid, spacing: 8) {
                        ForEach(assets.filter { $0.kind != .reportLong && $0.kind != .reportShort }) { a in
                            Button { onPick(a.id) } label: {
                                if let d = try? StorageManager.shared.temporaryPlainThumb(for: a),
                                   let img = UIImage(data: d) {
                                    Image(uiImage: img).resizable().scaledToFill().frame(width: 100, height: 100)
                                        .clipped().clipShape(RoundedRectangle(cornerRadius: 8))
                                } else {
                                    Rectangle().fill(Theme.surface2).frame(width: 100, height: 100)
                                        .overlay(Image(systemName: "photo").foregroundColor(Theme.text2))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                    }.padding(12)
                }
            }
            .navigationTitle("选择配图帧")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { Button("完成") { dismiss() } }
            }
        }
    }
}
