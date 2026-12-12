import SwiftUI

/// Basic physical exam stage inside the intake flow: selection from enabled
/// config items, then the standard item-by-item guided capture engine.
struct IntakeExamView: View {
    @EnvironmentObject var albums: AlbumManager
    let sessionID: String
    let onDone: () -> Void

    @State private var selected: Set<String> = []
    @State private var started = false

    private var items: [CheckItem] { albums.config.items.filter { $0.isEnabled } }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if !started {
                VStack(spacing: 14) {
                    Text("基础入监检查").font(.title2.bold()).foregroundColor(Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("请选择本次入监检查项目，随后按语音引导逐项完成（自动拍摄）。")
                        .font(.caption).foregroundColor(Theme.text2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ScrollView {
                        VStack(spacing: 10) {
                            ForEach(items) { item in
                                Button {
                                    if selected.contains(item.id) { selected.remove(item.id) }
                                    else { selected.insert(item.id) }
                                } label: {
                                    HStack {
                                        Image(systemName: selected.contains(item.id) ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(selected.contains(item.id) ? Theme.accent : Theme.text2)
                                        VStack(alignment: .leading) {
                                            Text(item.name).foregroundColor(Theme.text)
                                            Text("\(item.steps.count) 步骤 · 约 \(item.estimatedMinutes) 分钟")
                                                .font(.caption).foregroundColor(Theme.text2)
                                        }
                                        Spacer()
                                    }
                                    .padding(12).background(Theme.surface2)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }
                    }
                    Button { started = true } label: { Text("开始入监检查").primaryButton() }
                        .disabled(selected.isEmpty).opacity(selected.isEmpty ? 0.5 : 1)
                }
                .padding(20)
            } else if let session = albums.sessions[sessionID] {
                ExamFlowView(session: session, itemIDs: Array(selected), onDone: onDone)
            } else {
                Text("会话数据未就绪").foregroundColor(Theme.text2)
            }
        }
        .onAppear { if selected.isEmpty { selected = Set(items.map { $0.id }) } }
    }
}

/// Runs the item sequence with the existing capture engine, then finishes the exam.
struct ExamFlowView: View {
    @EnvironmentObject var albums: AlbumManager
    let session: ExamSession
    let itemIDs: [String]
    let onDone: () -> Void

    @State private var index = 0
    @State private var captured: [String] = []

    private var items: [CheckItem] {
        albums.config.items.filter { itemIDs.contains($0.id) }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if index < items.count {
                CheckItemView(
                    item: items[index], albumID: session.albumID,
                    onDone: { index += 1 }
                )
            } else {
                VStack(spacing: 18) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 70)).foregroundColor(Theme.success)
                    Text("基础入监检查完成").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("已留存 \(captured.count) 段加密影像，请继续物品寄存。")
                        .font(.subheadline).foregroundColor(Theme.text2)
                    Button(action: onDone) { Text("下一步 · 物品寄存").primaryButton() }
                }.padding(30)
            }
        }
    }
}
