import SwiftUI

/// Management document editor: worldview, gods, subordinate deities, puzzles.
/// Saved docs sync to the laptop receiver which writes back to the source JSON.
struct CultDocumentsEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var cult = CultManager.shared
    @State private var draft: CultDocuments = CultDocuments.load(storage: StorageManager.shared)
    @State private var loaded = false
    @State private var newCreed = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                List {
                    Section("教义卷轴（参拜开场展示）") {
                        TextEditor(text: $draft.creed).frame(minHeight: 220)
                    }
                    Section("六大主神") {
                        ForEach(draft.gods.indices, id: \.self) { i in
                            VStack(alignment: .leading) {
                                TextField("尊名", text: $draft.gods[i].name)
                                TextField("拉丁名", text: $draft.gods[i].latin)
                                TextField("称号", text: $draft.gods[i].title)
                                TextEditor(text: $draft.gods[i].appetite).frame(minHeight: 70)
                            }
                        }
                    }
                    Section("次级神祇（各有参拜礼）") {
                        ForEach(draft.minorGods.indices, id: \.self) { i in
                            VStack(alignment: .leading) {
                                TextField("尊名", text: $draft.minorGods[i].name)
                                TextField("主管", text: $draft.minorGods[i].domain)
                                TextEditor(text: $draft.minorGods[i].rite).frame(minHeight: 60)
                            }
                        }
                    }
                    Section("试炼（题型绑定惩罚类型）") {
                        ForEach(draft.puzzles.indices, id: \.self) { i in
                            PuzzleEditorRow(puzzle: $draft.puzzles[i])
                        }
                    }
                }
                .scrollContentBackground(.hidden).colorScheme(.dark)
            }
            .navigationTitle("天体教文档")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") {
                        draft.version += 1
                        draft.updatedAt = Date()
                        cult.saveDocuments(draft)
                        NetworkSync.shared.syncQuietly()
                        dismiss()
                    }
                }
            }
            .onAppear { if !loaded { draft = cult.documents; loaded = true } }
        }
    }
}



/// Isolated so the compiler type-checks each binding separately.
private struct PuzzleEditorRow: View {
    @Binding var puzzle: CultPuzzle
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextEditor(text: $puzzle.prompt).frame(minHeight: 60)
            ForEach(puzzle.options.indices, id: \.self) { j in
                TextField("选项 \(j + 1)", text: $puzzle.options[j])
            }
            let upper = max(0, puzzle.options.count - 1)
            Stepper("正确项 \(puzzle.answer + 1)", value: $puzzle.answer, in: 0...upper)
            TextField("提示", text: $puzzle.hint)
            Picker("惩罚类型", selection: $puzzle.penalty) {
                ForEach(CultPenalty.allCases, id: \.self) { p in Text(p.title).tag(p) }
            }
        }
    }
}
