import Foundation
import Security
import Testing
@testable import Infrastructure

/// In-memory keychain: the data protection keychain can be made unavailable or failing.
private final class FakeKeychainItems: KeychainItems, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [KeychainBackend: Data] = [:]
    var dataProtectionStatus: OSStatus = errSecSuccess
    var failDataProtectionAdd: OSStatus?
    var failLoginRead: OSStatus?

    subscript(backend: KeychainBackend) -> Data? {
        get { lock.withLock { stored[backend] } }
        set { lock.withLock { stored[backend] = newValue } }
    }

    func read(_ backend: KeychainBackend) throws -> Data? {
        if backend == .dataProtection, dataProtectionStatus != errSecSuccess {
            throw KeyStoreError.keychain(dataProtectionStatus)
        }
        if backend == .login, let status = failLoginRead { throw KeyStoreError.keychain(status) }
        return self[backend]
    }

    func add(_ data: Data, to backend: KeychainBackend) throws {
        if backend == .dataProtection, let status = failDataProtectionAdd { throw KeyStoreError.keychain(status) }
        guard self[backend] == nil else { throw KeyStoreError.keychain(errSecDuplicateItem) }
        self[backend] = data
    }

    func delete(_ backend: KeychainBackend) {
        self[backend] = nil
    }
}

private let oldKey = Data(repeating: 7, count: 32)

@Suite("Keychain key migration")
struct KeyMigrationTests {
    @Test("A login keychain key moves to the data protection keychain and stays the same key")
    func migratesExistingKey() throws {
        let items = FakeKeychainItems()
        items[.login] = oldKey

        let (key, backend) = try KeychainKeyStore(items: items).keyAndBackend()

        #expect(key.withUnsafeBytes { Data($0) } == oldKey)
        #expect(backend == .dataProtection)
        #expect(items[.dataProtection] == oldKey)
        #expect(items[.login] == nil)
    }

    @Test("If the copy fails, the login key stays and is used; no new key is made")
    func failedCopyKeepsLoginKey() throws {
        let items = FakeKeychainItems()
        items[.login] = oldKey
        items.failDataProtectionAdd = errSecInteractionNotAllowed

        let (key, backend) = try KeychainKeyStore(items: items).keyAndBackend()

        #expect(key.withUnsafeBytes { Data($0) } == oldKey)
        #expect(backend == .login)
        #expect(items[.login] == oldKey)
        #expect(items[.dataProtection] == nil)
    }

    @Test("A leftover identical login copy is removed once the data protection key exists")
    func leftoverLoginCopyRemoved() throws {
        let items = FakeKeychainItems()
        items[.login] = oldKey
        items[.dataProtection] = oldKey

        let (key, backend) = try KeychainKeyStore(items: items).keyAndBackend()

        #expect(key.withUnsafeBytes { Data($0) } == oldKey)
        #expect(backend == .dataProtection)
        #expect(items[.login] == nil)
    }

    @Test("If the login keychain cannot be read, no new key is made")
    func unreadableLoginMakesNoKey() throws {
        let items = FakeKeychainItems()
        items[.login] = oldKey
        items.failLoginRead = errSecInteractionNotAllowed

        #expect(throws: KeyStoreError.keychain(errSecInteractionNotAllowed)) {
            try KeychainKeyStore(items: items).keyAndBackend()
        }
        #expect(items[.dataProtection] == nil)
        #expect(items[.login] == oldKey)
    }

    @Test("Without the data protection entitlement, the login key is used as before")
    func missingEntitlementUsesLogin() throws {
        let items = FakeKeychainItems()
        items[.login] = oldKey
        items.dataProtectionStatus = errSecMissingEntitlement

        let (key, backend) = try KeychainKeyStore(items: items).keyAndBackend()

        #expect(key.withUnsafeBytes { Data($0) } == oldKey)
        #expect(backend == .login)
        #expect(items[.login] == oldKey)
    }
}
