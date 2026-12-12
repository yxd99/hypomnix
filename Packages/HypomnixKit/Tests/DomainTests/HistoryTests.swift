import Foundation
import Testing
@testable import Domain

// Rules quoted from the product brief (odd/tasks/foundations.md, S4).

private let baseDate = Date(timeIntervalSince1970: 1_800_000_000)

private func item(_ tag: String, at offset: TimeInterval = 0) -> ClipItem {
    ClipItem(kind: .plainText, contentHash: ContentHash(tag), capturedAt: baseDate.addingTimeInterval(offset))
}

private func history(capacity: Int, temporaries: Int = 0, kept: Int = 0) -> History {
    guard let limit = HistoryCapacity(capacity) else { preconditionFailure("Invalid test capacity \(capacity)") }
    var history = History(capacity: limit)
    var clock: TimeInterval = 0
    for index in 0 ..< kept {
        clock += 1
        var clip = item("kept-\(index)", at: clock)
        clip.retention = .kept(AccessionNumber(index + 1))
        _ = history.insert(clip)
    }
    for index in 0 ..< temporaries {
        clock += 1
        _ = history.insert(item("temp-\(index)", at: clock))
    }
    return history
}

@Suite("History capacity rules")
struct HistoryCapacityTests {
    @Test("El historial tendrá una capacidad predeterminada de 25 elementos.")
    func defaultCapacityIs25() {
        #expect(HistoryCapacity.default.value == 25)
        #expect(History().capacity.value == 25)
    }

    @Test("Capacity must be at least one")
    func capacityRejectsZeroOrNegative() {
        #expect(HistoryCapacity(0) == nil)
        #expect(HistoryCapacity(-3) == nil)
        #expect(HistoryCapacity(1)?.value == 1)
    }

    @Test("Newest item is first")
    func newestFirst() {
        var history = History()
        let first = item("a", at: 1)
        let second = item("b", at: 2)
        _ = history.insert(first)
        _ = history.insert(second)
        #expect(history.items.map(\.id) == [second.id, first.id])
    }

    @Test("Eliminar primero el elemento temporal más antiguo.")
    func evictsOldestTemporaryFirst() throws {
        var history = history(capacity: 3, temporaries: 3)
        let oldest = try #require(history.items.last)
        let newcomer = item("new", at: 100)

        let outcome = history.insert(newcomer)

        #expect(outcome == .added(evicted: [oldest.id]))
        #expect(history.items.count == 3)
        #expect(history.items.first?.id == newcomer.id)
        #expect(!history.items.contains { $0.id == oldest.id })
    }

    @Test("Los elementos guardados cuentan dentro del límite… pero nunca se eliminan automáticamente.")
    func keptCountTowardCapacityButAreNeverEvicted() throws {
        var history = history(capacity: 3, temporaries: 1, kept: 2)
        let keptIDs = Set(history.items.filter(\.isKept).map(\.id))
        let onlyTemporary = try #require(history.items.first { !$0.isKept })

        let outcome = history.insert(item("new", at: 100))

        #expect(outcome == .added(evicted: [onlyTemporary.id]))
        #expect(Set(history.items.filter(\.isKept).map(\.id)) == keptIDs)
        #expect(history.items.count == 3)
    }

    @Test("Example from brief: 5 kept leave 20 places for temporaries")
    func fiveKeptLeaveTwentyTemporaries() {
        let history = history(capacity: 25, temporaries: 30, kept: 5)
        #expect(history.keptCount == 5)
        #expect(history.temporaryCount == 20)
        #expect(history.availableTemporarySlots == 0)
    }

    @Test("Informar al usuario cuando no exista capacidad para nuevos elementos temporales.")
    func rejectsTemporaryWhenFullOfKept() {
        var history = history(capacity: 2, kept: 2)
        let before = history.items

        let outcome = history.insert(item("new", at: 100))

        #expect(outcome == .rejected(.noCapacityForTemporary))
        #expect(history.items == before)
        #expect(history.isFullOfKept)
    }

    @Test("Si los elementos guardados superan el límite configurado, conservarlos todos y eliminar los temporales.")
    func loweringCapacityBelowKeptKeepsAllKeptAndDropsTemporaries() throws {
        var history = history(capacity: 10, temporaries: 3, kept: 4)
        let temporaryIDs = history.items.filter { !$0.isKept }.map(\.id)

        let evicted = try history.setCapacity(#require(HistoryCapacity(2)))

        #expect(Set(evicted) == Set(temporaryIDs))
        #expect(history.keptCount == 4)
        #expect(history.temporaryCount == 0)
        #expect(history.isFullOfKept)
    }

    @Test("El usuario podrá modificar el límite desde la configuración.")
    func changingCapacityEvictsOldestTemporariesOnly() throws {
        var history = history(capacity: 5, temporaries: 4, kept: 1)
        let oldestTwoTemporaries = history.items.filter { !$0.isKept }.suffix(2).map(\.id)

        let evicted = try history.setCapacity(#require(HistoryCapacity(3)))

        #expect(evicted == Array(oldestTwoTemporaries.reversed()))
        #expect(history.items.count == 3)
        #expect(history.capacity.value == 3)
    }

    @Test("Raising capacity evicts nothing")
    func raisingCapacityEvictsNothing() throws {
        var history = history(capacity: 3, temporaries: 3)
        #expect(try history.setCapacity(#require(HistoryCapacity(10))).isEmpty)
        #expect(history.items.count == 3)
    }
}

@Suite("Duplicates")
struct HistoryDuplicateTests {
    @Test("Evita duplicados en el historial: same content moves to the top")
    func duplicateMovesExistingToTop() {
        var history = History()
        let original = item("same", at: 1)
        _ = history.insert(original)
        _ = history.insert(item("other", at: 2))

        let outcome = history.insert(item("same", at: 3))

        #expect(outcome == .promotedExisting(original.id))
        #expect(history.items.count == 2)
        #expect(history.items.first?.id == original.id)
        #expect(history.items.first?.capturedAt == baseDate.addingTimeInterval(3))
    }

    @Test("A duplicate of a kept item stays kept and is accepted even when full")
    func duplicateOfKeptWhenFull() {
        var history = history(capacity: 1, kept: 1)
        let kept = history.items[0]

        let outcome = history.insert(item("kept-0", at: 100))

        #expect(outcome == .promotedExisting(kept.id))
        #expect(history.items.first?.isKept == true)
    }
}

@Suite("Keep and release")
struct HistoryKeepTests {
    @Test("Keeping assigns an accession number")
    func keepAssignsAccession() throws {
        var history = History()
        let clip = item("a")
        _ = history.insert(clip)

        try history.keep(clip.id, as: AccessionNumber(12))

        #expect(history.items[0].retention == .kept(AccessionNumber(12)))
        #expect(AccessionNumber(12).displayValue == "H·0012")
    }

    @Test("Keeping an unknown or already-kept item fails")
    func keepErrors() throws {
        var history = History()
        let clip = item("a")
        _ = history.insert(clip)
        try history.keep(clip.id, as: AccessionNumber(1))

        #expect(throws: HistoryError.alreadyKept) { try history.keep(clip.id, as: AccessionNumber(2)) }
        #expect(throws: HistoryError.notFound) { try history.keep(UUID(), as: AccessionNumber(3)) }
    }

    @Test("Releasing makes an item temporary again")
    func releaseMakesTemporary() throws {
        var history = History()
        let clip = item("a")
        _ = history.insert(clip)
        try history.keep(clip.id, as: AccessionNumber(1))

        try history.release(clip.id)

        #expect(history.items[0].retention == .temporary)
        #expect(throws: HistoryError.notKept) { try history.release(clip.id) }
    }

    @Test("Removing deletes temporary and kept items on explicit request")
    func removeDeletes() throws {
        var history = history(capacity: 5, temporaries: 1, kept: 1)
        for clip in history.items { try history.remove(clip.id) }
        #expect(history.items.isEmpty)
        #expect(throws: HistoryError.notFound) { try history.remove(UUID()) }
    }

    @Test("Clearing temporaries keeps the collection")
    func clearTemporaries() {
        var history = history(capacity: 5, temporaries: 3, kept: 2)
        let removed = history.removeAllTemporaries()
        #expect(removed.count == 3)
        #expect(history.keptCount == 2)
        #expect(history.temporaryCount == 0)
    }
}

@Suite("Promote")
struct HistoryPromoteTests {
    @Test("Copying an older item again moves it to the top with a new time, keeping its retention")
    func promote() throws {
        var history = History()
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        let older = ClipItem(kind: .plainText, contentHash: ContentHash("a"), capturedAt: base)
        let newer = ClipItem(kind: .plainText, contentHash: ContentHash("b"), capturedAt: base.addingTimeInterval(1))
        history.insert(older)
        history.insert(newer)
        try history.keep(older.id, as: AccessionNumber(3))

        try history.promote(older.id, at: base.addingTimeInterval(5))

        #expect(history.items.map(\.id) == [older.id, newer.id])
        #expect(history.items[0].capturedAt == base.addingTimeInterval(5))
        #expect(history.items[0].retention == .kept(AccessionNumber(3)))
    }

    @Test("Promoting an unknown item fails")
    func promoteUnknown() {
        var history = History()
        #expect(throws: HistoryError.notFound) { try history.promote(UUID(), at: .now) }
    }
}
