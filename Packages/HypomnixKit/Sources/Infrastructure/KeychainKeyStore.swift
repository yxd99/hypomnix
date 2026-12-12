internal import CryptoKit
internal import Foundation
internal import Security

enum KeyStoreError: Error, Equatable {
    case keychain(OSStatus)
    case malformedKey
}

/// Which keychain holds the key.
public enum KeychainBackend: String, Sendable, Equatable {
    /// Data protection keychain: honors `AfterFirstUnlockThisDeviceOnly`. Needs a Team-signed app.
    case dataProtection
    /// Login (file-based) keychain: protected by the login password and the app's code signature.
    /// Used by unsigned development and test builds. Never synchronized to iCloud.
    case login
}

/// Holds the per-install storage key in the user's Keychain, never synchronized.
/// Prefers the data protection keychain and falls back to the login keychain only when the
/// build lacks the entitlement for it (`errSecMissingEntitlement`).
struct KeychainKeyStore: Sendable {
    let service: String
    let account = "storage-key"
    let preferDataProtection: Bool

    init(service: String = "app.hypomnix.storage", preferDataProtection: Bool = true) {
        self.service = service
        self.preferDataProtection = preferDataProtection
    }

    /// Returns the existing key, or creates and stores a new 256-bit key on first use,
    /// together with the keychain that holds it.
    func keyAndBackend() throws -> (SymmetricKey, KeychainBackend) {
        if preferDataProtection {
            do {
                return try (key(in: .dataProtection), .dataProtection)
            } catch KeyStoreError.keychain(errSecMissingEntitlement) {
                // Unsigned or ad-hoc build: fall through to the login keychain.
            }
        }
        return try (key(in: .login), .login)
    }

    func key() throws -> SymmetricKey {
        try keyAndBackend().0
    }

    private func key(in backend: KeychainBackend) throws -> SymmetricKey {
        if let existing = try read(backend) { return existing }
        let key = SymmetricKey(size: .bits256)
        var query = baseQuery(backend)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        query[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
        let status = SecItemAdd(query as CFDictionary, nil)
        switch status {
        case errSecSuccess:
            return key
        case errSecDuplicateItem:
            // Another launch created it first: use that one.
            guard let existing = try read(backend) else { throw KeyStoreError.malformedKey }
            return existing
        default:
            throw KeyStoreError.keychain(status)
        }
    }

    private func baseQuery(_ backend: KeychainBackend) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
        ]
        if backend == .dataProtection {
            query[kSecUseDataProtectionKeychain as String] = true
        }
        return query
    }

    private func read(_ backend: KeychainBackend) throws -> SymmetricKey? {
        var query = baseQuery(backend)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data, data.count == 32 else { throw KeyStoreError.malformedKey }
            return SymmetricKey(data: data)
        case errSecItemNotFound:
            return nil
        default:
            throw KeyStoreError.keychain(status)
        }
    }

    // MARK: Test support

    func storedAttributes(_ backend: KeychainBackend) -> [String: Any]? {
        var query = baseQuery(backend)
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? [String: Any]
    }

    func deleteKey() {
        SecItemDelete(baseQuery(.login) as CFDictionary)
        SecItemDelete(baseQuery(.dataProtection) as CFDictionary)
    }
}
