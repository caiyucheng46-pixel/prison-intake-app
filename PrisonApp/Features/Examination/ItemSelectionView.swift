import SwiftUI

struct ItemSelectionView: View {
    @EnvironmentObject var albums: AlbumManager
    @Binding var selected: Set<String>
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(albums.config.items.filter { $0.isEnabled }.sorted { $0.sortIndex < $1.sortIndex }) { item in
                        Button { toggle(item.id) } label: {
                            HStack(alignment: .top, spacing: 14) {
                                Image(systemName: selected.contains(item.id) ? "checkmark.square.fill" : "square")
                                    .font(.title2)
                                    .foregroundColor(selected.contains(item.id) ? Theme.accent : Theme.text2)
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(item.name).font(.headline).foregroundColor(Theme.text)
                                        Spacer()
                                        Text("约 \(item.estimatedMinutes) 分钟")
                                            .font(.caption).foregroundColor(Theme.accent2)
                                    }
                                    Text(item.summary).font(.footnote).foregroundColor(Theme.text2)
                                    HStack {
                                        Label(item.category, systemImage: "tag")
                                        if item.requiresNudity { Label("需暴露", systemImage: "eye") }
                                    }
                                    .font(.caption2).foregroundColor(Theme.text2.opacity(0.8))
                                }
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(selected.contains(item.id) ? Theme.surface2 : Theme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(selected.contains(item.id) ? Theme.accent : .clear, lineWidth: 1.5)
                            )
                        }
                        .accessibilityLabel("\(item.name)，\(selected.contains(item.id) ? "已选" : "未选")")
                    }
                }
                .padding(20)
            }
            footer
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("选择本次入监检查项目").font(.title2.bold()).foregroundColor(Theme.text)
            Text("每个项目约 5 分钟，可多选").font(.subheadline).foregroundColor(Theme.text2)
        }
        .padding(.top, 20)
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Button(action: onNext) { Text("下一步 · 阅读隐私政策").primaryButton(disabled: selected.isEmpty) }
                .disabled(selected.isEmpty)
                .padding(.horizontal, 20)
            Text("已选 \(selected.count) 项，预计 \(totalMinutes) 分钟")
                .font(.caption).foregroundColor(Theme.text2)
        }
        .padding(.vertical, 14)
    }

    private var totalMinutes: Int {
        albums.config.items.filter { selected.contains($0.id) }.reduce(0) { $0 + $1.estimatedMinutes }
    }

    private func toggle(_ id: String) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }
}
