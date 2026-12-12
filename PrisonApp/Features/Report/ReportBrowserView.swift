import SwiftUI

struct ReportBrowserView: View {
    @EnvironmentObject var albums: AlbumManager

    private var albumsWithReports: [ExamAlbum] {
        albums.albums.filter { !albums.reports(in: $0.id).isEmpty }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if albumsWithReports.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "doc.text.magnifyingglass").font(.system(size: 60)).foregroundColor(Theme.text2)
                        Text("暂无报告").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("医生工作站撰写并生成报告后，会显示在这里")
                            .font(.subheadline).foregroundColor(Theme.text2)
                    }
                } else {
                    List {
                        ForEach(albumsWithReports) { album in
                            ForEach(albums.reports(in: album.id)) { report in
                                NavigationLink(value: report.id) {
                                    HStack(spacing: 14) {
                                        Image(systemName: "doc.text.fill").font(.title2).foregroundColor(Theme.success)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(album.name).font(.subheadline.bold()).foregroundColor(Theme.text)
                                            Text("\(report.entries.count) 项检查 · \(report.createdAt.formatted())")
                                                .font(.caption).foregroundColor(Theme.text2)
                                        }
                                    }
                                }
                                .listRowBackground(Theme.surface)
                            }
                        }
                    }
                    .listStyle(.plain).scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("报告中心")
            .navigationDestination(for: String.self) { rid in
                if let report = albums.reports.values.first(where: { $0.id == rid }) {
                    ReportDetailView(report: report)
                }
            }
        }
    }
}
