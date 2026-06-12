import Foundation
import Security

/// Stable per-install device id, persisted in the Keychain so it survives
/// reinstalls (best effort). Sent as `X-Device-ID` to scope trips
/// (research.md §R7 — auth is a future feature, the upgrade path is additive).
enum DeviceIdentity {
    private static let service = "com.felipe.tripsuggest"
    private static let account = "device-id"

    static func current() -> String {
        if let existing = read() { return existing }
        let fresh = UUID().uuidString.lowercased()
        store(fresh)
        return fresh
    }

    private static func read() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8)
        else { return nil }
        return value
    }

    private static func store(_ value: String) {
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        SecItemDelete(attributes as CFDictionary)
        SecItemAdd(attributes as CFDictionary, nil)
    }
}
