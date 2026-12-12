import SwiftUI

/// Course mini-app: three zones — preparation, lecture, management.
struct CourseHomeView: View {
    @Environment(\.moduleExit) private var exit
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared
    @State private var showIntro = false
    @State private var showPrep = false
    @State private var showLecture = false
    @State private var showManagement = false

    private var s: CourseSession? { course.session }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Button(action: exit) {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                Text("桌面")
                            }.foregroundColor(Theme.accent)
                        }
                        Spacer()
                    }
                    Text("性教育公开课").font(.largeTitle.bold()).foregroundColor(Theme.text)
                    Text("课题：《拥抱成年——青春期健康与自我认知》 · 授课 20 分钟")
                        .font(.subheadline).foregroundColor(Theme.text2)

                    VStack(spacing: 14) {
                        CourseZoneCard(
                            icon: "pencil.and.outline", title: "备课区",
                            subtitle: "个人介绍页 · 相机 · 相册 · 备课平台",
                            state: s?.introDone == true ? (s?.prepDone == true ? "备课完成" : "45 分钟备课") : "需先完成介绍页",
                            enabled: true
                        ) {
                            if s?.introDone == true { showPrep = true } else { showIntro = true }
                        }
                        CourseZoneCard(
                            icon: "rectangle.on.rectangle.angled", title: "上课区",
                            subtitle: "使用自制课件授课 · 20 分钟 · 不录像",
                            state: s?.prepDone == true ? "可开始" : "需先完成备课",
                            enabled: s?.prepDone == true
                        ) { showLecture = true }
                        CourseZoneCard(
                            icon: "folder.badge.gearshape", title: "管理区",
                            subtitle: "文档 · 分时段相册 · 教学反思 · 长图导出",
                            state: "管理权限", enabled: true
                        ) { showManagement = true }
                    }

                    Text("全程成年人模拟 · 上一堂性教育公开课 · 素材自行创作 · 全部影像本机加密")
                        .font(.caption).foregroundColor(Theme.text2)
                }
                .padding(20)
            }
        }
        .fullScreenCover(isPresented: $showIntro) { CourseIntroView(onDone: { showIntro = false }) }
        .fullScreenCover(isPresented: $showPrep) { CoursePrepView(onExit: { showPrep = false }) }
        .fullScreenCover(isPresented: $showLecture) { CourseLectureView(onExit: { showLecture = false }) }
        .fullScreenCover(isPresented: $showManagement) { CourseManagementView(onExit: { showManagement = false }) }
        .onAppear { _ = course.ensureSession() }
    }
}

struct CourseZoneCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let state: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(LinearGradient(
                        colors: [Theme.accent, Theme.accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 56, height: 56)
                    Image(systemName: icon).font(.title2).foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline).foregroundColor(Theme.text)
                    Text(subtitle).font(.caption).foregroundColor(Theme.text2)
                    Text(state).font(.caption2).foregroundColor(enabled ? Theme.success : Theme.text2)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(Theme.text2)
            }
            .padding(16).background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.surface2, lineWidth: 1))
        }
        .disabled(!enabled).opacity(enabled ? 1 : 0.55)
        .accessibilityLabel("进入\(title)")
    }
}
