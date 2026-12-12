import Foundation
import UIKit
import AVFoundation
import CryptoKit

enum ReportRenderError: Error { case emptyReport }

/// Renders the doctor's report into one long image and several short images.
/// Short images are produced by slicing the *source sections* (not by
/// cropping the long image), so a section is never cut in half.
final class ReportRenderer {

    static let shared = ReportRenderer()
    private let crypto = CryptoManager.shared
    private let storage = StorageManager.shared

    private let width: CGFloat = 1242
    private let pad: CGFloat = 72
    private let sectionGap: CGFloat = 48

    func render(report: ExamReport, session: ExamSession, albumID: String) throws -> ExamReport {
        guard let key = try crypto.albumKey(for: albumID) else { throw ReportRenderError.emptyReport }

        let sections = buildSections(report: report, session: session, albumID: albumID, key: key)
        guard !sections.isEmpty else { throw ReportRenderError.emptyReport }

        let header = renderCertificateHeader(report: report, session: session, albumID: albumID, key: key)
        let headerH = header.size.height
        var totalHeight: CGFloat = headerH + 40
        for s in sections { totalHeight += s.image.size.height + sectionGap }
        totalHeight += 160

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let long = UIGraphicsImageRenderer(size: CGSize(width: width, height: totalHeight), format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: totalHeight))
            header.draw(at: CGPoint(x: 0, y: 0))

            var y: CGFloat = headerH + 40
            for s in sections {
                s.image.draw(at: CGPoint(x: pad, y: y))
                y += s.image.size.height + sectionGap
            }
            drawFooter(ctx: ctx, width: width, y: totalHeight - 120)
        }

        let longID = "reportlong-\(report.id)"
        let longName = "\(longID).enc"
        guard let longData = long.jpegData(compressionQuality: 0.92) else { throw ReportRenderError.emptyReport }
        try crypto.seal(longData, using: key).write(to: storage.mediaURL(for: longName), options: .atomic)
        let longAsset = MediaAsset(
            id: longID, albumID: albumID, kind: .reportLong,
            encryptedFileName: longName, thumbFileName: nil, duration: nil,
            createdAt: Date(), checkItemID: nil, stepIndex: 0, segmentIndex: 0, caption: "报告长图"
        )
        try storage.saveCodable(longAsset, as: "asset.\(longID)", albumID: albumID)

        var shortIDs: [String] = []
        // First short image is the formal header (personal info + face + nude frames).
        let headerID = "reportshort-\(report.id)-header"
        let headerName = "\(headerID).enc"
        if let hd = header.jpegData(compressionQuality: 0.9) {
            try crypto.seal(hd, using: key).write(to: storage.mediaURL(for: headerName), options: .atomic)
            let ha = MediaAsset(
                id: headerID, albumID: albumID, kind: .reportShort,
                encryptedFileName: headerName, thumbFileName: nil, duration: nil,
                createdAt: Date(), checkItemID: nil, stepIndex: 0, segmentIndex: -1,
                caption: "个人信息与身份核验"
            )
            try storage.saveCodable(ha, as: "asset.\(headerID)", albumID: albumID)
            shortIDs.append(headerID)
        }
        for (i, s) in sections.enumerated() {
            let sid = "reportshort-\(report.id)-\(i)"
            let sname = "\(sid).enc"
            guard let d = s.image.jpegData(compressionQuality: 0.9) else { continue }
            try crypto.seal(d, using: key).write(to: storage.mediaURL(for: sname), options: .atomic)
            let a = MediaAsset(
                id: sid, albumID: albumID, kind: .reportShort,
                encryptedFileName: sname, thumbFileName: nil, duration: nil,
                createdAt: Date(), checkItemID: s.itemID, stepIndex: i, segmentIndex: i,
                caption: s.title
            )
            try storage.saveCodable(a, as: "asset.\(sid)", albumID: albumID)
            shortIDs.append(sid)
        }

        var result = report
        result.longImageID = longAsset.id
        result.shortImageIDs = shortIDs
        return result
    }

    // MARK: - Sections

    private struct Section {
        let image: UIImage
        let title: String
        let itemID: String
    }

    private func buildSections(
        report: ExamReport, session: ExamSession, albumID: String, key: SymmetricKey
    ) -> [Section] {
        var sections: [Section] = []

        for entry in report.entries {
            var frames: [UIImage] = []
            for fid in entry.frameAssetIDs {
                guard let a = loadAsset(id: fid, albumID: albumID) else { continue }
                if a.kind == .photo {
                    if let d = try? crypto.open(
                        Data(contentsOf: storage.mediaURL(for: a.encryptedFileName)), using: key
                    ), let img = UIImage(data: d) { frames.append(img) }
                } else if let img = frameFrom(videoID: fid, albumID: albumID, key: key) {
                    frames.append(img)
                }
            }
            sections.append(Section(
                image: renderEntry(entry: entry, frames: frames),
                title: entry.itemName, itemID: entry.checkItemID
            ))
        }
        return sections
    }

    private func loadAsset(id: String, albumID: String) -> MediaAsset? {
        try? StorageManager.shared.loadCodable(MediaAsset.self, name: "asset.\(id)", albumID: albumID)
    }

    private func frameFrom(videoID: String, albumID: String, key: SymmetricKey) -> UIImage? {
        guard let a = loadAsset(id: videoID, albumID: albumID), a.kind == .video else { return nil }
        let plain = storage.tempURL(for: "frame-\(UUID().uuidString).mp4")
        do {
            try crypto.decryptFile(
                at: storage.mediaURL(for: a.encryptedFileName), to: plain, key: key
            )
            let asset = AVAsset(url: plain)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 480, height: 480)
            let t = CMTime(seconds: min(2, asset.duration.seconds), preferredTimescale: 600)
            let cg = try gen.copyCGImage(at: t, actualTime: nil)
            crypto.secureWipe(plain)
            return UIImage(cgImage: cg)
        } catch {
            crypto.secureWipe(plain)
            return nil
        }
    }

    // MARK: - Drawing

    private func reportAssets(albumID: String, key: SymmetricKey) -> [MediaAsset] {
        guard let albums = try? storage.loadCodable([ExamAlbum].self, name: "albums"),
              let target = albums.first(where: { $0.id == albumID }) else { return [] }
        return target.assetIDs.compactMap { id in
            try? storage.loadCodable(MediaAsset.self, name: "asset.\(id)", albumID: albumID)
        }
    }

    private func renderPersonalInfo(info: PersonalInfo, session: ExamSession) -> UIImage {
        let innerW = width - pad * 2
        let h: CGFloat = 560
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: innerW, height: h))
        return renderer.image { ctx in
            UIColor(white: 0.96, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: innerW, height: h))
            "个人信息".draw(at: CGPoint(x: 32, y: 24), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 34)
            ])
            let f = DateFormatter(); f.dateFormat = "yyyy年MM月dd日 HH:mm"
            let rows = [
                "姓名：\(info.fullName)",
                "性别：\(info.gender)    出生日期：\(info.birthDate.formatted(date: .abbreviated, time: .omitted))",
                "证件号码：\(info.idNumber)",
                "联系电话：\(info.phone)",
                "身高：\(info.height) cm    体重：\(info.weight) kg",
                "过敏史：\(info.allergies.isEmpty ? "无" : info.allergies)",
                "备注：\(info.notes.isEmpty ? "无" : info.notes)",
                "知情同意签署：\(session.consentSignedAt.map { f.string(from: $0) } ?? "未签署")",
            ]
            for (i, row) in rows.enumerated() {
                row.draw(at: CGPoint(x: 32, y: 84 + CGFloat(i) * 52), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 28), .foregroundColor: UIColor.darkText
                ])
            }
        }
    }

    private func renderIdentity(face: UIImage?, nude: [MediaAsset], key: SymmetricKey, albumID: String) -> UIImage {
        let innerW = width - pad * 2
        let imgW: CGFloat = 260
        let cols = 4
        let gap: CGFloat = (innerW - 64 - imgW * CGFloat(cols)) / CGFloat(cols - 1)
        let h: CGFloat = 520
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: innerW, height: h))
        return renderer.image { ctx in
            UIColor(white: 0.96, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: innerW, height: h))
            "身份与影像核验".draw(at: CGPoint(x: 32, y: 24), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 34)
            ])
            var cells: [(String, UIImage?)] = [("正脸照片", face)]
            for (i, a) in nude.prefix(3).enumerated() {
                var img: UIImage?
                if let d = try? crypto.open(
                    Data(contentsOf: storage.mediaURL(for: a.encryptedFileName)), using: key
                ) { img = UIImage(data: d) }
                cells.append(("\(a.checkItemID ?? "检查")-\(i + 1)", img))
            }
            for (i, cell) in cells.enumerated() {
                let x: CGFloat = 32 + CGFloat(i) * (imgW + gap)
                if let img = cell.1 {
                    img.draw(in: CGRect(x: x, y: 96, width: imgW, height: 340))
                } else {
                    UIColor(white: 0.88, alpha: 1).setFill()
                    ctx.fill(CGRect(x: x, y: 96, width: imgW, height: 340))
                }
                cell.0.draw(at: CGPoint(x: x, y: 448), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 22), .foregroundColor: UIColor.darkGray
                ])
            }
        }
    }

    /// Formal document header: agency title, report number, personal
    /// information table, face photo and nude verification frames — all in
    /// the top block, ahead of the doctor's per-item entries.
    private func renderCertificateHeader(
        report: ExamReport, session: ExamSession, albumID: String, key: SymmetricKey
    ) -> UIImage {
        let w = width
        let h: CGFloat = 1520
        var format = UIGraphicsImageRendererFormat(); format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format)

        var face: UIImage?
        var nude: [UIImage] = []
        let effectiveInfo = report.subjectInfo ?? session.personalInfo
        if let info = effectiveInfo,
           let id = info.facePhotoID, let a = loadAsset(id: id, albumID: albumID),
           let d = try? crypto.open(Data(contentsOf: storage.mediaURL(for: a.encryptedFileName)), using: key) {
            face = UIImage(data: d)
        }
        let all = reportAssets(albumID: albumID, key: key)
        let chosen: [MediaAsset]
        if !report.verificationPhotoIDs.isEmpty {
            chosen = report.verificationPhotoIDs.compactMap { id in all.first { $0.id == id } }
        } else {
            chosen = all.filter { $0.kind == .photo && $0.checkItemID != nil }
        }
        for a in chosen {
            if let d = try? crypto.open(Data(contentsOf: storage.mediaURL(for: a.encryptedFileName)), using: key),
               let img = UIImage(data: d) { nude.append(img) }
        }

        return renderer.image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            UIColor(white: 0.55, alpha: 1).setStroke()
            let border = UIBezierPath(rect: CGRect(x: 24, y: 24, width: w - 48, height: h - 48))
            border.lineWidth = 3; border.stroke()
            UIColor(white: 0.78, alpha: 1).setStroke()
            let inner = UIBezierPath(rect: CGRect(x: 34, y: 34, width: w - 68, height: h - 68))
            inner.lineWidth = 1.5; inner.stroke()

            UIColor(white: 0.10, alpha: 1).setFill()
            ctx.fill(CGRect(x: 34, y: 34, width: w - 68, height: 210))
            "维兰德健康管理中心".draw(at: CGPoint(x: 72, y: 60), withAttributes: [
                .font: UIFont.systemFont(ofSize: 26, weight: .medium),
                .foregroundColor: UIColor(white: 0.75, alpha: 1)
            ])
            "健 康 体 检 报 告".draw(at: CGPoint(x: 72, y: 96), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 62), .foregroundColor: UIColor.white
            ])
            let f = DateFormatter(); f.dateFormat = "yyyy年MM月dd日 HH:mm"
            "报告编号：\(report.id.prefix(12).uppercased())".draw(at: CGPoint(x: 72, y: 174), withAttributes: [
                .font: UIFont.systemFont(ofSize: 24), .foregroundColor: UIColor(white: 0.8, alpha: 1)
            ])
            "出具时间：\(f.string(from: report.createdAt))".draw(at: CGPoint(x: w - 620, y: 174), withAttributes: [
                .font: UIFont.systemFont(ofSize: 24), .foregroundColor: UIColor(white: 0.8, alpha: 1)
            ])

            "一、受检人基本信息".draw(at: CGPoint(x: 72, y: 286), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 32), .foregroundColor: UIColor(white: 0.12, alpha: 1)
            ])

            let tableY: CGFloat = 336
            let tableH: CGFloat = 500
            UIColor(white: 0.97, alpha: 1).setFill()
            ctx.fill(CGRect(x: 72, y: tableY, width: w - 144, height: tableH))
            UIColor(white: 0.75, alpha: 1).setStroke()
            let tbl = UIBezierPath(rect: CGRect(x: 72, y: tableY, width: w - 144, height: tableH))
            tbl.lineWidth = 1.5; tbl.stroke()

            let info = report.subjectInfo ?? session.personalInfo
            let rows: [(String, String)] = [
                ("姓　　名", info?.fullName ?? "—"),
                ("性　　别", info?.gender ?? "—"),
                ("出生日期", info.map { $0.birthDate.formatted(date: .abbreviated, time: .omitted) } ?? "—"),
                ("证件号码", info?.idNumber ?? "—"),
                ("联系电话", info?.phone ?? "—"),
                ("身　　高", info.map { "\($0.height) cm" } ?? "—"),
                ("体　　重", info.map { "\($0.weight) kg" } ?? "—"),
                ("过敏病史", (info?.allergies.isEmpty ?? true) ? "无" : info!.allergies),
                ("备　　注", (info?.notes.isEmpty ?? true) ? "无" : info!.notes),
            ]
            let labelFont = UIFont.systemFont(ofSize: 25, weight: .medium)
            let valueFont = UIFont.systemFont(ofSize: 26)
            let rowH: CGFloat = 50
            for (i, row) in rows.enumerated() {
                let y = tableY + 20 + CGFloat(i) * rowH
                row.0.draw(at: CGPoint(x: 92, y: y), withAttributes: [
                    .font: labelFont, .foregroundColor: UIColor.darkGray
                ])
                row.1.draw(at: CGPoint(x: 300, y: y), withAttributes: [
                    .font: valueFont, .foregroundColor: UIColor.black
                ])
            }
            UIColor(white: 0.82, alpha: 1).setFill()
            ctx.fill(CGRect(x: 780, y: tableY + 12, width: 1.5, height: tableH - 24))

            let photoRect = CGRect(x: 820, y: tableY + 24, width: 250, height: 320)
            if let face {
                face.draw(in: photoRect)
            } else {
                UIColor(white: 0.9, alpha: 1).setFill(); ctx.fill(photoRect)
                "正脸照缺失".draw(at: CGPoint(x: 848, y: tableY + 170), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 22), .foregroundColor: UIColor.gray
                ])
            }
            UIColor(white: 0.4, alpha: 1).setStroke()
            let ph = UIBezierPath(rect: photoRect); ph.lineWidth = 2; ph.stroke()
            "正脸照片".draw(at: CGPoint(x: 890, y: tableY + 352), withAttributes: [
                .font: UIFont.systemFont(ofSize: 22), .foregroundColor: UIColor.darkGray
            ])
            "签署时间：\(session.consentSignedAt.map { f.string(from: $0) } ?? "未签署")".draw(
                at: CGPoint(x: 820, y: tableY + 400), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 20), .foregroundColor: UIColor.darkGray
                ])

            "二、身份与影像核验".draw(at: CGPoint(x: 72, y: 880), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 32), .foregroundColor: UIColor(white: 0.12, alpha: 1)
            ])
            let imgY: CGFloat = 930
            let thumbW: CGFloat = 350
            let thumbH: CGFloat = 470
            let gap: CGFloat = 40
            var cells: [(String, UIImage?)] = [("正脸照片", face)]
            for (i, img) in nude.prefix(3).enumerated() { cells.append(("裸体核验 · \(i + 1)", img)) }
            for (i, cell) in cells.prefix(4).enumerated() {
                let x = 72 + CGFloat(i) * (thumbW + gap)
                let rect = CGRect(x: x, y: imgY, width: thumbW, height: thumbH)
                if let img = cell.1 { img.draw(in: rect) }
                else { UIColor(white: 0.92, alpha: 1).setFill(); ctx.fill(rect) }
                UIColor(white: 0.55, alpha: 1).setStroke()
                let bp = UIBezierPath(rect: rect); bp.lineWidth = 1.5; bp.stroke()
                cell.0.draw(at: CGPoint(x: x + 80, y: imgY + thumbH + 12), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 22), .foregroundColor: UIColor.darkGray
                ])
            }
            "说明：以上影像均为本次检查现场采集，经本机加密存储，仅用于本次健康体检报告核验。".draw(
                at: CGPoint(x: 72, y: imgY + thumbH + 56), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 21), .foregroundColor: UIColor.gray
                ])
        }
    }

    private func drawHeader(ctx: UIGraphicsImageRendererContext, report: ExamReport, session: ExamSession, width: CGFloat) {
        UIColor(white: 0.07, alpha: 1).setFill()
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: 280))
        "体检报告".draw(at: CGPoint(x: pad, y: 70), withAttributes: [
            .font: UIFont.boldSystemFont(ofSize: 64), .foregroundColor: UIColor.white
        ])
        let f = DateFormatter(); f.dateFormat = "yyyy年MM月dd日 HH:mm"
        "检查时间：\(f.string(from: session.startTime))".draw(at: CGPoint(x: pad, y: 160), withAttributes: [
            .font: UIFont.systemFont(ofSize: 30), .foregroundColor: UIColor.white.withAlphaComponent(0.8)
        ])
        "报告编号：\(report.id.prefix(12))".draw(at: CGPoint(x: pad, y: 210), withAttributes: [
            .font: UIFont.systemFont(ofSize: 26), .foregroundColor: UIColor.white.withAlphaComponent(0.7)
        ])
    }

    private func drawFooter(ctx: UIGraphicsImageRendererContext, width: CGFloat, y: CGFloat) {
        "本报告由本机生成 · 数据加密存储 · 不构成医疗诊断".draw(
            at: CGPoint(x: pad, y: y), withAttributes: [
                .font: UIFont.systemFont(ofSize: 24), .foregroundColor: UIColor.gray
            ]
        )
    }

    private func renderIdentity(frames: [UIImage], info: PersonalInfo?) -> UIImage {
        let h: CGFloat = 460
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width - pad * 2, height: h))
        return renderer.image { ctx in
            UIColor(white: 0.96, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width - pad * 2, height: h))
            "身份核验影像".draw(at: CGPoint(x: 32, y: 24), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 34)
            ])
            if let info {
                "姓名：\(info.fullName)   性别：\(info.gender)   证件：\(info.idNumber)".draw(
                    at: CGPoint(x: 32, y: 74), withAttributes: [.font: UIFont.systemFont(ofSize: 26)]
                )
            }
            let labels = ["正脸照", "穿着展示", "真人核验"]
            let imgW: CGFloat = 260
            let gap: CGFloat = (width - pad * 2 - 64 - imgW * 3) / 2
            for (i, img) in frames.prefix(3).enumerated() {
                let x: CGFloat = 32 + CGFloat(i) * (imgW + gap)
                let rect = CGRect(x: x, y: 120, width: imgW, height: 300)
                img.draw(in: rect)
                labels[i].draw(at: CGPoint(x: x, y: 430), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 22), .foregroundColor: UIColor.darkGray
                ])
            }
        }
    }

    private func renderEntry(entry: ReportEntry, frames: [UIImage]) -> UIImage {
        let textH: CGFloat = 260
        let imgH: CGFloat = frames.isEmpty ? 0 : 340
        let total = textH + imgH + 40
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width - pad * 2, height: total))
        return renderer.image { ctx in
            UIColor(white: 0.98, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width - pad * 2, height: total))
            entry.itemName.draw(at: CGPoint(x: 32, y: 24), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 36)
            ])
            wrapText("检查情况：\(entry.findings)", at: CGPoint(x: 32, y: 80), width: width - pad * 2 - 64, font: .systemFont(ofSize: 26))
            wrapText("处理建议：\(entry.recommendation)", at: CGPoint(x: 32, y: 150), width: width - pad * 2 - 64, font: .systemFont(ofSize: 26))

            let imgW: CGFloat = 280
            let gap: CGFloat = 20
            for (i, img) in frames.prefix(3).enumerated() {
                let x: CGFloat = 32 + CGFloat(i) * (imgW + gap)
                img.draw(in: CGRect(x: x, y: textH, width: imgW, height: imgH - 20))
            }
        }
    }

    private func wrapText(_ text: String, at point: CGPoint, width: CGFloat, font: UIFont) {
        var y = point.y
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.darkText]
        for line in text.split(separator: "\n") {
            var current = ""
            for ch in line {
                let test = current + String(ch)
                if test.size(withAttributes: attrs).width > width, !current.isEmpty {
                    current.draw(at: CGPoint(x: point.x, y: y), withAttributes: attrs)
                    y += font.lineHeight + 6
                    current = String(ch)
                } else { current = test }
            }
            if !current.isEmpty {
                current.draw(at: CGPoint(x: point.x, y: y), withAttributes: attrs)
                y += font.lineHeight + 6
            }
        }
    }
}
