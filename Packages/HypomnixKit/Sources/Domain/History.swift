public import Foundation

/// Maximum number of items, temporary and kept together. Always at least one.
public struct HistoryCapacity: Hashable, Sendable {
    public static let `default` = HistoryCapacity(uncheckedValue: 25)

    public let value: Int

    public init?(_ value: Int) {
        guard value >= 1 else { return nil }
        self.value = value
    }

    private init(uncheckedValue: Int) {
        value = uncheckedValue
    }
}

public enum InsertRejection: Hashable, Sendable {
    /// Every place is taken by kept items, which are never removed automatically.
    case noCapacityForTemporary
}

public enum InsertOutcome: Hashable, Sendable {
    case added(evicted: [UUID])
    case promotedExisting(UUID)
    case rejected(InsertRejection)
}

public enum HistoryError: Error, Hashable, Sendable {
    case notFound
    case alreadyKept
    case notKept
}

/// The clipboard history aggregate. Pure value type: all capacity and retention rules live here.
///
/// Rules (product brief):
/// - Kept items count toward capacity but are never removed automatically.
/// - When full, the oldest temporary item is removed first.
/// - If kept items exceed the capacity, all of them are kept and temporaries are dropped.
/// - Duplicates are not stored twice; the existing entry moves to the top.
public struct History: Sendable {
    /// Newest first.
    public private(set) var items: [ClipItem] = []
    public private(set) var capacity: HistoryCapacity

    public init(capacity: HistoryCapacity = .default) {
        self.capacity = capacity
    }

    public var keptCount: Int { items.count { $0.isKept } }
    public var temporaryCount: Int { items.count - keptCount }
    public var availableTemporarySlots: Int { max(0, capacity.value - items.count) }
    public var isFullOfKept: Bool { keptCount >= capacity.value }

    @discardableResult
    public mutating func insert(_ newItem: ClipItem) -> InsertOutcome {
        if let index = items.firstIndex(where: { $0.contentHash == newItem.contentHash }) {
            var existing = items.remove(at: index)
            existing.capturedAt = newItem.capturedAt
            items.insert(existing, at: 0)
            return .promotedExisting(existing.id)
        }
        if !newItem.isKept, isFullOfKept {
            return .rejected(.noCapacityForTemporary)
        }
        items.insert(newItem, at: 0)
        return .added(evicted: evictOverflow())
    }

    public mutating func keep(_ id: UUID, as number: AccessionNumber) throws(HistoryError) {
        let index = try indexOf(id)
        guard !items[index].isKept else { throw .alreadyKept }
        items[index].retention = .kept(number)
    }

    public mutating func release(_ id: UUID) throws(HistoryError) {
        let index = try indexOf(id)
        guard items[index].isKept else { throw .notKept }
        items[index].retention = .temporary
    }

    /// Moves an item to the top as the most recent copy (for example after copying it again).
    public mutating func promote(_ id: UUID, at date: Date) throws(HistoryError) {
        var item = try items.remove(at: indexOf(id))
        item.capturedAt = date
        items.insert(item, at: 0)
    }

    public mutating func remove(_ id: UUID) throws(HistoryError) {
        try items.remove(at: indexOf(id))
    }

    /// Removes every temporary item and returns their ids. Kept items stay.
    @discardableResult
    public mutating func removeAllTemporaries() -> [UUID] {
        let removed = items.filter { !$0.isKept }.map(\.id)
        items.removeAll { !$0.isKept }
        return removed
    }

    /// Changes the limit and returns the ids of temporaries removed to fit, oldest first.
    @discardableResult
    public mutating func setCapacity(_ newCapacity: HistoryCapacity) -> [UUID] {
        capacity = newCapacity
        return evictOverflow()
    }

    private func indexOf(_ id: UUID) throws(HistoryError) -> Int {
        guard let index = items.firstIndex(where: { $0.id == id }) else { throw .notFound }
        return index
    }

    /// Removes the oldest temporaries until the history fits, never touching kept items.
    private mutating func evictOverflow() -> [UUID] {
        var evicted: [UUID] = []
        while items.count > capacity.value, let oldest = items.lastIndex(where: { !$0.isKept }) {
            evicted.append(items.remove(at: oldest).id)
        }
        return evicted
    }
}
