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

/// 发行集里的媒体缩略图（照片/视频首帧），推特式网格用。
/// 安全约束：缩略图始终走加密缩略图（thumbFileName，CryptoKit 单块封印），
/// 只在内存里解密成 UIImage，绝不写明文到磁盘；没有缩略图时才退回主密文，
/// 同样只解密到内存。全程不产生明文文件。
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
    private var secureThumb: UIImage? {
        if let data = try? StorageManager.shared.temporaryPlainThumb(for: asset),
           let img = UIImage(data: data) { return img }
        guard asset.kind != .video,
              let key = try? CryptoManager.shared.albumKey(for: asset.albumID, create: false),
              let raw = try? Data(contentsOf: StorageManager.shared.mediaURL(for: asset.encryptedFileName)),
              let plain = try? CryptoManager.shared.open(raw, using: key),
              let img = UIImage(data: plain) else { return nil }
        return img
    }
}

/// 数字格式化：1200 -> 1.2K
func XCount(_ n: Int) -> String {
    if n >= 1_000_000 { return String(format: "%.1fM", Double(n) / 1_000_000) }
    if n >= 1_000 { return String(format: "%.1fK", Double(n) / 1_000) }
    return "\(n)"
}
