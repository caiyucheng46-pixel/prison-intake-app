import SwiftUI

/// Celestial Church home. Tapping "参拜" first asks: resume an unfinished
/// pilgrimage, or start a new one (which is when its album gets created).
struct CultHomeView: View {
    @Environment(\.moduleExit) private var exit
    @StateObject private var cult = CultManager.shared
    @State private var showPicker = false
    @State private var showManagement = false
    @State private var showXManagement = false
    @State private var activeRoundID: String? = nil
    @State private var showPilgrimage = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 22) {
                        HStack {
                            Button { exit() } label: {
                                HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("桌面") }
                                    .foregroundColor(Theme.accent)
                            }
                            Spacer()
                        }
                        VStack(spacing: 8) {
                            Image(systemName: "moon.stars.fill").font(.system(size: 60)).foregroundColor(Theme.accent)
                            Text("天体教").font(.largeTitle.bold()).foregroundColor(Theme.text)
                            Text("Ordo Caelestis").font(.caption).foregroundColor(Theme.text2)
                        }
                        Button { showPicker = true } label: {
                            VStack(spacing: 8) {
                                Image(systemName: "figure.walk").font(.title)
                                Text("开始参拜").font(.headline)
                                Text(cult.rounds.isEmpty ? "尚无未完成的参拜" : "有 \(cult.rounds.count) 份未完成存档可继续")
                                    .font(.caption).foregroundColor(Theme.text2)
                            }
                            .frame(maxWidth: .infinity, minHeight: 120)
                        }.primaryButton()
                        Button { showManagement = true } label: {
                            Label("管理（文档 · 历史证书）", systemImage: "doc.text.magnifyingglass")
                                .foregroundColor(Theme.accent)
                        }
                        Button { showXManagement = true } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.seal.fill").foregroundColor(XTheme.gold)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("X 官方账号管理").font(.subheadline.bold())
                                    Text("金标博主 · 发布动态 / 回复评论")
                                        .font(.caption).foregroundColor(Theme.text2)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundColor(Theme.text2)
                            }
                            .padding(14).background(Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    .padding(24)
                }
            }
            .sheet(isPresented: $showPicker) {
                CultRoundPickerView { id in
                    activeRoundID = id
                    showPicker = false
                    showPilgrimage = true
                }
            }
            .fullScreenCover(isPresented: $showPilgrimage) {
                if let id = activeRoundID {
                    CultPilgrimageView(roundID: id) {
                        showPilgrimage = false
                        activeRoundID = nil
                    }
                }
            }
            .fullScreenCover(isPresented: $showManagement) { CultManagementView(onExit: { showManagement = false }) }
            .fullScreenCover(isPresented: $showXManagement) { CultXManagementView() }
        }
    }
}

/// Ask new-vs-resume, listing unfinished saves. Deleting a save deletes its album.
struct CultRoundPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var cult = CultManager.shared
    let onPick: (String) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("参拜").font(.title2.bold()).foregroundColor(Theme.text)

                        Button {
                            let r = cult.beginRound()      // album created here only
                            onPick(r.id)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: "plus.circle.fill").font(.title2).foregroundColor(Theme.success)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("新的一次参拜").font(.subheadline.bold()).foregroundColor(Theme.text)
                                    Text("将为本次参拜新建相册").font(.caption).foregroundColor(Theme.text2)
                                }
                                Spacer()
                            }
                            .padding(14).background(Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }

                        if !cult.rounds.isEmpty {
                            Text("未完成的存档").font(.headline).foregroundColor(Theme.text)
                            ForEach(cult.rounds) { r in
                                HStack(spacing: 10) {
                                    Button {
                                        onPick(r.id)
                                        dismiss()
                                    } label: {
                                        HStack(spacing: 10) {
                                            Image(systemName: "bookmark.fill").foregroundColor(Theme.accent)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("进度：\(r.progressTitle)")
                                                    .font(.subheadline.bold()).foregroundColor(Theme.text)
                                                Text("开始于 \(r.startedAt.formatted())")
                                                    .font(.caption).foregroundColor(Theme.text2)
                                                Text("相册：\(cult.albumAssetCount(r.albumID)) 张影像")
                                                    .font(.caption2).foregroundColor(Theme.text2)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right").foregroundColor(Theme.text2)
                                        }
                                    }
                                    Button(role: .destructive) {
                                        cult.deleteRound(r)     // deletes the round AND its album
                                    } label: {
                                        Image(systemName: "trash").foregroundColor(Theme.danger)
                                    }
                                }
                                .padding(12).background(Theme.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        } else {
                            Text("没有未完成的参拜。").font(.caption).foregroundColor(Theme.text2)
                        }
                    }.padding(20)
                }
            }
            .navigationTitle("开始参拜")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { dismiss() } } }
        }
    }
}
