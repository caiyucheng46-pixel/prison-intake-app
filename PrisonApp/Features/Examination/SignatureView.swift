import SwiftUI
import UIKit

struct SignatureCanvas: UIViewRepresentable {
    @Binding var strokes: [[CGPoint]]
    @Binding var hasInk: Bool

    func makeUIView(context: Context) -> UIView {
        let v = SignatureDrawView()
        v.backgroundColor = UIColor.clear
        v.onStroke = { pts in strokes.append(pts); hasInk = true }
        return v
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

final class SignatureDrawView: UIView {
    var onStroke: (([CGPoint]) -> Void)?
    private var current: [CGPoint] = []
    private var path = UIBezierPath()

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let p = touches.first?.location(in: self) else { return }
        current = [p]
        path = UIBezierPath()
        path.lineWidth = 3
        path.move(to: p)
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let p = touches.first?.location(in: self) else { return }
        current.append(p)
        path.addLine(to: p)
        setNeedsDisplay()
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        onStroke?(current); current = []
    }
    override func draw(_ rect: CGRect) {
        UIColor.white.setStroke()
        path.stroke()
    }
}

struct SignatureView: View {
    let albumID: String
    @EnvironmentObject var albums: AlbumManager
    @State private var strokes: [[CGPoint]] = []
    @State private var hasInk = false
    let onDone: (MediaAsset) -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("弹窗式真实签名确认").font(.title2.bold()).foregroundColor(Theme.text)
            Text("请在下方区域手写签名，未签名无法继续")
                .font(.subheadline).foregroundColor(Theme.text2)

            ZStack {
                Theme.surface2.clipShape(RoundedRectangle(cornerRadius: 16))
                SignatureCanvas(strokes: $strokes, hasInk: $hasInk).padding(8)
                if !hasInk { Text("在此签名").foregroundColor(Theme.text2.opacity(0.5)) }
                VStack {
                    Spacer()
                    Rectangle().fill(Theme.text2.opacity(0.3)).frame(height: 1)
                    Text("签名").font(.caption2).foregroundColor(Theme.text2)
                }
                .padding(.horizontal, 40).padding(.bottom, 20)
            }
            .frame(height: 280).padding(.horizontal, 20)

            HStack(spacing: 12) {
                Button("清除") { strokes = []; hasInk = false }
                    .foregroundColor(Theme.text2)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Theme.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                Button("确认签名并继续") { saveSignature() }
                    .primaryButton(disabled: !hasInk).disabled(!hasInk)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20)
        }
        .padding(.top, 20)
    }

    private func saveSignature() {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 600))
        let img = renderer.image { ctx in
            UIColor.black.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 1200, height: 600))
            UIColor.white.setStroke()
            let scale: CGFloat = 1200 / max(1, UIScreen.main.bounds.width - 40)
            for pts in strokes where pts.count > 1 {
                let p = UIBezierPath()
                p.lineWidth = 5
                p.move(to: CGPoint(x: pts[0].x * scale, y: pts[0].y * 2))
                for pt in pts.dropFirst() { p.addLine(to: CGPoint(x: pt.x * scale, y: pt.y * 2)) }
                p.stroke()
            }
        }
        guard let data = img.pngData(),
              var asset = try? VideoPipeline.shared.savePhoto(data: data, albumID: albumID, checkItemID: nil) else { return }
        asset.kind = .signature
        asset.caption = "知情同意签名"
        albums.commitAsset(asset)
        onDone(asset)
    }
}
