import SwiftUI

/// Management editor for all sex-education course documents.
struct CourseDocumentsEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var course = CourseManager.shared
    @State private var draft: CourseDocuments = .default
    @State private var loaded = false
    @State private var newNote = ""
    @State private var newRule = ""
    @State private var newPrompt = ""
    @State private var newReflection = ""
    @State private var guideKey = "presentation"
    @State private var newGuide = ""

    private let guideNames: [(String, String)] = [("presentation", "个人展示引导")]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                List {
                    Section("课题与教学目标") {
                        TextField("课题", text: $draft.topic)
                        TextEditor(text: $draft.teachingGoal).frame(minHeight: 90)
                    }
                    Section("授课提纲") {
                        ForEach(draft.lectureNotes.indices, id: \.self) { i in
                            TextEditor(text: $draft.lectureNotes[i]).frame(minHeight: 60)
                        }.onDelete { draft.lectureNotes.remove(atOffsets: $0) }
                        HStack {
                            TextField("新增提纲", text: $newNote)
                            Button { if !newNote.isEmpty { draft.lectureNotes.append(newNote); newNote = "" } } label: {
                                Image(systemName: "plus.circle.fill").foregroundColor(Theme.accent)
                            }
                        }
                    }
                    Section("流程语音引导") {
                        Picker("环节", selection: $guideKey) {
                            ForEach(guideNames, id: \.0) { Text($0.1).tag($0.0) }
                        }
                        let binding = Binding(
                            get: { (draft.presentationGuide).joined(separator: "\n") },
                            set: { draft.presentationGuide = $0.split(separator: "\n").map(String.init) }
                        )
                        TextEditor(text: binding).frame(minHeight: 120)
                    }
                    Section("课程规定") {
                        ForEach(draft.rules.indices, id: \.self) { i in
                            TextEditor(text: $draft.rules[i]).frame(minHeight: 60)
                        }.onDelete { draft.rules.remove(atOffsets: $0) }
                        HStack {
                            TextField("新增规定", text: $newRule)
                            Button { if !newRule.isEmpty { draft.rules.append(newRule); newRule = "" } } label: {
                                Image(systemName: "plus.circle.fill").foregroundColor(Theme.accent)
                            }
                        }
                    }
                    Section("教学反思提示") {
                        ForEach(draft.reflectionPrompts.indices, id: \.self) { i in
                            TextEditor(text: $draft.reflectionPrompts[i]).frame(minHeight: 50)
                        }.onDelete { draft.reflectionPrompts.remove(atOffsets: $0) }
                        HStack {
                            TextField("新增提示", text: $newReflection)
                            Button { if !newReflection.isEmpty { draft.reflectionPrompts.append(newReflection); newReflection = "" } } label: {
                                Image(systemName: "plus.circle.fill").foregroundColor(Theme.accent)
                            }
                        }
                    }
                    Section("长图文案") {
                        TextField("长图标题", text: $draft.certificateTitle)
                        TextField("页脚", text: $draft.certificateFooter)
                        TextField("完成告知", text: $draft.completionNotice)
                    }
                }
                .scrollContentBackground(.hidden).colorScheme(.dark)
            }
            .navigationTitle("教学文档")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") {
                        draft.version += 1
                        draft.updatedAt = Date()
                        course.saveDocuments(draft)
                        NetworkSync.shared.syncQuietly()
                        dismiss()
                    }
                }
            }
            .onAppear { if !loaded { draft = course.documents; loaded = true } }
        }
    }
}
