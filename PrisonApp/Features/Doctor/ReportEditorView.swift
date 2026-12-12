import SwiftUI

struct ReportEditorView: View {
    @EnvironmentObject var albums: AlbumManager
    let album: ExamAlbum
    @State private var entries: [ReportEntry] = []
    @State private var summary = ""
    @State private var author = "管理员"
    @State private var subject: PersonalInfo?
    @State private var generating = false
    @State private var framePickerFor: String?
    @State private var showFramePicker = false
    @State private var verificationIDs: [String] = []
    @State private var showVerificationPicker = false
    @State private var showVerificationShoot = false

    private var sessions: [ExamSession] { albums.sessions(in: album.id) }
    private var allAssets: [MediaAsset] { albums.assets(in: album.id) }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("撰写入监证明").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("已按配置生成报告模板，灰色条目为本次未勾选项目，可直接填写。")
                        .font(.caption).foregroundColor(Theme.text2)
                    Text("入监人信息（管理员可核对修订，将打印在报告表头）")
                        .font(.headline).foregroundColor(Theme.text)
                    if let subject {
                        FormField(title: "姓名", text: Binding(get: { subject.fullName }, set: { self.subject?.fullName = $0 }))
                        FormField(title: "性别", text: Binding(get: { subject.gender }, set: { self.subject?.gender = $0 }))
                        DatePicker("出生日期", selection: Binding(
                            get: { self.subject?.birthDate ?? Date() },
                            set: { self.subject?.birthDate = $0 }
                        ), displayedComponents: .date).colorScheme(.dark)
                        FormField(title: "证件号码", text: Binding(get: { subject.idNumber }, set: { self.subject?.idNumber = $0 }))
                        FormField(title: "联系电话", text: Binding(get: { subject.phone }, set: { self.subject?.phone = $0 }))
                        FormField(title: "身高(cm)", text: Binding(get: { subject.height }, set: { self.subject?.height = $0 }))
                        FormField(title: "体重(kg)", text: Binding(get: { subject.weight }, set: { self.subject?.weight = $0 }))
                        FormField(title: "过敏史", text: Binding(get: { subject.allergies }, set: { self.subject?.allergies = $0 }))
                        FormField(title: "备注", text: Binding(get: { subject.notes }, set: { self.subject?.notes = $0 }))
                    } else {
                        Text("入监人尚未填写个人信息，可直接新增").font(.caption).foregroundColor(Theme.text2)
                        Button("新增入监人信息") {
                            subject = PersonalInfo(fullName: "", gender: "", birthDate: Date(),
                                                   idNumber: "", phone: "", height: "", weight: "",
                                                   allergies: "", notes: "")
                        }.foregroundColor(Theme.accent)
                    }

                    Text("核验影像（管理员可增删，打印在报告表头）")
                        .font(.headline).foregroundColor(Theme.text)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(verificationIDs, id: \.self) { aid in
                                ZStack(alignment: .topTrailing) {
                                    if let a = allAssets.first(where: { $0.id == aid }),
                                       let key = try? CryptoManager.shared.albumKey(for: album.id),
                                       let data = try? CryptoManager.shared.open(
                                           Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)),
                                           using: key),
                                       let img = UIImage(data: data) {
                                        Image(uiImage: img).resizable().scaledToFill()
                                            .frame(width: 96, height: 120).clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    } else {
                                        Rectangle().fill(Theme.surface2)
                                            .frame(width: 96, height: 120)
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    Button { verificationIDs.removeAll { $0 == aid } } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundColor(.red).background(Color.white.clipShape(Circle()))
                                    }.offset(x: 5, y: -5)
                                }
                            }
                            Button { showVerificationPicker = true } label: {
                                VStack {
                                    Image(systemName: "photo.on.rectangle.angled").font(.title2)
                                    Text("从已有影像选").font(.caption2)
                                }.foregroundColor(Theme.accent)
                                .frame(width: 96, height: 120).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            Button { showVerificationShoot = true } label: {
                                VStack {
                                    Image(systemName: "camera.fill").font(.title2)
                                    Text("现场拍摄").font(.caption2)
                                }.foregroundColor(Theme.accent)
                                .frame(width: 96, height: 120).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }.padding(.vertical, 4)
                    }

                    Text("报告正文").font(.headline).foregroundColor(Theme.text)
                    FormField(title: "报告医师", text: $author)
                    FormField(title: "总体结论（选填）", text: $summary)

                    if entries.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 40)).foregroundColor(Theme.text2)
                            Text("暂无可用核验项目模板")
                                .font(.subheadline).foregroundColor(Theme.text)
                            Text("请在配置里启用至少一项核验项目后重试。")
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
        .sheet(isPresented: $showVerificationPicker) {
            FramePickerView(assets: allAssets.filter { $0.kind == .photo }) { aid in
                if !verificationIDs.contains(aid) { verificationIDs.append(aid) }
            }
        }
        .sheet(isPresented: $showVerificationShoot) {
            PhotoCaptureView(albumID: album.id) { asset in
                albums.commitAsset(asset)
                verificationIDs.append(asset.id)
            }
        }
        .onAppear {
            setupEntries()
            if subject == nil { subject = sessions.first?.personalInfo }
            if verificationIDs.isEmpty {
                verificationIDs = allAssets.filter { $0.kind == .photo && $0.checkItemID != nil }
                    .prefix(4).map { $0.id }
            }
        }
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
            entries: entries, longImageID: nil, shortImageIDs: [],
            subjectInfo: subject, verificationPhotoIDs: verificationIDs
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
