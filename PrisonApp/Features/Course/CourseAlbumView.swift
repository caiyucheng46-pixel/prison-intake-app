import SwiftUI
import AVKit

/// Course album: only assets created inside this course, read from the shared
/// encrypted vault. No system photo-picker, no external import — ever.
struct CourseAlbumView: View {
    let onBack: () -> Void
    @EnvironmentObject var albums: AlbumManager
    @StateObject private var course = CourseManager.shared
    @State private var filter: MediaKind? = nil
    @State private var preview: MediaAsset?

    private var all: [MediaAsset] {
        guard let s = course.session else { return [] }
        return albums.assets(in: s.albumID).filter { $0.checkItemID?.hasPrefix("course") == true }
    }
    private var shown: [MediaAsset] {
        guard let k = filter else { return all }
        return all.filter { $0.kind == k }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { onBack() } label: {
                        HStack(spacing: 4) { Image(systemName: "chevron.left"); Text("返回备课") }
                            .foregroundColor(Theme.accent)
                    }
                    Spacer()
                    Text("加密相册").font(.headline).foregroundColor(Theme.text)
                    Spacer()
                    Text("\(all.count) 项").font(.caption).foregroundColor(Theme.text2)
                }.padding()

                ScrollView(.horizontal) {
                    HStack {
                        FilterChip(title: "全部", active: filter == nil) { filter = nil }
                        FilterChip(title: "照片", active: filter == .photo) { filter = .photo }
                        FilterChip(title: "视频", active: filter == .video) { filter = .video }
                    }
                }.padding(.horizontal)

                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                        ForEach(shown) { a in
                            Button { preview = a } label: {
                                CourseThumb(asset: a)
                            }
                        }
                    }.padding()
                }
            }
        }
        .sheet(item: $preview) { a in
            CourseAssetPreview(asset: a)
        }
    }
}

struct CourseThumb: View {
    @EnvironmentObject var albums: AlbumManager
    let asset: MediaAsset
    var body: some View {
        ZStack {
            if let img = thumb {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                Rectangle().fill(Theme.surface2)
                Image(systemName: asset.kind == .video ? "video.fill" : "photo.fill")
                    .foregroundColor(Theme.text2)
            }
        }
        .frame(height: 110).clipped()
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
    private var thumb: UIImage? {
        guard let key = try? CryptoManager.shared.albumKey(for: asset.albumID),
              let d = try? CryptoManager.shared.open(
                  Data(contentsOf: StorageManager.shared.mediaURL(for: asset.encryptedFileName)), using: key
              ) else { return nil }
        return UIImage(data: d)
    }
}

struct CourseAssetPreview: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var albums: AlbumManager
    let asset: MediaAsset
    @State private var player: AVPlayer?
    @State private var image: UIImage?
    @State private var errorMessage = ""
    @State private var plainVideoURL: URL?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if asset.kind == .video {
                    if let player { VideoPlayer(player: player).ignoresSafeArea() }
                    else if !errorMessage.isEmpty { errorState }
                    else { ProgressView().tint(Theme.accent) }
                } else if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                } else if !errorMessage.isEmpty {
                    errorState
                } else {
                    ProgressView().tint(Theme.accent)
                }
            }
            .navigationTitle(asset.caption ?? "素材")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear { load() }
            .onDisappear {
                player?.pause(); player = nil
                if let u = plainVideoURL { try? FileManager.default.removeItem(at: u) }
                plainVideoURL = nil
            }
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
            if let item = EncryptedResourceLoader.playerItem(for: asset) {
                player = AVPlayer(playerItem: item); player?.play(); return
            }
            do {
                let plain = try StorageManager.shared.temporaryPlainURL(for: asset)
                plainVideoURL = plain
                player = AVPlayer(playerItem: AVPlayerItem(url: plain)); player?.play()
            } catch {
                errorMessage = "视频密文或密钥缺失（相册：\(asset.albumID)）"
            }
        } else {
            let enc = StorageManager.shared.mediaURL(for: asset.encryptedFileName)
            if FileManager.default.fileExists(atPath: enc.path),
               let key = try? CryptoManager.shared.albumKey(for: asset.albumID, create: false),
               let d = try? CryptoManager.shared.open(Data(contentsOf: enc), using: key),
               let img = UIImage(data: d) {
                image = img; return
            }
            if let t = try? StorageManager.shared.temporaryPlainThumb(for: asset),
               let img = UIImage(data: t) {
                image = img; return
            }
            errorMessage = "照片密文或密钥缺失（相册：\(asset.albumID)）"
        }
    }
}
