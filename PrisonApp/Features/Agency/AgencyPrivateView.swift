import SwiftUI

/// 私密区：滚动订单 + 模拟脚本用户抢单。真实滚动感、极致刺激。
/// 订单随机生成，价格普遍很贵，USDT 结算。
struct AgencyPrivateView: View {
    @StateObject private var ag = AgencyManager.shared
    @State private var feedTimer: Timer?
    @State private var rivalTimer: Timer?
    @State private var rivalFlash = ""
    @State private var selected: AgencyOrder?
    @State private var showSubmit = false
    @State private var activeOrder: AgencyOrder?
    @State private var showVerifyGate = false
    @State private var showVerifyForm = false
    @Environment(\.openProfile) private var openProfile

    private var available: [AgencyOrder] {
        ag.orders.filter { $0.zone == "private" && $0.state == .available }
            .sorted { $0.createdAt > $1.createdAt }
    }
    private var taken: [AgencyOrder] {
        ag.orders.filter { $0.zone == "private" && $0.state != .available }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("私密区 · 订单滚动").font(.title2.bold()).foregroundColor(Theme.text)
                            Text("订单随机生成 · 脚本用户同时抢单 · USDT 结算").font(.caption).foregroundColor(Theme.text2)
                        }
                        Spacer()
                        Button { openProfile() } label: {
                            Group {
                                if let img = ag.profileFaceImage {
                                    Image(uiImage: img).resizable().scaledToFill()
                                        .frame(width: 36, height: 36).clipped()
                                } else {
                                    Image(systemName: "person.crop.circle.fill")
                                        .font(.title2).foregroundColor(Theme.accent)
                                }
                            }
                            .clipShape(Circle())
                            .overlay(Circle().stroke(ag.verified ? Theme.success : Theme.text2, lineWidth: 1))
                        }.accessibilityLabel("进入个人中心")
                    }

                    if !rivalFlash.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill").foregroundColor(Theme.danger)
                            Text(rivalFlash).font(.caption).foregroundColor(Theme.danger)
                                .transition(.opacity)
                        }
                        .animation(.easeInOut, value: rivalFlash)
                    }

                    HStack {
                        Label("可抢订单 \(available.count)", systemImage: "circle.fill")
                            .font(.subheadline).foregroundColor(Theme.success)
                        Spacer()
                        Button { generate() } label: {
                            Label("刷新订单", systemImage: "arrow.triangle.2.circlepath")
                        }.foregroundColor(Theme.accent)
                    }

                    ForEach(available) { o in
                        Button { selected = o } label: {
                            OrderCard(order: o)
                        }
                        .buttonStyle(.plain)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    if available.isEmpty {
                        Text("等待新订单滚入…").font(.caption).foregroundColor(Theme.text2)
                            .frame(maxWidth: .infinity).padding(.vertical, 30)
                    }

                    Divider().background(Theme.surface2)
                    Text("抢单记录").font(.headline).foregroundColor(Theme.text)
                    ForEach(Array(taken.prefix(10))) { o in
                        TakenOrderRow(order: o)
                    }
                }.padding(20)
            }
        }
        .sheet(item: $selected) { o in
            OrderDetailSheet(order: o) { accepted in
                activeOrder = accepted
                if ag.verified { showSubmit = true } else { showVerifyGate = true }
            }
        }
        .fullScreenCover(isPresented: $showVerifyGate) {
            NavigationStack {
                ZStack {
                    Theme.bg.ignoresSafeArea()
                    VStack(spacing: 18) {
                        Image(systemName: "exclamationmark.shield.fill").font(.system(size: 56)).foregroundColor(Theme.danger)
                        Text("接单前须实名认证").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("首次接私密单前需填写个人信息并上传正脸照与裸照。")
                            .font(.subheadline).foregroundColor(Theme.text2)
                            .multilineTextAlignment(.center).padding(.horizontal, 30)
                        Button {
                            showVerifyForm = true
                        } label: { Text("去认证").primaryButton() }
                        Button("取消") { showVerifyGate = false }.foregroundColor(Theme.text2)
                    }.padding()
                }
                .navigationTitle("实名门禁")
                .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("关闭") { showVerifyGate = false } } }
            }
        }
        .sheet(isPresented: $showVerifyForm) {
            AgencyVerificationView()
                .onDisappear {
                    if ag.verified { showVerifyGate = false; showSubmit = true }
                }
        }
        .fullScreenCover(isPresented: $showSubmit) {
            if let o = activeOrder {
                AgencyOrderSubmitView(order: o) { showSubmit = false }
            }
        }
        .onAppear {
            if ag.orders.filter({ $0.zone == "private" && $0.state == .available }).isEmpty {
                for _ in 0..<5 { ag.generatePrivateOrder() }
            }
            startTimers()
        }
        .onDisappear {
            feedTimer?.invalidate()
            rivalTimer?.invalidate()
        }
    }

    private func generate() {
        withAnimation { ag.generatePrivateOrder() }
    }

    private func startTimers() {
        // 新订单随机滚入
        feedTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { _ in
            DispatchQueue.main.async {
                withAnimation { ag.generatePrivateOrder() }
            }
        }
        // 脚本用户随机抢单
        rivalTimer = Timer.scheduledTimer(withTimeInterval: 3.2, repeats: true) { _ in
            DispatchQueue.main.async {
                if let stolen = ag.rivalSnatch() {
                    rivalFlash = "\(stolen.rivalName ?? "脚本用户") 抢走了 \(stolen.id) · \(String(format: "%.0f", stolen.price)) USDT"
                }
            }
        }
    }
}

struct OrderCard: View {
    let order: AgencyOrder
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(order.client, systemImage: "person.crop.circle.fill")
                    .font(.subheadline).foregroundColor(Theme.text)
                Spacer()
                Text(String(format: "%.0f USDT", order.price))
                    .font(.headline.bold()).foregroundColor(Theme.success)
            }
            Text(order.specSummary).font(.caption).foregroundColor(Theme.text)
            Text(order.talentSummary).font(.caption2).foregroundColor(Theme.text2)
                .lineLimit(2)
            HStack {
                Image(systemName: "clock").font(.caption2)
                Text(order.createdAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                Spacer()
                Text("点击抢单 →").font(.caption2).foregroundColor(Theme.accent)
            }.foregroundColor(Theme.text2)
        }
        .padding(14).background(Theme.surface2)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(Theme.danger.opacity(0.35), lineWidth: 1))
    }
}

struct OrderDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var ag = AgencyManager.shared
    let order: AgencyOrder
    let onAccepted: (AgencyOrder) -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("订单详情").font(.title2.bold()).foregroundColor(Theme.text)
                        Text(order.id).font(.caption).foregroundColor(Theme.text2)
                        DetailRow(k: "客户", v: order.client)
                        DetailRow(k: "着衣", v: order.dressing.rawValue)
                        DetailRow(k: "才艺", v: order.talentSummary)
                        DetailRow(k: "类型", v: order.media.rawValue)
                        DetailRow(k: "数量", v: "照片 \(order.photoCount) 张 · 视频 \(order.videoSeconds) 秒")
                        DetailRow(k: "报酬", v: String(format: "%.0f USDT", order.price))
                        Text("接单后立即建相册并记账；随后提交影像。")
                            .font(.caption).foregroundColor(Theme.text2)
                        Button {
                            if let accepted = ag.accept(orderID: order.id) {
                                onAccepted(accepted)
                                dismiss()
                            }
                        } label: { Text("立即抢单").primaryButton() }
                    }.padding(20)
                }
            }
            .navigationTitle("抢单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("取消") { dismiss() } } }
        }
    }
}

struct DetailRow: View {
    let k: String; let v: String
    var body: some View {
        HStack(alignment: .top) {
            Text(k).foregroundColor(Theme.text2).frame(width: 60, alignment: .leading)
            Text(v).foregroundColor(Theme.text).frame(maxWidth: .infinity, alignment: .leading)
        }.font(.subheadline)
    }
}


struct TakenOrderRow: View {
    let order: AgencyOrder
    private var mine: Bool { order.state == .accepted || order.state == .completed }
    private var statusText: String {
        if order.state == .takenByRival { return "被 \(order.rivalName ?? "脚本用户") 抢走" }
        if order.state == .completed { return "已完成" }
        return "你已接单"
    }
    var body: some View {
        HStack {
            Image(systemName: mine ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(mine ? Theme.success : Theme.text2)
            VStack(alignment: .leading, spacing: 2) {
                Text(order.id).font(.caption).foregroundColor(Theme.text)
                Text(statusText).font(.caption2).foregroundColor(Theme.text2)
            }
            Spacer()
            Text(String(format: "%.0f", order.price)).font(.caption).foregroundColor(Theme.text2)
        }
    }
}
