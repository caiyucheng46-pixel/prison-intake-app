import SwiftUI

/// 才艺区：穿衣服、偏才艺、按数量与种类计价，报酬极低。
struct AgencyTalentView: View {
    @StateObject private var ag = AgencyManager.shared
    @State private var media: MediaType = .photo
    @State private var photoCount = 3
    @State private var videoSeconds = 30
    @State private var note = ""
    @State private var showVerify = false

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
                        ag.directPayout(amount: pays, note: "才艺区 · \(media.rawValue)（照\(photoCount)/片\(videoSeconds)秒）")
                        note = String(format: "%.1f USDT 已直接入账", pays)
                    } else {
                        showVerify = true
                    }
                } label: { Text("提交并结算").primaryButton() }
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
    }
}
