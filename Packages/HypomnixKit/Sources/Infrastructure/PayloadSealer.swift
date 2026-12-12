internal import CryptoKit
internal import Foundation

/// Everything sensitive about a kept item. Exists on disk only in sealed form.
struct SealedPayload: Codable, Equatable {
    var kind: String
    var contentHash: String
    var representations: [String: Data]
    var previewText: String
    var fileURLs: [String]
    var bookmarks: [Data]
}

/// AES-GCM sealing. `context` (the row's clear columns) is authenticated, so a blob only opens
/// in its own, unmodified row.
struct PayloadSealer {
    let key: SymmetricKey

    func seal(_ payload: SealedPayload, context: Data) throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let plaintext = try encoder.encode(payload)
        let box = try AES.GCM.seal(plaintext, using: key, authenticating: context)
        guard let combined = box.combined else { throw CryptoKitError.incorrectParameterSize }
        return combined
    }

    func open(_ sealed: Data, context: Data) throws -> SealedPayload {
        let box = try AES.GCM.SealedBox(combined: sealed)
        let plaintext = try AES.GCM.open(box, using: key, authenticating: context)
        return try PropertyListDecoder().decode(SealedPayload.self, from: plaintext)
    }
}
