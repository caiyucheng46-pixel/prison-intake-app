import SwiftUI

@main
struct PrisonApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var auth = AuthManager.shared
    @StateObject private var albums = AlbumManager.shared
    @StateObject private var sync = NetworkSync.shared
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(auth)
                .environmentObject(albums)
                .environmentObject(sync)
                .preferredColorScheme(.dark)
                .overlay {
                    if phase != .active {
                        Color.black.ignoresSafeArea()
                            .overlay(Image(systemName: "lock.shield.fill")
                                .font(.system(size: 44)).foregroundColor(.white.opacity(0.6)))
                    }
                }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        StorageManager.shared.purgeTempDirectory()
        UIVisualEffectView.appearance().effect = nil
        return true
    }

    func applicationWillResignActive(_ application: UIApplication) {
        // Remove any decrypted plaintext temp files before the OS takes a
        // snapshot for the app switcher or a backup can run.
        StorageManager.shared.purgeTempDirectory()
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        StorageManager.shared.purgeTempDirectory()
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // Guided Access is system-controlled; we surface its state in the UI.
    }
}
