import SwiftUI

/// 余额（报酬）：所有收入统一模拟为 USDT。
struct AgencyBalanceView: View {
    @StateObject private var ag = AgencyManager.shared
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 8) {
                    Text("总余额").font(.caption).foregroundColor(Theme.text2)
                    Text(String(format: "%.0f", ag.balance)).font(.system(size: 48, weight: .bold)).foregroundColor(Theme.success)
                    Text("USDT（模拟）").font(.caption).foregroundColor(Theme.text2)
                }
                .frame(maxWidth: .infinity).padding(24).cardBackground()

                HStack(spacing: 12) {
                    VStack {
                        Text("才艺区").font(.caption).foregroundColor(Theme.text2)
                        Text(String(format: "%.0f", ag.talentIncome)).font(.title3.bold()).foregroundColor(Theme.text)
                        Text("USDT").font(.caption2).foregroundColor(Theme.text2)
                    }.frame(maxWidth: .infinity).padding().cardBackground()
                    VStack {
                        Text("私密区").font(.caption).foregroundColor(Theme.text2)
                        Text(String(format: "%.0f", ag.privateIncome)).font(.title3.bold()).foregroundColor(Theme.danger)
                        Text("USDT").font(.caption2).foregroundColor(Theme.text2)
                    }.frame(maxWidth: .infinity).padding().cardBackground()
                }

                Text("收入明细").font(.headline).foregroundColor(Theme.text)
                ForEach(ag.ledger) { l in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(l.note).font(.subheadline).foregroundColor(Theme.text)
                            Text("\(l.orderID) · \(l.at.formatted())").font(.caption2).foregroundColor(Theme.text2)
                        }
                        Spacer()
                        Text(String(format: "+%.0f", l.amount)).font(.subheadline.bold()).foregroundColor(Theme.success)
                    }.padding(12).background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                if ag.ledger.isEmpty { Text("暂无收入。").font(.caption).foregroundColor(Theme.text2) }
            }.padding(20)
        }
    }
}
