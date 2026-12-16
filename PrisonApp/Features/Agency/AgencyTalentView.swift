import SwiftUI

/// 才艺区：穿衣服、偏才艺、按数量与种类计价，报酬极低。
struct AgencyTalentView: View {
    @StateObject private var ag = AgencyManager.shared
    @State private var dressing: DressingTier = .barefoot
    @State private var talents: Set<TalentType> = [.normal]
    @State private var media: MediaType = .photo
    @State private var photoCount = 3
    @State private var videoSeconds = 30
    @State private var note = ""

    private var estimated: Double {
        (20 + 40 * dressing.multiplier + talents.reduce(0) { $0 + $1.fee }) * media.multiplier
            + Double(photoCount) * 3 + Double(videoSeconds) * 0.5
    }
    private var pays: Double { (estimated * 0.3).rounded() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("才艺区").font(.title2.bold()).foregroundColor(Theme.text)
                Text("穿衣提交，偏才艺表演。按数量与种类计价，报酬极低——仅为练手与曝光。")
                    .font(.caption).foregroundColor(Theme.text2)

                Group {
                    Text("着衣档位").font(.headline).foregroundColor(Theme.text)
                    Picker("着衣", selection: $dressing) {
                        ForEach(DressingTier.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)

                    Text("才艺种类（可多选）").font(.headline).foregroundColor(Theme.text)
                    ForEach(TalentType.allCases, id: \.self) { t in
                        Button {
                            if talents.contains(t) { talents.remove(t) } else { talents.insert(t) }
                        } label: {
                            HStack {
                                Image(systemName: talents.contains(t) ? "checkmark.square.fill" : "square")
                                    .foregroundColor(talents.contains(t) ? Theme.success : Theme.text2)
                                Text(t.rawValue).foregroundColor(Theme.text)
                                Spacer()
                                Text(String(format: "%.0f", t.fee)).font(.caption).foregroundColor(Theme.text2)
                            }
                        }
                    }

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
                    let o = ag.createTalentOrder(dressing: dressing, talents: Array(talents),
                                                 media: media, photoCount: photoCount,
                                                 videoSeconds: videoSeconds)
                    note = "订单 \(o.id) 已建立，\(String(format: "%.0f", o.price)) USDT 已入账"
                } label: { Text("提交才艺订单").primaryButton() }

                if !note.isEmpty { Text(note).font(.caption).foregroundColor(Theme.success) }

                Divider().background(Theme.surface2)
                Text("我的才艺订单").font(.headline).foregroundColor(Theme.text)
                ForEach(ag.orders.filter { $0.zone == "talent" }) { o in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(o.id).font(.caption).foregroundColor(Theme.text2)
                            Spacer()
                            Text(String(format: "%.0f USDT", o.price)).font(.subheadline.bold()).foregroundColor(Theme.success)
                        }
                        Text(o.specSummary).font(.caption).foregroundColor(Theme.text)
                        Text(o.talentSummary).font(.caption2).foregroundColor(Theme.text2)
                    }
                    .padding(12).background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }.padding(20)
        }
    }
}
