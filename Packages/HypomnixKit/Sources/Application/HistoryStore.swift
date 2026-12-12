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
    private var history: History
    private var payloads: [UUID: CapturedClip] = [:]
    private var subscribers: [UUID: AsyncStream<HistorySnapshot>.Continuation] = [:]
    private let now: @Sendable () -> Date

    public init(capacity: HistoryCapacity = .default, now: @escaping @Sendable () -> Date = { Date() }) {
        history = History(capacity: capacity)
        self.now = now
    }

    public var items: [ClipItem] { history.items }
    public var payloadCount: Int { payloads.count }
    public var snapshot: HistorySnapshot {
        HistorySnapshot(items: history.items, capacity: history.capacity, isFullOfKept: history.isFullOfKept)
    }

    public func payload(for id: UUID) -> CapturedClip? {
        payloads[id]
    }

    @discardableResult
    public func capture(_ clip: CapturedClip) -> InsertOutcome {
        let item = ClipItem(kind: clip.kind, contentHash: clip.contentHash, capturedAt: now())
        let outcome = history.insert(item)
        switch outcome {
        case let .added(evicted):
            payloads[item.id] = clip
            release(evicted)
        case .promotedExisting, .rejected:
            break
        }
        publish()
        return outcome
    }

    public func keep(_ id: UUID, as number: AccessionNumber) throws(HistoryError) {
        try history.keep(id, as: number)
        publish()
    }

    public func release(_ id: UUID) throws(HistoryError) {
        try history.release(id)
        publish()
    }

    public func remove(_ id: UUID) throws(HistoryError) {
        try history.remove(id)
        release([id])
        publish()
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

    private func unsubscribe(_ id: UUID) {
        subscribers[id] = nil
    }

    private func release(_ ids: [UUID]) {
        for id in ids {
            payloads[id] = nil
        }
    }

    private func publish() {
        let current = snapshot
        for continuation in subscribers.values {
            continuation.yield(current)
        }
    }
}
