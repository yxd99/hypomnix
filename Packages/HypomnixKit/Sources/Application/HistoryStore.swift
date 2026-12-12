public import Domain
public import Foundation

/// What observers see after every change.
public struct HistorySnapshot: Sendable, Equatable {
    public let items: [ClipItem]
    public let capacity: HistoryCapacity
    public let isFullOfKept: Bool
}

/// Owns the history and the content of each entry. Everything lives in memory only:
/// payloads are dropped as soon as their entry leaves the history.
public actor HistoryStore {
    /// Memory ceiling for the content of temporary items. Over it, the oldest temporaries go first.
    public static let defaultTemporaryByteBudget = 64 * 1024 * 1024

    private var history: History
    private let temporaryByteBudget: Int
    private var payloads: [UUID: CapturedClip] = [:]
    private var subscribers: [UUID: AsyncStream<HistorySnapshot>.Continuation] = [:]
    private let now: @Sendable () -> Date
    private let repository: (any KeptRepository)?
    private var highestAccession = 0
    private var isRestored: Bool
    /// Items with a disk write in progress; other mutations of them wait for it to finish.
    private var inFlight: Set<UUID> = []
    /// When each kept item was kept, so re-sealing its row after a re-copy keeps that date.
    private var keptDates: [UUID: Date] = [:]

    public init(
        capacity: HistoryCapacity = .default,
        repository: (any KeptRepository)? = nil,
        temporaryByteBudget: Int = HistoryStore.defaultTemporaryByteBudget,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        history = History(capacity: capacity)
        self.temporaryByteBudget = temporaryByteBudget
        self.repository = repository
        isRestored = repository == nil
        self.now = now
    }

    public var items: [ClipItem] { history.items }
    public var payloadCount: Int { payloads.count }
    /// Bytes held in memory for temporary items (kept items are not counted: they are never dropped).
    public var temporaryByteCount: Int {
        history.items.reduce(0) { total, item in
            item.isKept ? total : total + (payloads[item.id]?.byteCount ?? 0)
        }
    }

    public var snapshot: HistorySnapshot {
        HistorySnapshot(items: history.items, capacity: history.capacity, isFullOfKept: history.isFullOfKept)
    }

    public func payload(for id: UUID) -> CapturedClip? {
        payloads[id]
    }

    @discardableResult
    public func capture(_ clip: CapturedClip) async -> InsertOutcome {
        let item = ClipItem(kind: clip.kind, contentHash: clip.contentHash, capturedAt: now())
        let outcome = history.insert(item)
        switch outcome {
        case let .added(evicted):
            payloads[item.id] = clip
            release(evicted)
            release(enforceTemporaryByteBudget(sparing: item.id))
            publish()
        case let .promotedExisting(id):
            publish()
            await persistOrder(of: id)
        case .rejected:
            publish()
        }
        return outcome
    }

    /// Loads kept items from disk. Call once at launch, before capture starts.
    @discardableResult
    public func restore() async throws(StoreError) -> RestoreSummary {
        guard let repository else { return RestoreSummary(restored: 0, unreadable: 0) }
        let snapshot: KeptSnapshot
        do {
            snapshot = try await repository.loadAll()
        } catch {
            throw .storageFailed
        }
        let highestRestored = snapshot.records.map { Self.accession(of: $0) }.max() ?? 0
        highestAccession = max(highestAccession, snapshot.highestAccession, highestRestored)
        // One row per content: the first kept (lowest accession) stays, later duplicates are deleted.
        var seen: Set<ContentHash> = []
        var unique: [KeptRecord] = []
        for record in snapshot.records.sorted(by: { Self.accession(of: $0) < Self.accession(of: $1) }) {
            if seen.insert(record.item.contentHash).inserted {
                unique.append(record)
            } else {
                try? await repository.delete(record.item.id)
            }
        }
        var restored = 0
        for record in unique.sorted(by: { $0.item.capturedAt < $1.item.capturedAt }) {
            if case .added = history.insert(record.item) {
                payloads[record.item.id] = record.clip
                keptDates[record.item.id] = record.keptAt
                restored += 1
            }
        }
        isRestored = true
        publish()
        return RestoreSummary(restored: restored, unreadable: snapshot.unreadableCount)
    }

    /// Marks an item as kept, assigns the next accession number and stores it encrypted.
    /// If the write fails the item stays temporary.
    @discardableResult
    public func keep(_ id: UUID) async throws(StoreError) -> AccessionNumber {
        guard isRestored else { throw .notRestored }
        try begin(id)
        defer { inFlight.remove(id) }
        let number = AccessionNumber(highestAccession + 1)
        do {
            try history.keep(id, as: number)
        } catch {
            throw .history(error)
        }
        // Reserved before any suspension point, so concurrent keeps never share a number.
        highestAccession = number.value
        publish()
        guard let repository else { return number }
        guard let item = history.items.first(where: { $0.id == id }), let clip = payloads[id] else {
            throw .history(.notFound)
        }
        let keptAt = now()
        do {
            try await repository.save(KeptRecord(item: item, clip: clip, keptAt: keptAt))
        } catch {
            try? history.release(id)
            publish()
            throw .storageFailed
        }
        keptDates[id] = keptAt
        return number
    }

    /// Makes a kept item temporary again and deletes it from disk.
    public func release(_ id: UUID) async throws(StoreError) {
        try begin(id)
        defer { inFlight.remove(id) }
        guard let item = history.items.first(where: { $0.id == id }) else { throw .history(.notFound) }
        guard case let .kept(number) = item.retention else { throw .history(.notKept) }
        do {
            try history.release(id)
        } catch {
            throw .history(error)
        }
        publish()
        guard let repository else { return }
        do {
            try await repository.delete(id)
        } catch {
            try? history.keep(id, as: number)
            publish()
            throw .storageFailed
        }
    }

    /// Removes an item; a kept item is deleted from disk first.
    public func remove(_ id: UUID) async throws(StoreError) {
        try begin(id)
        defer { inFlight.remove(id) }
        guard let item = history.items.first(where: { $0.id == id }) else { throw .history(.notFound) }
        if item.isKept, let repository {
            do {
                try await repository.delete(id)
            } catch {
                throw .storageFailed
            }
        }
        do {
            try history.remove(id)
        } catch {
            throw .history(error)
        }
        release([id])
        publish()
    }

    /// Moves an item to the top as the current copy. A kept item's new date is also stored, so
    /// the order survives a relaunch.
    public func promote(_ id: UUID) async throws(StoreError) {
        do {
            try history.promote(id, at: now())
        } catch {
            throw .history(error)
        }
        publish()
        await persistOrder(of: id)
    }

    /// Re-seals a kept item's row with its new copy date. Best effort: a failure only loses the
    /// new order, never the item. Skipped while another disk write for the item is in progress.
    private func persistOrder(of id: UUID) async {
        guard let repository, !inFlight.contains(id),
              let item = history.items.first(where: { $0.id == id }), item.isKept,
              let clip = payloads[id], let keptAt = keptDates[id] else { return }
        inFlight.insert(id)
        defer { inFlight.remove(id) }
        try? await repository.save(KeptRecord(item: item, clip: clip, keptAt: keptAt))
    }

    /// Permanently deletes every kept item, from disk first. Stops at the first disk failure;
    /// items not yet deleted stay kept.
    public func deleteAllKept() async throws(StoreError) {
        let kept = history.items.filter(\.isKept).map(\.id)
        for id in kept {
            try await remove(id)
        }
    }

    public func clearTemporaries() {
        release(history.removeAllTemporaries())
        publish()
    }

    public func setCapacity(_ capacity: HistoryCapacity) {
        release(history.setCapacity(capacity))
        publish()
    }

    /// A stream that yields the current snapshot immediately, then one per change.
    public func changes() -> AsyncStream<HistorySnapshot> {
        let id = UUID()
        let (stream, continuation) = AsyncStream.makeStream(
            of: HistorySnapshot.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        continuation.onTermination = { [weak self] _ in
            Task { await self?.unsubscribe(id) }
        }
        subscribers[id] = continuation
        continuation.yield(snapshot)
        return stream
    }

    private static func accession(of record: KeptRecord) -> Int {
        if case let .kept(number) = record.item.retention { return number.value }
        return 0
    }

    private func begin(_ id: UUID) throws(StoreError) {
        guard !inFlight.contains(id) else { throw .busy }
        inFlight.insert(id)
    }

    private func unsubscribe(_ id: UUID) {
        subscribers[id] = nil
    }

    /// Drops the oldest temporaries until their content fits the budget. The item being captured is
    /// spared, so the current copy is always available even when it alone exceeds the budget.
    private func enforceTemporaryByteBudget(sparing newest: UUID) -> [UUID] {
        var total = temporaryByteCount
        var dropped: [UUID] = []
        for item in history.items.reversed() where total > temporaryByteBudget {
            guard !item.isKept, item.id != newest, !inFlight.contains(item.id) else { continue }
            try? history.remove(item.id)
            total -= payloads[item.id]?.byteCount ?? 0
            dropped.append(item.id)
        }
        return dropped
    }

    private func release(_ ids: [UUID]) {
        for id in ids {
            payloads[id] = nil
            keptDates[id] = nil
        }
    }

    private func publish() {
        let current = snapshot
        for continuation in subscribers.values {
            continuation.yield(current)
        }
    }
}
