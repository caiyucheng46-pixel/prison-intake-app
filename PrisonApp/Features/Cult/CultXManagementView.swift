import SwiftUI

/// 天体教内的「官方账号管理」小模块：以天体教金标博主身份在 X 发布动态、
/// 回复本账号所有推文（战利品证书 + 文字动态）下的评论。
/// 不提供登录——X 内只有普通用户账号能登录，博主账号只在此处管理。
struct CultXManagementView: View {
    @StateObject private var x = XManager.shared
    @StateObject private var spoliaMgr = CultSpoliaManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var tab = 0          // 0 发布动态, 1 评论管理
    @State private var draft = ""
    @State private var message = ""

    private var cult: XAccount? { x.cultOfficial }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    Picker("", selection: $tab) {
                        Text("发布动态").tag(0)
                        Text("评论管理").tag(1)
                    }.pickerStyle(.segmented).padding(.horizontal, 20).padding(.top, 12)

                    if tab == 0 {
                        composeView
                    } else {
                        commentsView
                    }
                }
            }
            .navigationTitle("X 官方账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    // MARK: 发布动态

    private var composeView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    if let c = cult { XAvatar(account: c, size: 44) }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(cult?.displayName ?? "天体教圣地").font(.subheadline.bold()).foregroundColor(Theme.text)
                            Image(systemName: "checkmark.seal.fill").foregroundColor(XTheme.gold).font(.caption)
                        }
                        Text("@\(cult?.handle ?? "cult_official")").font(.caption).foregroundColor(Theme.text2)
                    }
                    Spacer()
                    Text("金标认证").font(.caption2.bold()).foregroundColor(XTheme.gold)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(XTheme.gold.opacity(0.15)).clipShape(Capsule())
                }
                .padding().cardBackground()

                Text("发布的动态会出现在关注了本账号的 X 用户首页。")
                    .font(.caption).foregroundColor(Theme.text2)

                TextEditor(text: $draft)
                    .frame(minHeight: 110)
                    .padding(8)
                    .background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.surface2, lineWidth: 1))

                Button {
                    if x.publishCultPost(draft) != nil {
                        draft = ""
                        message = "已发布动态到 X"
                    } else {
                        message = "内容不能为空"
                    }
                } label: {
                    Label("发布动态", systemImage: "paperplane.fill").primaryButton()
                }.disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if !message.isEmpty { Text(message).font(.caption).foregroundColor(Theme.accent) }

                Divider().background(Theme.surface2)
                Text("已发布的动态（\(x.cultPosts.count)）").font(.headline).foregroundColor(Theme.text)
                if x.cultPosts.isEmpty {
                    Text("还没有动态").font(.caption).foregroundColor(Theme.text2).padding(.vertical, 20)
                } else {
                    ForEach(x.cultPosts) { p in
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(p.text).font(.subheadline).foregroundColor(Theme.text)
                                Text(p.createdAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2).foregroundColor(Theme.text2)
                                Text("\(x.comments(for: p.id).count) 条评论")
                                    .font(.caption2).foregroundColor(Theme.accent)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                x.deleteCultPost(p)
                                message = "动态已删除"
                            } label: {
                                Image(systemName: "trash").foregroundColor(Theme.danger)
                            }
                        }
                        .padding(12).background(Theme.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }.padding(20)
        }
    }

    // MARK: 评论管理

    private var commentsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("回复 X 用户对本账号推文的评论（战利品证书 + 动态）。")
                    .font(.caption).foregroundColor(Theme.text2)

                // 战利品证书推文的评论
                ForEach(x.spoliaPosts) { post in
                    commentThread(title: "战利品证书 · \(post.tier)", setID: post.id, token: post.token)
                }
                // 文字动态的评论
                ForEach(x.cultPosts) { post in
                    commentThread(title: "动态 · \(String(post.text.prefix(16)))", setID: post.id, token: nil)
                }
                if x.spoliaPosts.isEmpty && x.cultPosts.isEmpty {
                    Text("还没有推文，先发布一条动态或生成战利品证书。")
                        .font(.caption).foregroundColor(Theme.text2).padding(.vertical, 20)
                }
            }.padding(20)
        }
    }

    private func commentThread(title: String, setID: String, token: String?) -> some View {
        let tops = x.comments(for: setID).filter { $0.replyTo == nil }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "bubble.left.and.bubble.right.fill").foregroundColor(Theme.accent)
                Text(title).font(.subheadline.bold()).foregroundColor(Theme.text)
                Spacer()
                Text("\(tops.count) 条").font(.caption2).foregroundColor(Theme.text2)
            }
            if tops.isEmpty {
                Text("暂无评论").font(.caption2).foregroundColor(Theme.text2)
            } else {
                ForEach(tops) { c in
                    CultCommentRow(setID: setID, comment: c)
                }
            }
        }
        .padding(14).background(Theme.surface2)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

/// 单条评论 + 金标博主回复框
struct CultCommentRow: View {
    @StateObject private var x = XManager.shared
    let setID: String
    let comment: XComment
    @State private var reply = ""
    @State private var showReply = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(comment.authorName).font(.caption.bold()).foregroundColor(Theme.text)
                Text("@\(comment.authorHandle)").font(.caption2).foregroundColor(Theme.text2)
                Spacer()
                Text(comment.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2).foregroundColor(Theme.text2)
            }
            Text(comment.text).font(.subheadline).foregroundColor(Theme.text)

            ForEach(x.replies(to: comment.id)) { r in
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "arrow.turn.down.right").foregroundColor(Theme.text2).font(.caption2)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 3) {
                            Text("天体教圣地").font(.caption2.bold()).foregroundColor(XTheme.gold)
                            Image(systemName: "checkmark.seal.fill").foregroundColor(XTheme.gold).font(.caption2)
                        }
                        Text(r.text).font(.caption).foregroundColor(Theme.text)
                    }
                }.padding(.leading, 8)
            }

            Button { showReply.toggle() } label: {
                Label(showReply ? "收起" : "回复", systemImage: "arrowshape.turn.up.left")
                    .font(.caption2).foregroundColor(Theme.accent)
            }
            if showReply {
                HStack {
                    TextField("以天体教官方身份回复…", text: $reply)
                        .textFieldStyle(.plain).foregroundColor(Theme.text)
                        .padding(8).background(Theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Button("发送") {
                        let t = reply.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !t.isEmpty else { return }
                        x.replyAsCult(postID: setID, text: t, to: comment.id)
                        reply = ""; showReply = false
                    }.foregroundColor(Theme.accent).disabled(reply.isEmpty)
                }
            }
        }
        .padding(10).background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
