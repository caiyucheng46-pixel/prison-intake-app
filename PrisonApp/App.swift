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
        // 删除 App 只会清沙盒，Keychain 默认跨卸载保留。若沙盒已空但 Keychain
        // 还留着旧 key，说明是删除后重装，清掉孤儿密钥，保证删除=彻底清除。
        if !StorageManager.shared.vaultHasData() && !KeychainManager.shared.allAccounts().isEmpty {
            KeychainManager.shared.deleteAll()
        }
        // 找回历史上"拍了但没进相册 roster"的影像（密文/索引/key 都在，
        // 只是 assetID 没登记）。启动即补登，草稿相册与管理端都能重新看到。
        AlbumManager.shared.recoverOrphanAssets()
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
