import Foundation
import UIKit
import CryptoKit

/// Builds the course long image: certificate header + teaching reflection +
/// personal display page + every PPT page. Encrypted into the shared vault.
final class CourseReportRenderer {
    static let shared = CourseReportRenderer()
    private let storage = StorageManager.shared
    private let crypto = CryptoManager.shared
    private let width: CGFloat = 1240
    private let pad: CGFloat = 72

    func render(session: CourseSession, docs: CourseDocuments) throws -> String {
        guard let key = try crypto.albumKey(for: session.albumID) else { throw RenderError.noKey }

        var pageImages: [UIImage] = []
        if let intro = session.slides.first(where: { $0.isIntro }) ?? session.slides.first {
            pageImages.append(renderSlide(intro, session: session, key: key, label: "个人展示页"))
        }
        for (i, slide) in session.slides.enumerated() where !slide.isIntro {
            pageImages.append(renderSlide(slide, session: session, key: key, label: "课件第 \(i + 1) 页"))
        }

        let reflectionH: CGFloat = 900
        let headerH: CGFloat = 260
        let totalH = headerH + reflectionH + pageImages.reduce(0) { $0 + $1.size.height + 48 } + 160
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
        let long = UIGraphicsImageRenderer(size: CGSize(width: width, height: totalH), format: fmt).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: width, height: totalH))
            // formal header
            UIColor(white: 0.10, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: width, height: headerH))
            docs.certificateTitle.draw(at: CGPoint(x: pad, y: 56), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 54), .foregroundColor: UIColor.white
            ])
            "课题：\(docs.topic)".draw(at: CGPoint(x: pad, y: 132), withAttributes: [
                .font: UIFont.systemFont(ofSize: 26), .foregroundColor: UIColor(white: 0.85, alpha: 1)
            ])
            "生成时间：\(DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short))"
                .draw(at: CGPoint(x: pad, y: 180), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 22), .foregroundColor: UIColor(white: 0.75, alpha: 1)
                ])

            var y = headerH + 40
            // reflection block
            "教学反思".draw(at: CGPoint(x: pad, y: y), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 36), .foregroundColor: UIColor(white: 0.12, alpha: 1)
            ])
            y += 56
            let latest = session.reflections.last
            let lines: [String] = [
                "教学亮点：\(latest?.strengths.isEmpty != false ? "未填写" : latest!.strengths)",
                "改进方向：\(latest?.improvements.isEmpty != false ? "未填写" : latest!.improvements)",
                "补充说明：\(latest?.notes.isEmpty != false ? "未填写" : latest!.notes)"
            ]
            for line in lines {
                line.draw(at: CGPoint(x: pad, y: y), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 26), .foregroundColor: UIColor.black
                ])
                y += 48
            }
            let prompt = docs.reflectionPrompts.joined(separator: "  ")
            "反思提示：\(prompt)".draw(at: CGPoint(x: pad, y: y + 20), withAttributes: [
                .font: UIFont.systemFont(ofSize: 20), .foregroundColor: UIColor.gray
            ])
            y += reflectionH - 56

            for img in pageImages {
                img.draw(at: CGPoint(x: pad, y: y))
                y += img.size.height + 48
            }
            docs.certificateFooter.draw(at: CGPoint(x: pad, y: totalH - 80), withAttributes: [
                .font: UIFont.systemFont(ofSize: 20), .foregroundColor: UIColor.gray
            ])
        }

        let id = "courselong-\(session.id)-\(Int(Date().timeIntervalSince1970))"
        guard let data = long.jpegData(compressionQuality: 0.92) else { throw RenderError.empty }
        try crypto.seal(data, using: key).write(to: storage.mediaURL(for: "\(id).enc"), options: .atomic)
        let asset = MediaAsset(
            id: id, albumID: session.albumID, kind: .reportLong,
            encryptedFileName: "\(id).enc", thumbFileName: nil, duration: nil,
            createdAt: Date(), checkItemID: "course-long", stepIndex: 0, segmentIndex: 0,
            caption: "性教育公开课教学长图"
        )
        try storage.saveCodable(asset, as: "asset.\(id)", albumID: session.albumID)
        return id
    }

    private func renderSlide(_ slide: CourseSlide, session: CourseSession, key: SymmetricKey, label: String) -> UIImage {
        let h: CGFloat = 700
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width - 2 * pad, height: h), format: fmt).image { ctx in
            let canvas = CGSize(width: width - 2 * pad - 48, height: h - 120)
            UIColor(hex: slide.backgroundHex.isEmpty ? "#FFFFFF" : slide.backgroundHex).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width - 2 * pad, height: h))
            UIColor(white: 0.8, alpha: 1).setStroke()
            UIBezierPath(rect: CGRect(x: 0, y: 0, width: width - 2 * pad, height: h)).stroke()
            label.draw(at: CGPoint(x: 24, y: 18), withAttributes: [
                .font: UIFont.systemFont(ofSize: 20), .foregroundColor: UIColor.gray
            ])
            ctx.cgContext.saveGState()
            ctx.cgContext.translateBy(x: 24, y: 100)
            if slide.elements.isEmpty {
                (slide.title.isEmpty ? "（无标题）" : slide.title).draw(at: .zero, withAttributes: [
                    .font: UIFont.boldSystemFont(ofSize: 36), .foregroundColor: UIColor.black
                ])
                var y: CGFloat = 56
                for line in slide.text.split(separator: "\n").prefix(8) {
                    String(line).draw(at: CGPoint(x: 0, y: y), withAttributes: [
                        .font: UIFont.systemFont(ofSize: 24), .foregroundColor: UIColor.darkGray
                    ])
                    y += 36
                }
            } else {
                for el in slide.elements.sorted(by: { $0.z < $1.z }) {
                    let r = CGRect(x: el.x * canvas.width, y: (1 - el.y - el.h) * canvas.height,
                                   width: el.w * canvas.width, height: el.h * canvas.height)
                    switch el.kind {
                    case .text:
                        let style = NSMutableParagraphStyle()
                        style.alignment = el.align == 0 ? .left : (el.align == 1 ? .center : .right)
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: el.bold ? UIFont.boldSystemFont(ofSize: el.fontSize) : UIFont.systemFont(ofSize: el.fontSize),
                            .foregroundColor: UIColor(hex: el.colorHex), .paragraphStyle: style
                        ]
                        NSString(string: el.text).draw(in: r, withAttributes: attrs)
                    case .image, .video:
                        if let id = el.assetID, let a = albumsAsset(id, session, key),
                           let d = try? crypto.open(Data(contentsOf: storage.mediaURL(for: a.encryptedFileName)), using: key),
                           let img = UIImage(data: d) {
                            img.draw(in: r)
                        } else {
                            UIColor.gray.withAlphaComponent(0.2).setFill(); ctx.fill(r)
                        }
                    }
                }
            }
            ctx.cgContext.restoreGState()
        }
    }

    private func albumsAsset(_ id: String, _ session: CourseSession, _ key: SymmetricKey) -> MediaAsset? {
        guard let d = try? storage.loadCodable(MediaAsset.self, name: "asset.\(id)", albumID: session.albumID) else { return nil }
        return d
    }

    enum RenderError: Error { case noKey, empty }
}
