import SwiftUI
import AVKit

struct AssetDetailView: View {
    @EnvironmentObject var albums: AlbumManager
    let asset: MediaAsset
    @State private var player: AVPlayer?
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if asset.kind == .video {
                if let player {
                    VideoPlayer(player: player).ignoresSafeArea()
                } else {
                    ProgressView().tint(Theme.accent)
                }
            } else if let image {
                ZoomableImageView(image: image)
            } else {
                ProgressView().tint(Theme.accent)
            }
        }
        .navigationTitle(asset.caption ?? (asset.kind == .video ? "视频" : "照片"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { load() }
        .onDisappear { player?.pause(); player = nil }
    }

    private func load() {
        if asset.kind == .video {
            player = EncryptedResourceLoader.playerItem(for: asset).map { AVPlayer(playerItem: $0) }
            player?.play()
        } else {
            guard let key = try? CryptoManager.shared.albumKey(for: asset.albumID, create: false),
                  let data = try? CryptoManager.shared.open(
                    Data(contentsOf: StorageManager.shared.mediaURL(for: asset.encryptedFileName)), using: key
                  ) else { return }
            image = UIImage(data: data)
        }
    }
}

struct ZoomableImageView: View {
    let image: UIImage
    @State private var scale: CGFloat = 1
    var body: some View {
        Image(uiImage: image)
            .resizable().scaledToFit()
            .scaleEffect(scale)
            .gesture(
                MagnificationGesture().onChanged { scale = $0 }
                    .onEnded { _ in withAnimation { scale = max(1, min(scale, 4)) } }
            )
            .onTapGesture(count: 2) { withAnimation { scale = scale > 1 ? 1 : 2 } }
    }
}
