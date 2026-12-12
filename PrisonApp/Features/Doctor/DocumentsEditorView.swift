import SwiftUI

/// Management console for every prison document. All fields are editable and
/// saving writes back to the laptop receiver, which updates the source file.
struct DocumentsEditorView: View {
    @EnvironmentObject var albums: AlbumManager
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PrisonDocuments = .default
    @State private var loaded = false
    @State private var newRule = ""
    @State private var newPrompt = ""
    @State private var newField = ""
    @State private var stageKey = "intake"
    @State private var stageText = ""

    private let stageNames: [(String, String)] = [
        ("intake", "入监说明与脱衣"), ("prep", "准备与衣物拍摄"),
        ("nude", "裸体拍摄"), ("exam", "基础入监检查"),
        ("storage", "物品寄存"), ("defense", "答辩引导")
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                List {
                    Section("监规（逐条编辑，入监前宣读）") {
                        ForEach(draft.rules.indices, id: \.self) { i in
                            TextEditor(text: $draft.rules[i]).frame(minHeight: 80)
                        }
                        .onDelete { draft.rules.remove(atOffsets: $0) }
                        HStack {
                            TextField("新增一条监规", text: $newRule)
                            Button { if !newRule.isEmpty { draft.rules.append(newRule); newRule = "" } } label: {
                                Image(systemName: "plus.circle.fill").foregroundColor(Theme.accent)
                            }
                        }
                    }

                    Section("流程语音引导（按阶段编辑，每行一条）") {
                        Picker("阶段", selection: $stageKey) {
                            ForEach(stageNames, id: \.0) { Text($0.1).tag($0.0) }
                        }
                        TextEditor(text: bindingForStage(stageKey))
                            .frame(minHeight: 180)
                            .onChange(of: stageKey) { _, _ in }
                    }

                    Section("答辩引导口令（逐条播报，不需本人自由发言）") {
                        ForEach(draft.defensePrompts.indices, id: \.self) { i in
                            TextEditor(text: $draft.defensePrompts[i]).frame(minHeight: 50)
                        }
                        .onDelete { draft.defensePrompts.remove(atOffsets: $0) }
                        HStack {
                            TextField("新增答辩口令", text: $newPrompt)
                            Button { if !newPrompt.isEmpty { draft.defensePrompts.append(newPrompt); newPrompt = "" } } label: {
                                Image(systemName: "plus.circle.fill").foregroundColor(Theme.accent)
                            }
                        }
                    }

                    Section("物品寄存表单项") {
                        ForEach(draft.inventoryFields.indices, id: \.self) { i in
                            TextField("物品名称", text: $draft.inventoryFields[i])
                        }
                        .onDelete { draft.inventoryFields.remove(atOffsets: $0) }
                        HStack {
                            TextField("新增物品项", text: $newField)
                            Button { if !newField.isEmpty { draft.inventoryFields.append(newField); newField = "" } } label: {
                                Image(systemName: "plus.circle.fill").foregroundColor(Theme.accent)
                            }
                        }
                    }

                    Section("完成告知与证明文案") {
                        Text("完成告知").font(.caption).foregroundColor(Theme.text2)
                        TextEditor(text: $draft.completionNotice).frame(minHeight: 80)
                        Text("证明标题").font(.caption).foregroundColor(Theme.text2)
                        TextField("标题", text: $draft.certificateTitle)
                        Text("证明页脚").font(.caption).foregroundColor(Theme.text2)
                        TextEditor(text: $draft.certificateFooter).frame(minHeight: 60)
                    }
                }
                .scrollContentBackground(.hidden).colorScheme(.dark)
            }
            .navigationTitle("文档管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存并备份") {
                        draft.version += 1
                        draft.updatedAt = Date()
                        albums.saveDocuments(draft)
                        NetworkSync.shared.syncQuietly()
                        dismiss()
                    }
                }
            }
            .onAppear { if !loaded { draft = albums.documents; loaded = true } }
        }
    }

    private func bindingForStage(_ key: String) -> Binding<String> {
        Binding(
            get: { (draft.stages[key] ?? []).joined(separator: "\n") },
            set: { draft.stages[key] = $0.split(separator: "\n").map(String.init) }
        )
    }
}
