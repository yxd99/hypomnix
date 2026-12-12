public import Foundation

/// The kind of content captured from the pasteboard. Drives the type indicator and previews.
public enum ClipKind: String, Sendable, Hashable, CaseIterable {
    case plainText
    case richText
    case html
    case image
    case fileReference
}

/// Opaque fingerprint of a clip's content (e.g. SHA-256 hex), used to avoid duplicates.
/// Never contains the content itself.
public struct ContentHash: Hashable, Sendable {
    public let value: String

    public init(_ value: String) {
        self.value = value
    }
}

/// Permanent catalogue number given to a kept item, shown as `H·0012`.
public struct AccessionNumber: Hashable, Sendable, Comparable {
    public let value: Int

    public init(_ value: Int) {
        self.value = value
    }

    public var displayValue: String {
        let digits = String(value)
        return "H·" + String(repeating: "0", count: max(0, 4 - digits.count)) + digits
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.value < rhs.value
    }
}

/// Whether an item is forgotten on quit (temporary) or deliberately kept.
public enum Retention: Hashable, Sendable {
    case temporary
    case kept(AccessionNumber)
}

/// Metadata of one history entry. Content payloads live in infrastructure, keyed by `id`.
public struct ClipItem: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let kind: ClipKind
    public let contentHash: ContentHash
    public internal(set) var capturedAt: Date
    public internal(set) var retention: Retention

    public init(
        id: UUID = UUID(),
        kind: ClipKind,
        contentHash: ContentHash,
        capturedAt: Date,
        retention: Retention = .temporary
    ) {
        self.id = id
        self.kind = kind
        self.contentHash = contentHash
        self.capturedAt = capturedAt
        self.retention = retention
    }

    public var isKept: Bool {
        if case .kept = retention { return true }
        return false
    }
}
