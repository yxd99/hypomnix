import Domain
import Foundation
import Testing
@testable import Application

private func clip(_ text: String) throws -> CapturedClip {
    let snapshot = PasteboardSnapshot(
        changeCount: 1,
        items: [PasteboardItemSnapshot([PasteboardType.plainText: Data(text.utf8)])]
    )
    return try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy()).capturedClip)
}

private func makeStore(
    capacity: Int = 25,
    temporaryByteBudget: Int = HistoryStore.defaultTemporaryByteBudget
) throws -> HistoryStore {
    let limit = try #require(HistoryCapacity(capacity))
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let ticks = Counter()
    return HistoryStore(capacity: limit, temporaryByteBudget: temporaryByteBudget) {
        start.addingTimeInterval(TimeInterval(ticks.next()))
    }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func next() -> Int {
        lock.withLock {
            value += 1
            return value
        }
    }
}

@Suite("HistoryStore (memory only)")
struct HistoryStoreTests {
    @Test("Captured content is kept in memory and retrievable by id")
    func captureStoresPayload() async throws {
        let store = try makeStore()
        let outcome = try await store.capture(clip("hello"))
        guard case .added = outcome else { Issue.record("expected added, got \(outcome)"); return }

        let items = await store.items
        #expect(items.count == 1)
        #expect(await store.payload(for: items[0].id)?.previewText == "hello")
    }

    @Test("Evicted temporaries release their payload")
    func evictionReleasesPayload() async throws {
        let store = try makeStore(capacity: 1)
        try await store.capture(clip("first"))
        let firstID = try #require(await store.items.first?.id)

        try await store.capture(clip("second"))

        #expect(await store.payload(for: firstID) == nil)
        #expect(await store.payloadCount == 1)
    }

    @Test("The default memory budget for temporary content is 64 MiB")
    func defaultTemporaryByteBudget() {
        #expect(HistoryStore.defaultTemporaryByteBudget == 64 * 1024 * 1024)
    }

    @Test("Over the memory budget, the oldest temporaries are dropped and the newest stays")
    func memoryBudgetEvictsOldestTemporaries() async throws {
        let first = try clip("aaaaaaaa")
        let second = try clip("bbbbbbbb")
        let third = try clip("cccccccc")
        let store = try makeStore(temporaryByteBudget: second.byteCount + third.byteCount)
        await store.capture(first)
        let firstID = try #require(await store.items.first?.id)
        await store.capture(second)
        await store.capture(third)

        let items = await store.items
        #expect(items.map(\.contentHash) == [third.contentHash, second.contentHash])
        #expect(await store.payload(for: firstID) == nil)
        #expect(await store.temporaryByteCount == second.byteCount + third.byteCount)
    }

    @Test("A clip larger than the whole budget stays alone, as the current copy")
    func memoryBudgetKeepsNewestEvenIfLarge() async throws {
        let small = try clip("a")
        let large = try clip(String(repeating: "x", count: 64))
        let store = try makeStore(temporaryByteBudget: 8)
        await store.capture(small)
        await store.capture(large)

        #expect(await store.items.map(\.contentHash) == [large.contentHash])
    }

    @Test("Kept items are never dropped by the memory budget")
    func memoryBudgetNeverDropsKept() async throws {
        let first = try clip("aaaaaaaa")
        let second = try clip("bbbbbbbb")
        let store = try makeStore(temporaryByteBudget: first.byteCount)
        await store.capture(first)
        let firstID = try #require(await store.items.first?.id)
        try await store.keep(firstID)
        await store.capture(second)

        #expect(await store.items.count == 2)
        #expect(await store.payload(for: firstID) != nil)
        #expect(await store.temporaryByteCount == second.byteCount)
    }

    @Test("Duplicates do not store a second payload")
    func duplicateKeepsSinglePayload() async throws {
        let store = try makeStore()
        try await store.capture(clip("same"))
        try await store.capture(clip("other"))
        let outcome = try await store.capture(clip("same"))

        guard case .promotedExisting = outcome else { Issue.record("expected promotion, got \(outcome)"); return }
        #expect(await store.items.count == 2)
        #expect(await store.payloadCount == 2)
        let top = try #require(await store.items.first)
        #expect(await store.payload(for: top.id)?.previewText == "same")
    }

    @Test("Rejected captures store nothing")
    func rejectedStoresNothing() async throws {
        let store = try makeStore(capacity: 1)
        try await store.capture(clip("kept"))
        let id = try #require(await store.items.first?.id)
        try await store.keep(id)

        let outcome = try await store.capture(clip("new"))

        #expect(outcome == .rejected(.noCapacityForTemporary))
        #expect(await store.payloadCount == 1)
    }

    @Test("Remove and clear release payloads; kept items survive clearing")
    func removeAndClear() async throws {
        let store = try makeStore()
        try await store.capture(clip("a"))
        try await store.capture(clip("b"))
        try await store.capture(clip("c"))
        let items = await store.items
        try await store.keep(items[0].id)
        try await store.remove(items[1].id)

        await store.clearTemporaries()

        #expect(await store.items.map(\.id) == [items[0].id])
        #expect(await store.payloadCount == 1)
    }

    @Test("Lowering capacity releases evicted payloads")
    func capacityChange() async throws {
        let store = try makeStore(capacity: 5)
        for text in ["a", "b", "c"] { try await store.capture(clip(text)) }
        try await store.setCapacity(#require(HistoryCapacity(1)))
        #expect(await store.items.count == 1)
        #expect(await store.payloadCount == 1)
    }

    @Test("Subscribers receive the current items and every change")
    func changeStream() async throws {
        let store = try makeStore()
        let stream = await store.changes()
        var iterator = stream.makeAsyncIterator()

        #expect(await iterator.next()?.items.isEmpty == true)
        try await store.capture(clip("a"))
        #expect(await iterator.next()?.items.count == 1)
    }
}
