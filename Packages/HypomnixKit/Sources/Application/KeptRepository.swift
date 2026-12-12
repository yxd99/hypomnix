public import Domain
public import Foundation

/// A kept item with its content, as stored on disk.
public struct KeptRecord: Sendable, Equatable {
    public let item: ClipItem
    public let clip: CapturedClip
    public let keptAt: Date

    public init(item: ClipItem, clip: CapturedClip, keptAt: Date) {
        self.item = item
        self.clip = clip
        self.keptAt = keptAt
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
}
