public import Application
public import Domain
public import Foundation
public import Observation

/// What the popover can ask the app to do.
@MainActor
public protocol HistoryActions: AnyObject {
    func copy(_ id: UUID) async throws
    func keep(_ id: UUID) async throws -> AccessionNumber
    func release(_ id: UUID) async throws
    func delete(_ id: UUID) async throws
}

public enum HistoryFilter: Sendable, Equatable {
    case all
    case collection
}

/// Container logic for the popover: rows, selection, filter and actions. Views stay presentational.
@MainActor
@Observable
public final class HistoryViewModel {
    public private(set) var rows: [HistoryRow] = []
    public var filter: HistoryFilter = .all {
        didSet { keepSelectionVisible() }
    }

    public var selection: UUID?
    public var previewID: UUID?
    public private(set) var pendingDeletion: HistoryRow?
    /// Last VoiceOver announcement ("Kept as H 12", "Deleted").
    public private(set) var announcement: String?
    /// Accession number that just stamped in, for the keep animation.
    public private(set) var justKept: UUID?
    public private(set) var capacity = 25
    public private(set) var isFullOfKept = false
    public private(set) var payloads: [UUID: CapturedClip] = [:]

    @ObservationIgnored private let actions: any HistoryActions
    @ObservationIgnored private let formatter: RowFormatter

    public init(actions: any HistoryActions, formatter: RowFormatter) {
        self.actions = actions
        self.formatter = formatter
    }

    // MARK: Derived state

    public var visibleRows: [HistoryRow] {
        filter == .collection ? rows.filter(\.isKept) : rows
    }

    public var sectionTitle: String {
        filter == .collection ? "Collection" : "On the table"
    }

    public var countText: String {
        "\(visibleRows.count) of \(capacity)"
    }

    public var isEmpty: Bool { rows.isEmpty }
    public var showsCapacityBanner: Bool { isFullOfKept }
    public var capacityMessage: String {
        "All \(capacity) places hold kept items, so new copies are not being remembered."
    }

    public var selectedRow: HistoryRow? {
        visibleRows.first { $0.id == selection }
    }

    // MARK: Input

    public func apply(items: [ClipItem], payloads: [UUID: CapturedClip], capacity: Int, isFullOfKept: Bool) {
        self.payloads = payloads
        self.capacity = capacity
        self.isFullOfKept = isFullOfKept
        let previousIDs = Set(rows.map(\.id))
        rows = items.compactMap { item in payloads[item.id].map { formatter.row(for: item, clip: $0) } }
        // A new copy arriving at the top becomes the selection; other updates keep it.
        if let newest = visibleRows.first, !previousIDs.isEmpty, !previousIDs.contains(newest.id) {
            selection = newest.id
        }
        keepSelectionVisible()
        if let previewID, !rows.contains(where: { $0.id == previewID }) { self.previewID = nil }
    }

    // MARK: Commands

    public func moveSelection(by offset: Int) {
        let visible = visibleRows
        guard !visible.isEmpty else { return }
        let current = visible.firstIndex { $0.id == selection } ?? 0
        selection = visible[min(max(current + offset, 0), visible.count - 1)].id
    }

    /// Copies the selected item back to the pasteboard. Returns true when the popover should close.
    @discardableResult
    public func copySelection() async -> Bool {
        guard let row = selectedRow, !row.isMissing else { return false }
        do {
            try await actions.copy(row.id)
            return true
        } catch {
            return false
        }
    }

    public func toggleKeepSelection() async {
        guard let row = selectedRow else { return }
        do {
            if row.isKept {
                try await actions.release(row.id)
                announcement = "Released"
            } else {
                let number = try await actions.keep(row.id)
                justKept = row.id
                announcement = "Kept as H \(number.value)"
            }
        } catch {
            announcement = row.isKept ? "Could not release" : "Could not keep"
        }
    }

    /// Temporary items go at once; kept items ask first.
    public func requestDeleteSelection() async {
        guard let row = selectedRow else { return }
        if row.isKept {
            pendingDeletion = row
        } else {
            await delete(row.id)
        }
    }

    public func confirmDeletion() async {
        guard let row = pendingDeletion else { return }
        pendingDeletion = nil
        await delete(row.id)
    }

    public func cancelDeletion() {
        pendingDeletion = nil
    }

    /// Each time the popover opens it starts at the newest item, with no preview.
    public func popoverOpened() {
        selection = visibleRows.first?.id
        previewID = nil
    }

    public func togglePreview() {
        previewID = previewID == nil ? selection : nil
    }

    private func delete(_ id: UUID) async {
        do {
            try await actions.delete(id)
            announcement = "Deleted"
        } catch {
            announcement = "Could not delete"
        }
    }

    private func keepSelectionVisible() {
        if selection == nil || !visibleRows.contains(where: { $0.id == selection }) {
            selection = visibleRows.first?.id
        }
    }
}
