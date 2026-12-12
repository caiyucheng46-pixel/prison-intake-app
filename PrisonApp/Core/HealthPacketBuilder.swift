import Foundation
import UIKit
import Security

/// 体检单打包器（健康体检中心 → 维兰德）。
///
/// 把体检报告影像打包为 .vdlhealth 文件，通过系统「打开方式」交给维兰德，
/// 维兰德解析后加密存入自己的沙箱。不走系统相册、不走网络。
///
/// 包格式（与维兰德 ExamSheetBridge 完全一致）：
///   magic "VDLHEALTH" (9B) | version UInt8(1) | manifestLen UInt32BE |
///   manifest JSON | imageCount UInt32BE | [len UInt32BE | jpeg]...
///
/// 特异性：manifest 的 source="tijian"、subjectRef=会话ID（唯一绑定本次体检）、
///   exportID 与一次性 nonce 随机生成。
/// 安全性：图片来自本机加密相册解密到内存；包只在临时目录短暂存在并加
///   文件保护；用户明确点击「送到维兰德」才生成；无网络出口；交接后安全擦除。
final class HealthPacketBuilder {

    static let shared = HealthPacketBuilder()
    private static let magic = Data("VDLHEALTH".utf8)
    private static let version: UInt8 = 1

    struct Manifest: Codable {
        var exportID: String
        var nonce: String
        var source: String
        var subjectRef: String
        var mediaCount: Int
        var createdAt: String
        var note: String?
    }

    private func freshNonce() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, 32, &bytes)
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// 生成 .vdlhealth 临时包。
    /// - Parameters:
    ///   - images: 报告影像（已解密到内存）
    ///   - subjectRef: 会话 ID，维兰德据此特异性绑定
    func build(images: [UIImage], subjectRef: String, note: String? = nil) throws -> URL {
        // E3: filter to valid JPEGs FIRST, then count what is actually written.
        let encoded: [Data] = images.prefix(20).compactMap { $0.jpegData(compressionQuality: 0.92) }
        guard !encoded.isEmpty else {
            throw NSError(domain: "HealthPacket", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "没有可打包的影像"])
        }

        let nonce = freshNonce()
        let manifest = Manifest(
            exportID: "TJHEX-" + nonce.prefix(10),
            nonce: nonce, source: "tijian", subjectRef: subjectRef,
            mediaCount: encoded.count,                    // E3: real count
            createdAt: ISO8601DateFormatter().string(from: Date()),
            note: note)

        var data = Data()
        data.append(Self.magic)
        data.append(Self.version)
        let md = try JSONEncoder().encode(manifest)
        var ml = UInt32(md.count).bigEndian
        data.append(Data(bytes: &ml, count: 4))
        data.append(md)
        var cnt = UInt32(encoded.count).bigEndian        // E3: real count
        data.append(Data(bytes: &cnt, count: 4))
        for jpg in encoded {
            var il = UInt32(jpg.count).bigEndian
            data.append(Data(bytes: &il, count: 4))
            data.append(jpg)
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(manifest.exportID).vdlhealth")
        try data.write(to: url, options: .atomic)

        // E1: protect the plaintext packet on disk (device-unlocked only).
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path
        )
        return url
    }

    /// E1: overwrite-then-delete instead of a plain removeItem.
    func cleanup(_ url: URL) {
        CryptoManager.shared.secureWipe(url)
    }
}
