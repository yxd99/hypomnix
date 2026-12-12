public import Domain
public import Foundation

/// A kept item with its content, as stored on disk.
public struct KeptRecord: Sendable, Equatable {
    public let item: ClipItem
    public let clip: CapturedClip
    public let keptAt: Date
    /// File references that could not be found when the item was restored.
    public let missingFileURLs: [URL]

    public init(item: ClipItem, clip: CapturedClip, keptAt: Date, missingFileURLs: [URL] = []) {
        self.item = item
        self.clip = clip
        self.keptAt = keptAt
        self.missingFileURLs = missingFileURLs
    }
}

/// Everything read back at launch.
public struct KeptSnapshot: Sendable, Equatable {
    public let records: [KeptRecord]
    /// Highest accession number ever assigned, including released items.
    public let highestAccession: Int
    /// Rows that exist but could not be decrypted (for example after the key was lost).
    public let unreadableCount: Int

    public init(records: [KeptRecord], highestAccession: Int, unreadableCount: Int) {
        self.records = records
        self.highestAccession = highestAccession
        self.unreadableCount = unreadableCount
    }
}

public struct RestoreSummary: Sendable, Equatable {
    public let restored: Int
    public let unreadable: Int
}

/// Encrypted storage for kept items. Temporary items never reach it.
public protocol KeptRepository: Sendable {
    func loadAll() async throws -> KeptSnapshot
    func save(_ record: KeptRecord) async throws
    func delete(_ id: UUID) async throws
}

public enum StoreError: Error, Hashable, Sendable {
    case history(HistoryError)
    case storageFailed
    /// Kept items have not been restored yet, so a new accession number could collide.
    case notRestored
    /// Another keep, release or remove of the same item is still writing to disk.
    case busy
}
