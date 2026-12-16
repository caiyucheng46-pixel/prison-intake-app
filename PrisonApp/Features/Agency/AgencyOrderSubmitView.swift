import SwiftUI

/// 接单后按订单要求提交影像，存入该订单专属相册。
struct AgencyOrderSubmitView: View {
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var ag = AgencyManager.shared
    let order: AgencyOrder
    let onClose: () -> Void

    @StateObject private var capture = VideoCaptureSession()
    @State private var phase = 0
    @State private var remaining = 0
    @State private var shotCount = 0
    @State private var timer: Timer?
    @State private var note = ""

    private var albumID: String { order.albumID ?? "agency-\(order.id)" }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if phase == 0 {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("提交订单影像").font(.title2.bold()).foregroundColor(Theme.text)
                            Text(order.id).font(.caption).foregroundColor(Theme.text2)
                            DetailRow(k: "客户", v: order.client)
                            DetailRow(k: "着衣", v: order.dressing.rawValue)
                            DetailRow(k: "才艺", v: order.talentSummary)
                            DetailRow(k: "要求", v: order.specSummary)
                            DetailRow(k: "报酬", v: String(format: "%.0f USDT", order.price))
                            Text("拍摄将按订单要求存入专属相册，加密保存在本机。")
                                .font(.caption).foregroundColor(Theme.text2)
                            Button { startCapture() } label: {
                                Label("开始拍摄（20 秒准备）", systemImage: "camera.fill").primaryButton()
                            }
                            Button("稍后再拍") { onClose() }.foregroundColor(Theme.text2)
                            if !note.isEmpty { Text(note).font(.caption).foregroundColor(Theme.success) }
                        }.padding(20)
                    }
                } else if phase == 1 {
                    CameraLayer(session: capture).ignoresSafeArea()
                    VStack {
                        Spacer()
                        Text("准备 \(remaining)s").font(.title2.bold()).foregroundColor(.white)
                        Text(order.talentSummary).font(.caption).foregroundColor(.white.opacity(0.8))
                            .multilineTextAlignment(.center).padding()
                        Spacer()
                    }
                } else {
                    VStack(spacing: 18) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 60)).foregroundColor(Theme.success)
                        Text("已提交 \(shotCount) 张").font(.title2.bold()).foregroundColor(Theme.text)
                        if !note.isEmpty { Text(note).font(.subheadline).foregroundColor(Theme.accent) }
                        Button("完成") { onClose() }.primaryButton()
                    }.padding()
                }
            }
            .navigationTitle("提交影像")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { onClose() } } }
            .onAppear { capture.configure(); capture.startPreview() }
            .onDisappear { capture.stopPreview(); timer?.invalidate() }
        }
    }

    private func startCapture() {
        phase = 1
        remaining = 20
        GuidanceManager.shared.speak("二十秒准备，之后自动拍摄")
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if remaining > 0 { remaining -= 1 } else { t.invalidate(); shoot() }
        }
    }

    private func shoot() {
        capture.captureStill { data in
            guard let data,
                  let asset = try? VideoPipeline.shared.savePhoto(
                      data: data, albumID: albumID, checkItemID: "agency-order"
                  ) else { return }
            albums.commitAsset(asset)
            DispatchQueue.main.async {
                shotCount += 1
                if let result = ag.complete(orderID: order.id) {
                    note = result.message
                }
                phase = 2
            }
        }
    }
}
