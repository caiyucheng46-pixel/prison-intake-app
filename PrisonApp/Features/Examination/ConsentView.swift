import SwiftUI

struct ConsentView: View {
    @EnvironmentObject var albums: AlbumManager
    @State private var checked = false
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text("完整阅读以下条款").font(.title2.bold()).foregroundColor(Theme.text)
                .padding(.top, 20)
            Text("请滑动阅读至底部，全部已知并同意后勾选确认")
                .font(.subheadline).foregroundColor(Theme.text2).padding(.top, 6)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    PolicyBlock(title: "隐私政策与数据承诺", content: albums.config.privacyPolicy)
                    PolicyBlock(title: "入监检查合规与知情同意", content: albums.config.complianceText)
                }
                .padding(20)
            }

            VStack(spacing: 12) {
                Button { checked.toggle() } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: checked ? "checkmark.square.fill" : "square")
                            .foregroundColor(checked ? Theme.accent : Theme.text2)
                        Text("本人已完整阅读并理解上述全部条款，确认自愿参与，全部已知并同意。")
                            .font(.footnote).foregroundColor(Theme.text)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityLabel("同意条款复选框")

                Button(action: onNext) { Text("下一步 · 真实签名").primaryButton(disabled: !checked) }
                    .disabled(!checked)
                    .padding(.horizontal, 20)
            }
            .padding(.vertical, 14)
        }
    }
}

struct PolicyBlock: View {
    let title: String
    let content: String
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundColor(Theme.accent)
            Text(content).font(.system(size: 14)).foregroundColor(Theme.text2).lineSpacing(6)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).cardBackground()
    }
}
