import Foundation
import Security

enum KeychainError: Error {
    case unexpectedStatus(OSStatus)
    case notFound
}

/// Minimal, hardened Keychain wrapper. All keys are stored with
/// kSecAttrAccessibleWhenUnlockedThisDeviceOnly (never syncs, never migrates).
final class KeychainManager {

    static let shared = KeychainManager()
    private let service = "com.local.tijian.secure"

    private init() {}

    private func baseQuery(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
    }

    func save(_ data: Data, for key: String) throws {
        var q = baseQuery(key)
        q[kSecValueData as String] = data

        let status = SecItemAdd(q as CFDictionary, nil)
        if status == errSecDuplicateItem {
            let attrs: [String: Any] = [kSecValueData as String: data]
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: key,
            ]
            let u = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
            guard u == errSecSuccess else { throw KeychainError.unexpectedStatus(u) }
        } else if status != errSecSuccess {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func load(_ key: String) throws -> Data? {
        var q = baseQuery(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw KeychainError.unexpectedStatus(status) }
        return item as? Data
    }

    func delete(_ key: String) throws {
        let q = baseQuery(key)
        let status = SecItemDelete(q as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func exists(_ key: String) -> Bool {
        var q = baseQuery(key)
        q[kSecReturnData as String] = false
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        return SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess
    }

    /// 枚举本服务下所有 keychain 条目的 account 名（如 album.key.<id>）。
    /// 用于找回那些相册从未登记、但拍摄时已生成过 key 的历史资产。
    func allAccounts() -> [String] {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let arr = item as? [[String: Any]] else { return [] }
        return arr.compactMap { $0[kSecAttrAccount as String] as? String }
    }

    /// 所有 album.key.<albumID> 里的 albumID。
    func allAlbumKeyIDs() -> [String] {
        allAccounts().compactMap { key in
            guard key.hasPrefix("album.key.") else { return nil }
            return String(key.dropFirst("album.key.".count))
        }
    }

    /// 清空本服务下所有 keychain 条目（含 master.key 与各 album.key）。
    /// 删除 App 只清沙盒、不清 Keychain；此方法供"检测到全新沙盒 + 残留 key"
    /// 时清理孤儿密钥，确保删除重装后不残留任何旧加密材料。
    @discardableResult
    func deleteAll() -> Int {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
        let status = SecItemDelete(q as CFDictionary)
        return status == errSecSuccess ? 1 : 0
    }
}
