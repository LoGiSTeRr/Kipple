import Foundation
import Security

/// Where the user's own Anthropic API key is kept.
public protocol OwnAPIKeyStoring: Sendable {
    func load() -> String?
    /// Saves the key, or with nil (or an empty key) forgets it. False if it couldn't.
    @discardableResult func save(_ key: String?) -> Bool
}

extension OwnAPIKeyStoring {
    /// Spaces and line breaks pasted along with a key never belong in it; an empty key is no key.
    static func normalized(_ key: String?) -> String? {
        guard let key else { return nil }
        let clean = key.components(separatedBy: .whitespacesAndNewlines).joined()
        return clean.isEmpty ? nil : clean
    }
}

/// The user's Anthropic API key in the Keychain: its own generic-password item ("app.kipple.anthropic-key"),
/// readable after the first unlock, updated in place. Only sent to Anthropic.
public struct OwnAPIKeyStore: OwnAPIKeyStoring {
    private let service: String
    private let account = "anthropic-api-key"

    public init(service: String = "app.kipple.anthropic-key") {
        self.service = service
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    public func load() -> String? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return Self.normalized(String(data: data, encoding: .utf8))
    }

    /// Updates the item in place (never delete-then-add, which could lose the key in between).
    @discardableResult public func save(_ key: String?) -> Bool {
        guard let key = Self.normalized(key) else {
            let deleted = SecItemDelete(query as CFDictionary)
            return deleted == errSecSuccess || deleted == errSecItemNotFound
        }
        let data = Data(key.utf8)
        let updated = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updated == errSecSuccess { return true }
        guard updated == errSecItemNotFound else { return false }
        var q = query
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}

/// For tests (and previews).
public struct UserDefaultsAPIKeyStore: OwnAPIKeyStoring, @unchecked Sendable {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults, key: String = "kipple.anthropic-key") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> String? {
        Self.normalized(defaults.string(forKey: key))
    }

    @discardableResult public func save(_ apiKey: String?) -> Bool {
        if let apiKey = Self.normalized(apiKey) {
            defaults.set(apiKey, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
        return true
    }
}
