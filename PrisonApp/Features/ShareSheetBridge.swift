import SwiftUI
import UIKit

/// E2: presents UIActivityViewController from inside its own hosting
/// controller instead of reaching for window.rootViewController (which is
/// usually already presenting a sheet and would reject a second present).
struct ShareSheetBridge: UIViewControllerRepresentable {
    let items: [Any]
    let onFinish: () -> Void

    func makeUIViewController(context: Context) -> UIViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.completionWithItemsHandler = { _, _, _, _ in onFinish() }
        return vc
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}
