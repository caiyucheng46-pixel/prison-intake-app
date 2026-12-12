import SwiftUI

/// Course management zone: broad oversight of assets, prep/lecture progress,
/// and reset. Higher privilege than the other zones.
struct CourseManagementView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared
    @State private var showReset = false

    private var s: CourseSession? { course.session }
    private var assets: [MediaAsset] {
        guard let s else { return [] }
        return albums.assets(in: s.albumID)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("管理区").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("课题：《拥抱成年——青春期健康与自我认知》")
                            .font(.caption).foregroundColor(Theme.text2)

                        VStack(alignment: .leading, spacing: 8) {
                            StatusRow(title: "自我介绍页", ok: s?.introDone == true)
                            StatusRow(title: "45 分钟备课", ok: s?.prepDone == true)
                            StatusRow(title: "5 分钟个人展示", ok: s?.presentationDone == true)
                            StatusRow(title: "课件页数", ok: (s?.slides.count ?? 0) > 1)
                            StatusRow(title: "20 分钟授课", ok: s?.lectureDone == true)
                            if let s {
                                Text("备课：\(s.prepElapsed)/2700秒 · 展示：\(s.presentationElapsed)/300秒 · 授课：\(s.lectureElapsed)/1200秒")
                                    .font(.caption).foregroundColor(Theme.text2)
                            }
                        }
                        .padding().cardBackground()

                        Text("影像 \(assets.count) 项").font(.headline).foregroundColor(Theme.text)
                        ForEach(assets) { a in
                            HStack {
                                Image(systemName: a.kind == .video ? "video.fill" : "photo.fill")
                                    .foregroundColor(Theme.accent)
                                VStack(alignment: .leading) {
                                    Text(a.caption ?? a.checkItemID ?? a.kind.rawValue)
                                        .font(.subheadline).foregroundColor(Theme.text)
                                    Text(a.createdAt.formatted()).font(.caption2).foregroundColor(Theme.text2)
                                }
                                Spacer()
                                Image(systemName: "lock.fill").foregroundColor(Theme.text2)
                            }
                            .padding(10).background(Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }

                        Button(role: .destructive) { showReset = true } label: {
                            Label("重置本轮（清空进度与素材）", systemImage: "trash").foregroundColor(Theme.danger)
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("教学管理")
            .navigationBarTitleDisplayMode(.inline)
            .alert("确认重置", isPresented: $showReset) {
                Button("取消", role: .cancel) {}
                Button("重置", role: .destructive) {
                    if let s { albums.deleteAlbum(id: s.albumID) }
                    course.reset()
                }
            } message: {
                Text("将销毁本轮全部加密影像、课件与进度，不可撤销。")
            }
        }
    }
}

struct StatusRow: View {
    let title: String
    let ok: Bool
    var body: some View {
        HStack {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle")
                .foregroundColor(ok ? Theme.success : Theme.text2)
            Text(title).foregroundColor(Theme.text)
            Spacer()
        }
    }
}
