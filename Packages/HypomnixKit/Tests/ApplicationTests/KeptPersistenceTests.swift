import Domain
import Foundation
import Testing
@testable import Application

private actor FakeKeptRepository: KeptRepository {
    var records: [UUID: KeptRecord] = [:]
    var highestAccession = 0
    var unreadable = 0
    var failWrites = false

    func setFailWrites(_ value: Bool) { failWrites = value }

    func seed(_ record: KeptRecord) {
        records[record.item.id] = record
        if case let .kept(number) = record.item.retention { highestAccession = max(highestAccession, number.value) }
    }

    func loadAll() throws -> KeptSnapshot {
        KeptSnapshot(records: Array(records.values), highestAccession: highestAccession, unreadableCount: unreadable)
    }

    func save(_ record: KeptRecord) throws {
        if failWrites { throw FakeError.disk }
        records[record.item.id] = record
        if case let .kept(number) = record.item.retention { highestAccession = max(highestAccession, number.value) }
    }

    func delete(_ id: UUID) throws {
        if failWrites { throw FakeError.disk }
        records[id] = nil
    }

    enum FakeError: Error { case disk }
}

private func clip(_ text: String) throws -> CapturedClip {
    let snapshot = PasteboardSnapshot(
        changeCount: 1,
        items: [PasteboardItemSnapshot([PasteboardType.plainText: Data(text.utf8)])]
    )
    return try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy()).capturedClip)
}

private let base = Date(timeIntervalSince1970: 1_800_000_000)

@Suite("Kept items persistence")
struct KeptPersistenceTests {
    private let repository = FakeKeptRepository()

    func makeStore() async throws -> HistoryStore {
        let store = HistoryStore(repository: repository, now: { base })
        try await store.restore()
        return store
    }

    @Test("Los elementos conservados se almacenan localmente; temporales nunca")
    func keepWritesOnlyKept() async throws {
        let store = try await makeStore()
        try await store.capture(clip("temporary"))
        try await store.capture(clip("keep me"))
        let target = try #require(await store.items.first)

        let number = try await store.keep(target.id)

        #expect(number == AccessionNumber(1))
        let saved = await repository.records
        #expect(saved.count == 1)
        #expect(saved[target.id]?.clip.previewText == "keep me")
        #expect(saved[target.id]?.item.retention == .kept(AccessionNumber(1)))
    }

    @Test("A failed write leaves the item temporary")
    func failedWriteReverts() async throws {
        let store = try await makeStore()
        try await store.capture(clip("a"))
        let id = try #require(await store.items.first?.id)
        await repository.setFailWrites(true)

        await #expect(throws: StoreError.storageFailed) { try await store.keep(id) }
        #expect(await store.items.first?.isKept == false)
    }

    @Test("Release and remove delete the stored row")
    func releaseAndRemoveDelete() async throws {
        let store = try await makeStore()
        try await store.capture(clip("a"))
        try await store.capture(clip("b"))
        let items = await store.items
        try await store.keep(items[0].id)
        try await store.keep(items[1].id)

        try await store.release(items[0].id)
        try await store.remove(items[1].id)

        #expect(await repository.records.isEmpty)
        #expect(await store.items.map(\.id) == [items[0].id])
    }

    @Test("A failed delete on release keeps the item kept")
    func failedReleaseReverts() async throws {
        let store = try await makeStore()
        try await store.capture(clip("a"))
        let id = try #require(await store.items.first?.id)
        try await store.keep(id)
        await repository.setFailWrites(true)

        await #expect(throws: StoreError.storageFailed) { try await store.release(id) }
        #expect(await store.items.first?.isKept == true)
    }

    @Test("Accession numbers are never reused")
    func accessionNeverReused() async throws {
        let store = try await makeStore()
        try await store.capture(clip("a"))
        let first = try #require(await store.items.first?.id)
        try await store.keep(first)
        try await store.release(first)
        try await store.capture(clip("b"))
        let second = try #require(await store.items.first?.id)

        #expect(try await store.keep(second) == AccessionNumber(2))
    }

    @Test("Restore brings kept items back with their numbers, dates and content")
    func restore() async throws {
        let older = try ClipItem(
            kind: .plainText,
            contentHash: clip("older").contentHash,
            capturedAt: base.addingTimeInterval(-100),
            retention: .kept(AccessionNumber(4))
        )
        let newer = try ClipItem(
            kind: .plainText,
            contentHash: clip("newer").contentHash,
            capturedAt: base.addingTimeInterval(-10),
            retention: .kept(AccessionNumber(7))
        )
        try await repository.seed(KeptRecord(item: older, clip: clip("older"), keptAt: base))
        try await repository.seed(KeptRecord(item: newer, clip: clip("newer"), keptAt: base))
        let store = HistoryStore(repository: repository, now: { base })

        let summary = try await store.restore()

        #expect(summary == RestoreSummary(restored: 2, unreadable: 0))
        #expect(await store.items.map(\.id) == [newer.id, older.id])
        #expect(await store.payload(for: older.id)?.previewText == "older")
        try await store.capture(clip("c"))
        let fresh = try #require(await store.items.first?.id)
        #expect(try await store.keep(fresh) == AccessionNumber(8))
    }

    @Test("Restore keeps one row per content: the lowest accession stays, the duplicate row is deleted")
    func restoreDropsDuplicateRows() async throws {
        let first = try ClipItem(
            kind: .plainText,
            contentHash: clip("same").contentHash,
            capturedAt: base.addingTimeInterval(-10),
            retention: .kept(AccessionNumber(2))
        )
        let duplicate = try ClipItem(
            kind: .plainText,
            contentHash: clip("same").contentHash,
            capturedAt: base.addingTimeInterval(-100),
            retention: .kept(AccessionNumber(5))
        )
        try await repository.seed(KeptRecord(item: first, clip: clip("same"), keptAt: base))
        try await repository.seed(KeptRecord(item: duplicate, clip: clip("same"), keptAt: base))
        let store = HistoryStore(repository: repository, now: { base })

        let summary = try await store.restore()

        #expect(summary == RestoreSummary(restored: 1, unreadable: 0))
        let items = await store.items
        #expect(items.map(\.id) == [first.id])
        #expect(items.first?.capturedAt == first.capturedAt)
        #expect(await repository.records.keys.sorted() == [first.id])
    }

    @Test("A re-copied kept item keeps its new place after relaunch")
    func promotedKeptOrderPersists() async throws {
        let older = try ClipItem(
            kind: .plainText,
            contentHash: clip("older").contentHash,
            capturedAt: base.addingTimeInterval(-100),
            retention: .kept(AccessionNumber(1))
        )
        let keptAt = base.addingTimeInterval(-90)
        try await repository.seed(KeptRecord(item: older, clip: clip("older"), keptAt: keptAt))
        let store = try await makeStore()
        try await store.capture(clip("newer"))

        try await store.promote(older.id)

        let saved = try #require(await repository.records[older.id])
        #expect(saved.item.capturedAt == base)
        #expect(saved.keptAt == keptAt)
        #expect(saved.item.retention == .kept(AccessionNumber(1)))
    }

    @Test("Copying a kept item's content again in another app also moves it on disk")
    func recapturedKeptOrderPersists() async throws {
        let older = try ClipItem(
            kind: .plainText,
            contentHash: clip("older").contentHash,
            capturedAt: base.addingTimeInterval(-100),
            retention: .kept(AccessionNumber(1))
        )
        try await repository.seed(KeptRecord(item: older, clip: clip("older"), keptAt: base))
        let store = try await makeStore()

        try await store.capture(clip("older"))

        #expect(await repository.records[older.id]?.item.capturedAt == base)
    }

    @Test("Keep is refused until kept items were restored")
    func keepBeforeRestore() async throws {
        let store = HistoryStore(repository: repository, now: { base })
        try await store.capture(clip("a"))
        let id = try #require(await store.items.first?.id)
        await #expect(throws: StoreError.notRestored) { try await store.keep(id) }
    }

    @Test("Without a repository, keep still works in memory")
    func noRepository() async throws {
        let store = HistoryStore()
        try await store.capture(clip("a"))
        let id = try #require(await store.items.first?.id)
        #expect(try await store.keep(id) == AccessionNumber(1))
    }

    @Test("Delete all kept removes every kept item from memory and disk, keeping temporaries")
    func deleteAllKept() async throws {
        let store = try await makeStore()
        try await store.capture(clip("temporary"))
        try await store.capture(clip("one"))
        try await store.capture(clip("two"))
        for item in await store.items.prefix(2) { _ = try await store.keep(item.id) }

        try await store.deleteAllKept()

        #expect(await store.items.map(\.isKept) == [false])
        #expect(await repository.records.isEmpty)
        #expect(await store.payloadCount == 1)
    }

    @Test("Delete all kept stops on a disk failure and keeps what was not deleted")
    func deleteAllKeptFailure() async throws {
        let store = try await makeStore()
        try await store.capture(clip("one"))
        let id = try #require(await store.items.first?.id)
        _ = try await store.keep(id)
        await repository.setFailWrites(true)

        await #expect(throws: StoreError.storageFailed) { try await store.deleteAllKept() }
        #expect(await store.items.first?.isKept == true)
        #expect(await repository.records.count == 1)
    }
}
