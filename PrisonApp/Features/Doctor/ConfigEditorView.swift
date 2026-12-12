import SwiftUI

struct ConfigEditorView: View {
    @EnvironmentObject var albums: AlbumManager
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SystemConfig = .default
    @State private var editingItem: CheckItem?
    @State private var endpoint: String = NetworkSync.shared.endpoint

    @State private var loaded = false
    @State private var voices: [(identifier: String, name: String, quality: String)] = []
    @State private var selectedVoice: String = "system"

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                List {
                    Section("核验项目（可新增、修改、启停）") {
                        ForEach(draft.items.indices, id: \.self) { i in
                            Button {
                                editingItem = draft.items[i]
                            } label: {
                                HStack {
                                    Image(systemName: draft.items[i].isEnabled ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(draft.items[i].isEnabled ? Theme.success : Theme.text2)
                                    VStack(alignment: .leading) {
                                        Text(draft.items[i].name).foregroundColor(Theme.text)
                                        Text("\(draft.items[i].steps.count) 步骤 · 约 \(draft.items[i].estimatedMinutes) 分钟")
                                            .font(.caption).foregroundColor(Theme.text2)
                                    }
                                }
                            }
                        }
                        .onDelete { draft.items.remove(atOffsets: $0) }
                        Button { addItem() } label: {
                            Label("新增核验项目", systemImage: "plus.circle.fill").foregroundColor(Theme.accent)
                        }
                    }
                    Section("系统检查员语言内容") {
                        TextEditor(text: $draft.privacyPolicy).frame(minHeight: 100)
                        TextEditor(text: $draft.complianceText).frame(minHeight: 100)
                    }
                    Section("语音包（全程引导与视频内字幕语音）") {
                        Picker("语音", selection: $selectedVoice) {
                            Text("系统默认中文").tag("system")
                            ForEach(voices, id: \.identifier) { v in
                                Text("\(v.name) · \(v.quality)").tag(v.identifier)
                            }
                        }
                        .onChange(of: selectedVoice) { _, new in
                            GuidanceManager.shared.setVoice(new == "system" ? nil : new)
                            GuidanceManager.shared.speak("当前语音已切换")
                        }
                        Text("增强/高品质语音需在系统设置 → 辅助功能 → 朗读内容 → 声音中下载。")
                            .font(.caption2).foregroundColor(Theme.text2)
                    }
                    Section("联网备份") {
                        TextField("笔记本接收端 URL", text: $endpoint)
                            .textFieldStyle(.plain).foregroundColor(Theme.text)
                        Button("保存端点") { NetworkSync.shared.endpoint = endpoint }
                    }
                }
                .scrollContentBackground(.hidden)
                .colorScheme(.dark)
            }
            .navigationTitle("{title}")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") {
                        draft.updatedAt = Date()
                        albums.saveConfig(draft)
                        NetworkSync.shared.syncQuietly()
                        dismiss()
                    }
                }
            }
            .sheet(item: $editingItem) { item in
                ItemEditorView(item: item) { updated in
                    if let i = draft.items.firstIndex(where: { $0.id == updated.id }) { draft.items[i] = updated }
                    editingItem = nil
                }
            }
            .onAppear {
                if !loaded { draft = albums.config; loaded = true }
                voices = GuidanceManager.shared.availableVoices()
                selectedVoice = GuidanceManager.shared.currentVoiceIdentifier() ?? "system"
            }
        }
    }

    private func addItem() {
        let item = CheckItem(
            id: UUID().uuidString, name: "新项目", category: "自定义", summary: "请填写检查说明",
            minVideoSeconds: 300, requiresNudity: true, socksPermitted: true,
            steps: [CheckStep(id: UUID().uuidString, title: "步骤1", instruction: "请按提示操作",
                              holdSeconds: 60, requiresPhoto: true, photoCount: 2)],
            isEnabled: true, sortIndex: draft.items.count
        )
        draft.items.append(item)
        editingItem = item
    }
}

struct ItemEditorView: View {
    @State var item: CheckItem
    let onSave: (CheckItem) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    FormField(title: "项目名称", text: $item.name)
                    FormField(title: "分类", text: $item.category)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("检查说明").font(.caption).foregroundColor(Theme.text2)
                        TextEditor(text: $item.summary).frame(minHeight: 80).colorScheme(.dark)
                            .padding(8).background(Theme.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    Toggle("启用该项目", isOn: $item.isEnabled).colorScheme(.dark)
                    Toggle("需要暴露", isOn: $item.requiresNudity).colorScheme(.dark)
                    Toggle("允许穿袜子", isOn: $item.socksPermitted).colorScheme(.dark)

                    ForEach(item.steps.indices, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("步骤 \(i + 1)").font(.headline).foregroundColor(Theme.accent)
                            FormField(title: "标题", text: $item.steps[i].title)
                            VStack(alignment: .leading, spacing: 6) {
                                Text("播报与视频字幕内容").font(.caption).foregroundColor(Theme.text2)
                                TextEditor(text: $item.steps[i].instruction).frame(minHeight: 70).colorScheme(.dark)
                                    .padding(8).background(Theme.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            HStack {
                                Text("时长(秒)").font(.caption).foregroundColor(Theme.text2)
                                TextField("秒", value: $item.steps[i].holdSeconds, format: .number)
                                    .textFieldStyle(.roundedBorder).keyboardType(.numberPad).frame(width: 80)
                                Spacer()
                                Toggle("拍照", isOn: $item.steps[i].requiresPhoto).colorScheme(.dark)
                            }
                        }
                        .padding(12).cardBackground()
                    }
                    Button { item.steps.append(CheckStep(id: UUID().uuidString, title: "新步骤",
                        instruction: "请按提示操作", holdSeconds: 60, requiresPhoto: true, photoCount: 2)) } label: {
                        Label("新增步骤", systemImage: "plus.circle").foregroundColor(Theme.accent)
                    }
                }
                .padding(20)
            }
            .background(Theme.bg)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("编辑项目")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") { onSave(item); dismiss() }
                }
                ToolbarItem(placement: .keyboard) {
                    Button("完成") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                        .foregroundColor(Theme.accent)
                }
            }
        }
    }
}
