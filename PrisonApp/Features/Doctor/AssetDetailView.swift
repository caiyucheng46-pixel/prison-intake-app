import SwiftUI
import AVKit

struct AssetDetailView: View {
    @EnvironmentObject var albums: AlbumManager
    let asset: MediaAsset
    @State private var player: AVPlayer?
    @State private var image: UIImage?
    @State private var errorMessage = ""
    @State private var plainVideoURL: URL?

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if asset.kind == .video {
                if let player {
                    VideoPlayer(player: player).ignoresSafeArea()
                } else if !errorMessage.isEmpty {
                    errorState
                } else {
                    ProgressView().tint(Theme.accent)
                }
            } else if let image {
                ZoomableImageView(image: image)
            } else if !errorMessage.isEmpty {
                errorState
            } else {
                ProgressView().tint(Theme.accent)
            }
        }
        .navigationTitle(asset.caption ?? (asset.kind == .video ? "视频" : "照片"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { load() }
        .onDisappear {
            player?.pause()
            player = nil
            if let u = plainVideoURL { try? FileManager.default.removeItem(at: u) }
            plainVideoURL = nil
        }
    }

    private var errorState: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle").font(.system(size: 44)).foregroundColor(Theme.danger)
            Text("无法打开影像").font(.headline).foregroundColor(Theme.text)
            Text(errorMessage).font(.caption).foregroundColor(Theme.text2)
                .multilineTextAlignment(.center).padding(.horizontal, 30)
        }
    }

    private func load() {
        if asset.kind == .video {
            loadVideo()
        } else {
            loadPhoto()
        }
    }

    // MARK: - Photo: full decrypt first, thumbnail decrypt as fallback
    private func loadPhoto() {
        let enc = StorageManager.shared.mediaURL(for: asset.encryptedFileName)
        let fileExists = FileManager.default.fileExists(atPath: enc.path)
        let keyOK = (try? CryptoManager.shared.albumKey(for: asset.albumID, create: false)) != nil
        if fileExists,
           let key = try? CryptoManager.shared.albumKey(for: asset.albumID, create: false),
           let data = try? CryptoManager.shared.open(Data(contentsOf: enc), using: key),
           let img = UIImage(data: data) {
            image = img
            return
        }
        // Fallback: the thumbnail is a smaller combined blob on the same key;
        // it is the exact path the album grid used successfully.
        if let t = try? StorageManager.shared.temporaryPlainThumb(for: asset),
           let img = UIImage(data: t) {
            image = img
            return
        }
        errorMessage = "主图文件:\(fileExists ? "有" : "无") 密钥:\(keyOK ? "有" : "无") 相册:\(asset.albumID) 文件:\(asset.encryptedFileName)"
    }

    // MARK: - Video: streaming loader first, whole-file decrypt as fallback
    private func loadVideo() {
        if let item = EncryptedResourceLoader.playerItem(for: asset) {
            player = AVPlayer(playerItem: item)
            player?.play()
            return
        }
        // Fallback: decrypt the whole encrypted file into a short-lived temp
        // file and play it with a plain AVPlayerItem (no custom scheme).
        do {
            let plain = try StorageManager.shared.temporaryPlainURL(for: asset)
            plainVideoURL = plain
            player = AVPlayer(playerItem: AVPlayerItem(url: plain))
            player?.play()
        } catch {
            let enc = StorageManager.shared.mediaURL(for: asset.encryptedFileName)
            let fileExists = FileManager.default.fileExists(atPath: enc.path)
            let keyOK = (try? CryptoManager.shared.albumKey(for: asset.albumID, create: false)) != nil
            errorMessage = "视频文件:\(fileExists ? "有" : "无") 密钥:\(keyOK ? "有" : "无") 相册:\(asset.albumID) 文件:\(asset.encryptedFileName)"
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
