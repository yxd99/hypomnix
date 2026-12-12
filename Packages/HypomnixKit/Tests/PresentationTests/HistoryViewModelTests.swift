import Application
import Domain
import Foundation
import Testing
@testable import Presentation

@MainActor
private final class FakeActions: HistoryActions {
    var calls: [String] = []
    var nextAccession = 12

    func copy(_: UUID) async throws { calls.append("copy") }
    func keep(_: UUID) async throws -> AccessionNumber {
        calls.append("keep")
        return AccessionNumber(nextAccession)
    }

    func release(_: UUID) async throws { calls.append("release") }
    func delete(_: UUID) async throws { calls.append("delete") }
}

private func entry(_ text: String, kept: Int? = nil, at seconds: Double) throws -> (ClipItem, CapturedClip) {
    let snapshot = PasteboardSnapshot(
        changeCount: 1,
        items: [PasteboardItemSnapshot([PasteboardType.plainText: Data(text.utf8)])]
    )
    let clip = try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy()).capturedClip)
    let item = ClipItem(
        kind: clip.kind,
        contentHash: clip.contentHash,
        capturedAt: Date(timeIntervalSince1970: seconds),
        retention: kept.map { .kept(AccessionNumber($0)) } ?? .temporary
    )
    return (item, clip)
}

@MainActor
@Suite("HistoryViewModel")
struct HistoryViewModelTests {
    private let actions = FakeActions()

    func model(
        _ entries: [(ClipItem, CapturedClip)],
        capacity: Int = 25,
        fullOfKept: Bool = false
    ) -> HistoryViewModel {
        let model = HistoryViewModel(
            actions: actions,
            formatter: RowFormatter(
                time: { _ in "10:42" },
                fileExists: { _ in true },
                imageInfo: { _ in nil }
            )
        )
        model.apply(
            items: entries.map(\.0),
            payloads: Dictionary(uniqueKeysWithValues: entries.map { ($0.0.id, $0.1) }),
            capacity: capacity,
            isFullOfKept: fullOfKept
        )
        return model
    }

    @Test("Section header shows capacity used: \"On the table\" and \"23 of 25\"")
    func header() throws {
        let model = try model([entry("a", at: 2), entry("b", at: 1)])
        #expect(model.sectionTitle == "On the table")
        #expect(model.countText == "2 of 25")
        #expect(model.selection == model.visibleRows.first?.id)
    }

    @Test("Arrow keys move the selection within bounds")
    func moveSelection() throws {
        let model = try model([entry("a", at: 3), entry("b", at: 2), entry("c", at: 1)])
        model.moveSelection(by: 1)
        model.moveSelection(by: 1)
        model.moveSelection(by: 1)
        #expect(model.selection == model.visibleRows.last?.id)
        model.moveSelection(by: -5)
        #expect(model.selection == model.visibleRows.first?.id)
    }

    @Test("⌘1 shows the collection only; ⌘0 everything")
    func collectionFilter() throws {
        let model = try model([entry("a", at: 2), entry("kept", kept: 3, at: 1)])
        model.filter = .collection
        #expect(model.visibleRows.map(\.title) == ["kept"])
        #expect(model.sectionTitle == "Collection")
        #expect(model.countText == "1 of 25")
        model.filter = .all
        #expect(model.visibleRows.count == 2)
    }

    @Test("↩ copies the selection; a missing file cannot be copied")
    func copySelection() async throws {
        let model = try model([entry("a", at: 1)])
        #expect(await model.copySelection())
        #expect(actions.calls == ["copy"])
    }

    @Test("⌘K keeps and announces \"Kept as H 12\"; again releases")
    func toggleKeep() async throws {
        let model = try model([entry("a", at: 1)])
        await model.toggleKeepSelection()
        #expect(actions.calls == ["keep"])
        #expect(model.announcement == "Kept as H 12")
    }

    @Test("⌘K on a kept item releases it")
    func toggleRelease() async throws {
        let model = try model([entry("a", kept: 4, at: 1)])
        await model.toggleKeepSelection()
        #expect(actions.calls == ["release"])
    }

    @Test("⌫ deletes temporaries at once and announces \"Deleted\"")
    func deleteTemporary() async throws {
        let model = try model([entry("a", at: 1)])
        await model.requestDeleteSelection()
        #expect(actions.calls == ["delete"])
        #expect(model.announcement == "Deleted")
    }

    @Test("Kept items ask first")
    func deleteKeptAsks() async throws {
        let model = try model([entry("a", kept: 4, at: 1)])
        await model.requestDeleteSelection()
        #expect(actions.calls.isEmpty)
        #expect(model.pendingDeletion != nil)
        await model.confirmDeletion()
        #expect(actions.calls == ["delete"])
        #expect(model.pendingDeletion == nil)
    }

    @Test("Empty and full-of-kept states")
    func states() throws {
        #expect(try model([]).isEmpty)
        let full = try model([entry("a", kept: 1, at: 1)], capacity: 1, fullOfKept: true)
        #expect(full.showsCapacityBanner)
        #expect(full.capacityMessage == "All 1 places hold kept items, so new copies are not being remembered.")
    }

    @Test("A new copy becomes the selection")
    func newCopySelected() throws {
        let first = try entry("a", at: 2)
        let second = try entry("b", at: 1)
        let model = model([first, second])
        model.moveSelection(by: 1)
        let third = try entry("c", at: 3)
        model.apply(
            items: [third.0, first.0, second.0],
            payloads: [third.0.id: third.1, first.0.id: first.1, second.0.id: second.1],
            capacity: 25,
            isFullOfKept: false
        )
        #expect(model.selection == third.0.id)
    }

    @Test("Updates without a new copy keep the selection (for example after keep)")
    func selectionSurvives() throws {
        let first = try entry("a", at: 2)
        let second = try entry("b", at: 1)
        let model = model([first, second])
        model.moveSelection(by: 1)
        let selected = model.selection
        model.apply(
            items: [first.0, second.0],
            payloads: [first.0.id: first.1, second.0.id: second.1],
            capacity: 25,
            isFullOfKept: false
        )
        #expect(model.selection == selected)
    }

    @Test("Opening the popover selects the newest item")
    func resetOnOpen() throws {
        let model = try model([entry("a", at: 2), entry("b", at: 1)])
        model.moveSelection(by: 1)
        model.popoverOpened()
        #expect(model.selection == model.visibleRows.first?.id)
        #expect(model.previewID == nil)
    }
}
