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

/// The raw key item in each keychain. Errors are `KeyStoreError.keychain(status)`.
protocol KeychainItems: Sendable {
    func read(_ backend: KeychainBackend) throws -> Data?
    func add(_ data: Data, to backend: KeychainBackend) throws
    func delete(_ backend: KeychainBackend)
}

/// Holds the per-install storage key in the user's Keychain, never synchronized.
/// Prefers the data protection keychain and falls back to the login keychain only when the
/// build lacks the entitlement for it (`errSecMissingEntitlement`).
///
/// A key created by an unsigned build lives in the login keychain. Once the app can use the data
/// protection keychain, that same key is copied there and the login copy is deleted only after the
/// copy succeeded, so kept items stay readable. A new key is never made while an old one exists.
struct KeychainKeyStore: Sendable {
    let items: any KeychainItems
    let preferDataProtection: Bool

    init(service: String = "dev.yesidhernandez.Hypomnix.storage", preferDataProtection: Bool = true) {
        self.init(items: SecKeychainItems(service: service), preferDataProtection: preferDataProtection)
    }

    init(items: any KeychainItems, preferDataProtection: Bool = true) {
        self.items = items
        self.preferDataProtection = preferDataProtection
    }

    /// Returns the existing key, or creates and stores a new 256-bit key on first use,
    /// together with the keychain that holds it.
    func keyAndBackend() throws -> (SymmetricKey, KeychainBackend) {
        if preferDataProtection {
            do {
                return try dataProtectionKey()
            } catch KeyStoreError.keychain(errSecMissingEntitlement) {
                // Unsigned or ad-hoc build: fall through to the login keychain.
            }
        }
        return try (key(in: .login), .login)
    }

    func key() throws -> SymmetricKey {
        try keyAndBackend().0
    }

    private func dataProtectionKey() throws -> (SymmetricKey, KeychainBackend) {
        // An unreadable login keychain (locked, access denied) must fail the launch, not hide an old key.
        let login = try items.read(.login)
        if let existing = try items.read(.dataProtection) {
            if login == existing { items.delete(.login) }
            return try (Self.symmetricKey(existing), .dataProtection)
        }
        guard let login else { return try (key(in: .dataProtection), .dataProtection) }
        let key = try Self.symmetricKey(login)
        do {
            try items.add(login, to: .dataProtection)
        } catch KeyStoreError.keychain(errSecMissingEntitlement) {
            throw KeyStoreError.keychain(errSecMissingEntitlement)
        } catch {
            // Copy failed: keep using the login key rather than risk the kept items.
            return (key, .login)
        }
        items.delete(.login)
        return (key, .dataProtection)
    }

    private func key(in backend: KeychainBackend) throws -> SymmetricKey {
        if let existing = try items.read(backend) { return try Self.symmetricKey(existing) }
        let key = SymmetricKey(size: .bits256)
        do {
            try items.add(key.withUnsafeBytes { Data($0) }, to: backend)
            return key
        } catch KeyStoreError.keychain(errSecDuplicateItem) {
            // Another launch created it first: use that one.
            guard let existing = try items.read(backend) else { throw KeyStoreError.malformedKey }
            return try Self.symmetricKey(existing)
        }
    }

    private static func symmetricKey(_ data: Data) throws -> SymmetricKey {
        guard data.count == 32 else { throw KeyStoreError.malformedKey }
        return SymmetricKey(data: data)
    }

    // MARK: Test support

    func storedAttributes(_ backend: KeychainBackend) -> [String: Any]? {
        (items as? SecKeychainItems)?.attributes(backend)
    }

    func deleteKey() {
        items.delete(.login)
        items.delete(.dataProtection)
    }
}

/// `KeychainItems` backed by `SecItem*`: one generic password per service, never synchronized.
struct SecKeychainItems: KeychainItems {
    let service: String
    let account = "storage-key"

    func read(_ backend: KeychainBackend) throws -> Data? {
        var query = baseQuery(backend)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data else { throw KeyStoreError.malformedKey }
            return data
        case errSecItemNotFound:
            return nil
        default:
            throw KeyStoreError.keychain(status)
        }
    }

    func add(_ data: Data, to backend: KeychainBackend) throws {
        var query = baseQuery(backend)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        query[kSecValueData as String] = data
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeyStoreError.keychain(status) }
    }

    func delete(_ backend: KeychainBackend) {
        SecItemDelete(baseQuery(backend) as CFDictionary)
    }

    func attributes(_ backend: KeychainBackend) -> [String: Any]? {
        var query = baseQuery(backend)
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? [String: Any]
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
}
