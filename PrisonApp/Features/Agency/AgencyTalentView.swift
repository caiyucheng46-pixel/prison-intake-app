import SwiftUI

/// 才艺区：穿衣服、偏才艺、按数量与种类计价，报酬极低。
struct AgencyTalentView: View {
    @StateObject private var ag = AgencyManager.shared
    @State private var media: MediaType = .photo
    @State private var photoCount = 3
    @State private var videoSeconds = 30
    @State private var note = ""
    @State private var showVerify = false
    @State private var showStudio = false

    /// 才艺区不接单：纯按照片张数、视频时长计价，价格极低。
    private var pays: Double {
        switch media {
        case .photo: return Double(photoCount) * 0.5
        case .video: return Double(videoSeconds) * 0.1
        case .both: return Double(photoCount) * 0.5 + Double(videoSeconds) * 0.1
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("才艺区").font(.title2.bold()).foregroundColor(Theme.text)
                Text("穿衣才艺，不接单。纯按照片张数与视频时长计价，报酬极低——仅为练手与曝光。")
                    .font(.caption).foregroundColor(Theme.text2)

                Group {
                    Text("类型").font(.headline).foregroundColor(Theme.text)
                    Picker("类型", selection: $media) {
                        ForEach(MediaType.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)

                    Stepper("照片数量：\(photoCount)", value: $photoCount, in: 1...40)
                    Stepper("视频时长：\(videoSeconds) 秒", value: $videoSeconds, in: 10...600)
                }

                HStack {
                    Text("预估报酬").foregroundColor(Theme.text2)
                    Spacer()
                    Text(String(format: "%.0f USDT", pays)).font(.title3.bold()).foregroundColor(Theme.success)
                }.padding().cardBackground()

                Button {
                    if ag.verified {
                        showStudio = true          // 提交后进入创作界面
                    } else {
                        showVerify = true
                    }
                } label: { Text("提交并进入创作").primaryButton() }
                if !ag.verified {
                    Text("未实名，提交前须先认证。").font(.caption).foregroundColor(Theme.danger)
                }

                if !note.isEmpty { Text(note).font(.caption).foregroundColor(Theme.success) }

                Divider().background(Theme.surface2)
                Text("最近结算").font(.headline).foregroundColor(Theme.text)
                ForEach(ag.ledger.filter { $0.zone == "talent" }.prefix(8)) { l in
                    HStack {
                        Text(l.note).font(.caption).foregroundColor(Theme.text)
                        Spacer()
                        Text(String(format: "+%.1f", l.amount)).font(.caption.bold()).foregroundColor(Theme.success)
                    }
                }
            }.padding(20)
        }
        .sheet(isPresented: $showVerify) { AgencyVerificationView() }
        .fullScreenCover(isPresented: $showStudio) {
            AgencyTalentStudioView(media: media, photoCount: photoCount,
                                   videoSeconds: videoSeconds, pay: pays)
        }
    }
}

/// 才艺创作：提交后进入创作界面（相机/相册），完成后按数量计价入账。
/// 才艺区不接单、无违约金，可随时放弃。
struct AgencyTalentStudioView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var ag = AgencyManager.shared
    @Environment(\.dismiss) private var dismiss
    let media: MediaType
    let photoCount: Int
    let videoSeconds: Int
    let pay: Double

    @State private var draftAlbumID = "agency-talent-\(UUID().uuidString.prefix(8))"
    @State private var tab = 0
    @State private var done = false
    @State private var showDiscard = false

    private var draftCount: Int { albums.assets(in: draftAlbumID).count }

    private var spec: String {
        switch media {
        case .photo: return "照 \(photoCount) 张"
        case .video: return "片 \(videoSeconds) 秒"
        case .both: return "照 \(photoCount) 张 · 片 \(videoSeconds) 秒"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if done {
                    VStack(spacing: 18) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 60)).foregroundColor(Theme.success)
                        Text("才艺创作已提交").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("共 \(draftCount) 项影像 · \(String(format: "%.1f", pay)) USDT 已入账")
                            .font(.subheadline).foregroundColor(Theme.accent)
                        Button("完成") { dismiss() }.primaryButton()
                    }.padding()
                } else {
                    VStack(spacing: 0) {
                        Picker("入口", selection: $tab) {
                            Text("相机").tag(0)
                            Text("相册").tag(1)
                        }.pickerStyle(.segmented).padding()

                        if tab == 0 {
                            AgencyCreateCameraView(albumID: draftAlbumID, order: nil)
                        } else {
                            AgencyCreateAlbumView(albumID: draftAlbumID)
                        }

                        VStack(spacing: 8) {
                            Text("要求：\(spec) · 当前草稿 \(draftCount) 项")
                                .font(.caption).foregroundColor(Theme.text2)
                            HStack(spacing: 12) {
                                Button {
                                    ag.directPayout(amount: pay,
                                                    note: "才艺区 · \(media.rawValue)（\(spec)）")
                                    done = true
                                } label: { Text("完成并提交结算").primaryButton() }
                                Button(role: .destructive) { showDiscard = true } label: {
                                    Text("放弃").foregroundColor(Theme.danger)
                                }
                            }
                        }.padding(12)
                    }
                }
            }
            .navigationTitle("才艺创作")
            .navigationBarTitleDisplayMode(.inline)
            .alert("放弃创作", isPresented: $showDiscard) {
                Button("继续", role: .cancel) {}
                Button("放弃", role: .destructive) { dismiss() }
            } message: {
                Text("才艺区不接单，放弃不扣违约金，也不会结算报酬。")
            }
        }
    }
}
