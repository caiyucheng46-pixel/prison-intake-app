import SwiftUI

/// X (Twitter-style) palette — Twitter dark mode: near-black canvas, blue accent.
enum XTheme {
    static let bg = Color(uiColor: UIColor(hex: "#000000"))
    static let surface = Color(uiColor: UIColor(hex: "#16181C"))
    static let border = Color(uiColor: UIColor(hex: "#2F3336"))
    static let blue = Color(uiColor: UIColor(hex: "#1D9BF0"))
    static let text = Color(uiColor: UIColor(hex: "#E7E9EA"))
    static let text2 = Color(uiColor: UIColor(hex: "#71767B"))
    static let red = Color(uiColor: UIColor(hex: "#F91880"))
    static let green = Color(uiColor: UIColor(hex: "#00BA7C"))
    /// 天体教官方认证金标（推特金色认证色）
    static let gold = Color(uiColor: UIColor(hex: "#E2B719"))
}

/// 认证徽标：天体教官方=金标，星寰官方=蓝标，普通账号不显示。
struct XVerifiedBadge: View {
    let account: XAccount
    var size: CGFloat = 14
    var body: some View {
        let cult = XManager.shared.isVerified(account)
        Image(systemName: "checkmark.seal.fill")
            .font(.system(size: size))
            .foregroundColor(cult ? XTheme.gold : XTheme.blue)
            .accessibilityLabel(cult ? "官方认证（金标）" : "官方认证")
    }
}

/// 头像：从星寰相册 assetID 解密；没有则显示 handle 首字母圆形。
/// 可点击跳到个人主页。
struct XAvatar: View {
    let account: XAccount
    var size: CGFloat = 44
    var onTap: (() -> Void)? = nil

    var body: some View {
        Group {
            if let img = avatarImage {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(width: size, height: size).clipped()
                    .clipShape(Circle())
            } else {
                ZStack {
                    Circle().fill(XTheme.blue.opacity(0.25))
                    Text(String(account.displayName.first ?? "X"))
                        .font(.system(size: size * 0.42, weight: .bold))
                        .foregroundColor(XTheme.blue)
                }
                .frame(width: size, height: size)
            }
        }
        .contentShape(Circle())
        .onTapGesture { onTap?() }
        .accessibilityLabel("\(account.displayName) 的头像")
    }

    private var avatarImage: UIImage? {
        guard let id = account.avatarAssetID else { return nil }
        return AgencyManager.shared.imageForAsset(id)
    }
}

/// 横幅：从星寰相册 banner assetID 解密；没有用渐变。
struct XBanner: View {
    let account: XAccount
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let id = account.bannerAssetID, let img = AgencyManager.shared.imageForAsset(id) {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(height: 130).clipped()
            } else {
                LinearGradient(colors: [XTheme.blue.opacity(0.6), XTheme.bg],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .frame(height: 130)
            }
        }
    }
}

/// X 媒体图片加载：所有解密都只在内存里进行，绝不写明文到磁盘。
enum XMediaImage {
    /// 缩略图（推文网格用）：优先加密缩略图，退回照片主密文；视频无缩略图返回 nil。
    static func thumb(_ asset: MediaAsset) -> UIImage? {
        if let data = try? StorageManager.shared.temporaryPlainThumb(for: asset),
           let img = UIImage(data: data) { return img }
        guard asset.kind != .video,
              let key = try? CryptoManager.shared.albumKey(for: asset.albumID, create: false),
              let raw = try? Data(contentsOf: StorageManager.shared.mediaURL(for: asset.encryptedFileName)),
              let plain = try? CryptoManager.shared.open(raw, using: key) else { return nil }
        return UIImage(data: plain)
    }

    /// 全尺寸（全屏查看用）：解密照片主密文到内存，不落盘。
    /// 视频主密文是分块格式，不能整段 open，返回 nil（视频走流式播放器）。
    static func full(_ asset: MediaAsset) -> UIImage? {
        guard asset.kind != .video,
              let key = try? CryptoManager.shared.albumKey(for: asset.albumID, create: false),
              let raw = try? Data(contentsOf: StorageManager.shared.mediaURL(for: asset.encryptedFileName)),
              let plain = try? CryptoManager.shared.open(raw, using: key) else { return nil }
        return UIImage(data: plain)
    }
}

/// 发行集里的媒体缩略图（照片/视频首帧），推特式网格用。
/// 安全约束：缩略图始终走内存解密，绝不写明文到磁盘。
struct XMediaThumb: View {
    let asset: MediaAsset
    var body: some View {
        ZStack {
            if let img = secureThumb {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fill)
                    .clipped()
            } else {
                Rectangle().fill(XTheme.surface)
                    .overlay(Image(systemName: asset.kind == .video ? "video.fill" : "photo")
                        .foregroundColor(XTheme.text2))
            }
            if asset.kind == .video {
                Image(systemName: "play.circle.fill").font(.title)
                    .foregroundColor(.white.opacity(0.9))
            }
        }
        .clipped().clipShape(RoundedRectangle(cornerRadius: 8))
    }

    /// 1) 加密缩略图 -> 内存解密（首选，不落盘）
    /// 2) 照片主密文 combined -> 内存解密（缩略图缺失时兜底，不落盘）
    /// 视频缩略图在 finalize 时已生成；若确实没有，就显示占位，绝不为生成缩略图
    /// 去调用 temporaryPlainURL（那会把明文写进 Caches）。
    private var secureThumb: UIImage? { XMediaImage.thumb(asset) }
}

/// 推文媒体网格：仿真实 X 的布局。
/// 1 张：按原图比例完整显示（不裁切变形），限制最大高度；
/// 2 张：左右各半；3 张：左大右两小；4 张：2×2；>4：前 4 张 + 剩余遮罩。
struct XMediaGrid: View {
    let assets: [MediaAsset]
    let onTap: (MediaAsset) -> Void

    var body: some View {
        Group {
            switch assets.count {
            case 1:
                single(assets[0])
            case 2:
                HStack(spacing: 2) {
                    cell(assets[0]).frame(maxWidth: .infinity)
                    cell(assets[1]).frame(maxWidth: .infinity)
                }
            case 3:
                HStack(spacing: 2) {
                    cell(assets[0]).frame(maxWidth: .infinity)
                    VStack(spacing: 2) {
                        cell(assets[1]).frame(maxWidth: .infinity)
                        cell(assets[2]).frame(maxWidth: .infinity)
                    }.frame(maxWidth: .infinity)
                }
            default:
                let four = Array(assets.prefix(4))
                VStack(spacing: 2) {
                    HStack(spacing: 2) {
                        cell(four[0]).frame(maxWidth: .infinity)
                        cell(four[1]).frame(maxWidth: .infinity)
                    }
                    HStack(spacing: 2) {
                        cell(four[2]).frame(maxWidth: .infinity)
                        cellOverlay(four[3]).frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(XTheme.border, lineWidth: 1))
    }

    /// 单张：完整比例，不拉伸不裁切；用背景承载，图片 scaledToFit 居中。
    @ViewBuilder
    private func single(_ asset: MediaAsset) -> some View {
        Button { onTap(asset) } label: {
            ZStack {
                Rectangle().fill(XTheme.surface)
                if let img = XMediaImage.full(asset) ?? XMediaImage.thumb(asset) {
                    Image(uiImage: img).resizable().scaledToFit()
                } else if asset.kind == .video, let t = XMediaImage.thumb(asset) {
                    Image(uiImage: t).resizable().scaledToFit()
                } else {
                    Image(systemName: asset.kind == .video ? "video" : "photo")
                        .font(.largeTitle).foregroundColor(XTheme.text2)
                }
                if asset.kind == .video {
                    Image(systemName: "play.circle.fill").font(.title)
                        .foregroundColor(.white.opacity(0.92)).shadow(radius: 2)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: 420)          // 防止超长图撑爆信息流
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func cell(_ asset: MediaAsset) -> some View {
        Button { onTap(asset) } label: {
            XMediaThumb(asset: asset).aspectRatio(1, contentMode: .fill)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func cellOverlay(_ asset: MediaAsset) -> some View {
        Button { onTap(asset) } label: {
            ZStack {
                XMediaThumb(asset: asset).aspectRatio(1, contentMode: .fill)
                let extra = assets.count - 4
                if extra > 0 {
                    Color.black.opacity(0.5)
                    Text("+\(extra)").font(.title2.bold()).foregroundColor(.white)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

/// 数字格式化：1200 -> 1.2K
func XCount(_ n: Int) -> String {
    if n >= 1_000_000 { return String(format: "%.1fM", Double(n) / 1_000_000) }
    if n >= 1_000 { return String(format: "%.1fK", Double(n) / 1_000) }
    return "\(n)"
}
