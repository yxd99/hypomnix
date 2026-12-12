import CryptoKit
import Foundation
import Testing
@testable import Infrastructure

@Suite("Keychain key store")
struct KeychainKeyStoreTests {
    @Test("The key is created once and read back identical")
    func createThenRead() throws {
        let store = KeychainKeyStore(service: "dev.yesidhernandez.Hypomnix.tests.\(UUID().uuidString)")
        defer { store.deleteKey() }

        let first = try store.key()
        let second = try store.key()

        #expect(first.bitCount == 256)
        #expect(first.withUnsafeBytes { Data($0) } == second.withUnsafeBytes { Data($0) })
    }

    @Test("The key is never synchronized; device-only accessibility when data protection is available")
    func attributes() throws {
        let store = KeychainKeyStore(service: "dev.yesidhernandez.Hypomnix.tests.\(UUID().uuidString)")
        defer { store.deleteKey() }
        let (_, backend) = try store.keyAndBackend()

        let attributes = try #require(store.storedAttributes(backend))
        #expect((attributes[kSecAttrSynchronizable as String] as? NSNumber)?.boolValue != true)
        if backend == .dataProtection {
            #expect(attributes[kSecAttrAccessible as String] as? String
                == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
        }
    }

    @Test("Unsigned test builds fall back to the login keychain")
    func fallback() throws {
        let store = KeychainKeyStore(service: "dev.yesidhernandez.Hypomnix.tests.\(UUID().uuidString)")
        defer { store.deleteKey() }
        #expect(try store.keyAndBackend().1 == .login)
    }
}

@Suite("Payload sealing")
struct PayloadSealerTests {
    let sealer = PayloadSealer(key: SymmetricKey(size: .bits256))
    let context = Data("row-1".utf8)
    let payload = SealedPayload(
        kind: "plainText",
        contentHash: "abc123",
        representations: ["public.utf8-plain-text": Data("my bank pin is 4921".utf8)],
        previewText: "my bank pin is 4921",
        fileURLs: [],
        bookmarks: []
    )

    @Test("Round trip returns the same payload")
    func roundTrip() throws {
        let sealed = try sealer.seal(payload, context: context)
        #expect(try sealer.open(sealed, context: context) == payload)
    }

    @Test("Sealed bytes contain neither the content nor the content hash")
    func noPlaintext() throws {
        let sealed = try sealer.seal(payload, context: context)
        #expect(sealed.range(of: Data("4921".utf8)) == nil)
        #expect(sealed.range(of: Data("abc123".utf8)) == nil)
    }

    @Test("A blob moved to another row, or with edited columns, does not open")
    func boundToRow() throws {
        let sealed = try sealer.seal(payload, context: context)
        #expect(throws: (any Error).self) { try sealer.open(sealed, context: Data("row-2".utf8)) }
    }

    @Test("Tampered bytes or another key do not open")
    func integrity() throws {
        var sealed = try sealer.seal(payload, context: context)
        let other = PayloadSealer(key: SymmetricKey(size: .bits256))
        #expect(throws: (any Error).self) { try other.open(sealed, context: context) }
        sealed[sealed.count - 1] ^= 0xFF
        #expect(throws: (any Error).self) { try sealer.open(sealed, context: context) }
    }

    @Test("Each seal uses a fresh nonce")
    func freshNonce() throws {
        #expect(try sealer.seal(payload, context: context) != sealer.seal(payload, context: context))
    }
}
