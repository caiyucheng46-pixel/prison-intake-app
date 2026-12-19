import SwiftUI
import AVKit

/// 通用媒体缩略图：所有相册网格统一走这里。
/// 安全约束：缩略图只走加密缩略图（temporaryPlainThumb，内存解密不落盘）；
/// 视频主密文是分块加密格式，绝不能用 CryptoManager.open 直接解——那必然失败。
/// 视频若无缩略图（如 finalizeTimed 导出的），显示视频占位，不强行解主密文。
struct MediaThumbView: View {
    let asset: MediaAsset
    var aspect: CGFloat = 1            // 1=正方形网格, 3/4=竖版网格
    var corner: CGFloat = 8
    var showsVideoBadge: Bool = true

    private var image: UIImage? {
        if let data = try? StorageManager.shared.temporaryPlainThumb(for: asset),
           let img = UIImage(data: data) { return img }
        // 照片可退回主密文（combined）；视频绝不在此解主密文。
        guard asset.kind != .video,
              let key = try? CryptoManager.shared.albumKey(for: asset.albumID, create: false),
              let raw = try? Data(contentsOf: StorageManager.shared.mediaURL(for: asset.encryptedFileName)),
              let plain = try? CryptoManager.shared.open(raw, using: key) else { return nil }
        return UIImage(data: plain)
    }

    var body: some View {
        ZStack {
            if let img = image {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(maxWidth: .infinity).aspectRatio(aspect, contentMode: .fill)
                    .clipped()
            } else {
                Rectangle().fill(Theme.surface2)
                    .overlay(Image(systemName: asset.kind == .video ? "video.fill" : "photo")
                        .foregroundColor(Theme.text2))
                    .aspectRatio(aspect, contentMode: .fill)
            }
            if asset.kind == .video && showsVideoBadge {
                Image(systemName: "play.circle.fill").font(.title2)
                    .foregroundColor(.white.opacity(0.9))
                    .shadow(radius: 2)
            }
        }
        .clipped().clipShape(RoundedRectangle(cornerRadius: corner))
    }
}

/// 通用全屏媒体查看器：照片完整比例显示（scaledToFit）+ 双击/捏合缩放，
/// 视频用 EncryptedResourceLoader 流式播放（不落盘）。左右翻页 + 页码。
struct MediaFullscreenView: View {
    let assets: [MediaAsset]
    @State var index: Int
    @Environment(\.dismiss) private var dismiss
    @State private var showingControls = true

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                TabView(selection: $index) {
                    ForEach(Array(assets.enumerated()), id: \.element.id) { i, asset in
                        MediaPage(asset: asset)
                            .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .ignoresSafeArea()

                VStack {
                    Spacer()
                    if assets.count > 1 {
                        Text("\(index + 1) / \(assets.count)")
                            .font(.caption).foregroundColor(.white.opacity(0.8))
                            .padding(.horizontal, 12).padding(.vertical, 5)
                            .background(Color.black.opacity(0.55)).clipShape(Capsule())
                            .padding(.bottom, 16)
                    }
                }
                .allowsHitTesting(false)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("关闭") { dismiss() }.foregroundColor(.white)
                }
                ToolbarItem(placement: .navigationBarTitle) {
                    Text(assets.indices.contains(index) ? (assets[index].caption ?? "影像") : "影像")
                        .foregroundColor(.white).font(.subheadline)
                }
            }
            .toolbarBackground(.black, for: .navigationBar)
        }
    }
}

/// 单页：视频播放器 / 照片可缩放视图
private struct MediaPage: View {
    let asset: MediaAsset
    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero

    var body: some View {
        ZStack {
            if asset.kind == .video {
                if let item = EncryptedResourceLoader.playerItem(for: asset) {
                    VideoPlayer(player: AVPlayer(playerItem: item))
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "video.fill").font(.system(size: 50)).foregroundColor(.white.opacity(0.6))
                        Text("视频加载失败").foregroundColor(.white.opacity(0.7))
                    }
                }
            } else if let img = fullImage {
                Image(uiImage: img)
                    .resizable().scaledToFit()   // 完整比例，绝不裁切
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { v in scale = max(1, min(5, v)) }
                            .onEnded { _ in if scale < 1 { scale = 1; offset = .zero } }
                    )
                    .simultaneousGesture(
                        TapGesture(count: 2).onEnded {
                            if scale > 1 { scale = 1; offset = .zero }
                            else { scale = 2.5 }
                        }
                    )
                    // 仅放大时接管拖拽平移；未放大时不拦截，保证 TabView 翻页正常。
                    .gesture(
                        DragGesture(minimumDistance: scale > 1 ? 0 : 1000)
                            .onChanged { v in if scale > 1 { offset = v.translation } }
                            .onEnded { _ in if scale <= 1 { offset = .zero } }
                    )
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "photo").font(.system(size: 50)).foregroundColor(.white.opacity(0.6))
                    Text("影像不可用").foregroundColor(.white.opacity(0.7))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }

    /// 照片主密文是 combined 格式，解密到内存（不落盘）；视频走上面的播放器。
    private var fullImage: UIImage? {
        guard asset.kind != .video,
              let key = try? CryptoManager.shared.albumKey(for: asset.albumID, create: false),
              let raw = try? Data(contentsOf: StorageManager.shared.mediaURL(for: asset.encryptedFileName)),
              let plain = try? CryptoManager.shared.open(raw, using: key) else { return nil }
        return UIImage(data: plain)
    }
}
