internal import AppKit
public import Application
public import SwiftUI

/// The menu bar popover (design proposal §7). Presentational: all decisions live in `HistoryViewModel`.
public struct HistoryMenuView: View {
    @Bindable var model: HistoryViewModel
    let onOpenSettings: () -> Void
    let onClose: () -> Void

    public init(model: HistoryViewModel, onOpenSettings: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.model = model
        self.onOpenSettings = onOpenSettings
        self.onClose = onClose
    }

    public var body: some View {
        HistoryMenuContent(model: model, onOpenSettings: onOpenSettings, onClose: onClose)
            .themed()
    }
}

struct HistoryMenuContent: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable var model: HistoryViewModel
    let onOpenSettings: () -> Void
    let onClose: () -> Void
    @Environment(\.staticRendering) private var staticRendering
    @FocusState private var listFocused: Bool
    /// Owned here, not per row: when rows shift under a still pointer macOS sends no new hover event.
    @State private var hoveredID: UUID?
    @State private var thumbnails = RowThumbnailCache()

    private let rowHeight: CGFloat = 40

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if model.showsCapacityBanner {
                CapacityBanner(
                    message: model.capacityMessage,
                    onRaiseLimit: onOpenSettings,
                    onReviewCollection: { model.filter = .collection }
                )
                .padding(.horizontal, Space.large)
                .padding(.bottom, Space.medium)
            }
            // The preview opens in place, growing from the center: the popover keeps its width,
            // so macOS never re-centers it under the menu bar icon.
            ZStack {
                VStack(alignment: .leading, spacing: 0) {
                    if model.isEmpty {
                        EmptyStateView()
                    } else {
                        sectionHeader
                        list
                        footer
                    }
                }
                .opacity(previewed == nil ? 1 : 0)
                .accessibilityHidden(previewed != nil)
                if let (row, clip) = previewed {
                    PreviewPane(
                        row: row,
                        clip: clip,
                        onCopy: { copy(row.id) },
                        onClose: { model.previewID = nil }
                    )
                    .transition(
                        reduceMotion ? .opacity : .scale(scale: 0.96, anchor: .center)
                            .combined(with: .opacity)
                    )
                }
            }
            .frame(minHeight: previewed == nil ? nil : 320, alignment: .top)
        }
        .frame(width: Metrics.popoverWidth)
        .background(theme.wall)
        .animation(Motion.gated(Motion.preview, reduceMotion: reduceMotion), value: model.previewID)
        .focusable()
        .focused($listFocused)
        .focusEffectDisabled()
        .onAppear {
            listFocused = true
            hoveredID = nil
            if !staticRendering { model.popoverOpened() }
        }
        .onChange(of: model.visibleRows.map(\.id)) {
            hoveredID = nil
        }
        .onKeyPress(keys: [.upArrow, .downArrow, .return, .space, .escape, .delete, .deleteForward]) { handle($0) }
        .onKeyPress(characters: .init(charactersIn: "k10"), phases: .down) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            switch press.characters {
            case "k": Task { await model.toggleKeepSelection() }
            case "1": model.filter = .collection
            case "0": model.filter = .all
            default: return .ignored
            }
            return .handled
        }
        .onChange(of: model.announcement) { _, text in
            if let text { AccessibilityNotification.Announcement(text).post() }
        }
        .confirmationDialog(
            "Delete this kept item?",
            isPresented: Binding(get: { model.pendingDeletion != nil }, set: { if !$0 { model.cancelDeletion() } }),
            presenting: model.pendingDeletion
        ) { _ in
            Button("Delete", role: .destructive) { Task { await model.confirmDeletion() } }
            Button("Cancel", role: .cancel) { model.cancelDeletion() }
        } message: { row in
            if case let .accession(number) = row.trailing {
                Text("\(number) leaves the collection and is erased from this Mac.")
            }
        }
    }

    private var previewed: (HistoryRow, CapturedClip)? {
        guard let id = model.previewID, let row = model.visibleRows.first(where: { $0.id == id }),
              let clip = model.payloads[id] else { return nil }
        return (row, clip)
    }

    // MARK: Sections

    private var header: some View {
        HStack {
            Wordmark(height: 13)
            Spacer()
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.textSecondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(",", modifiers: .command)
            .help("Settings")
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, Space.large + Space.xsmall)
        .padding(.top, Space.large)
        .padding(.bottom, Space.medium)
    }

    private var sectionHeader: some View {
        HStack {
            Text(model.sectionTitle.uppercased())
                .font(Typography.section)
                .tracking(1)
                .foregroundStyle(theme.textSecondary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Text(model.countText)
                .font(Typography.metadata)
                .foregroundStyle(theme.textSecondary)
        }
        .padding(.horizontal, Space.large + Space.xsmall)
        .padding(.bottom, Space.small)
    }

    @ViewBuilder private var list: some View {
        let rows = model.visibleRows
        if staticRendering {
            // ImageRenderer does not draw ScrollView content; snapshots use a plain stack.
            VStack(spacing: Space.small) {
                ForEach(rows.prefix(Metrics.visibleRows)) { row in
                    LabelCardRow(
                        row: row,
                        thumbnail: thumbnail(row.id),
                        isSelected: row.id == model.selection,
                        isHovered: false,
                        stamped: false,
                        onCopy: {},
                        onPreview: {},
                        onToggleKeep: {},
                        onDelete: {}
                    )
                }
            }
            .padding(.horizontal, Space.large)
            .padding(.vertical, Space.tiny)
        } else {
            scrollingList(rows)
        }
    }

    private func scrollingList(_ rows: [HistoryRow]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: Space.small) {
                    ForEach(rows) { row in
                        LabelCardRow(
                            row: row,
                            thumbnail: thumbnail(row.id),
                            isSelected: row.id == model.selection,
                            isHovered: row.id == hoveredID,
                            stamped: row.id == model.justKept,
                            onCopy: { copy(row.id) },
                            onPreview: { model.selection = row.id; model.togglePreview() },
                            onToggleKeep: { model.selection = row.id; Task { await model.toggleKeepSelection() } },
                            onDelete: { model.selection = row.id; Task { await model.requestDeleteSelection() } }
                        )
                        .id(row.id)
                        .onTapGesture { copy(row.id) }
                        .onHover { hovering in
                            if hovering { hoveredID = row.id } else if hoveredID == row.id { hoveredID = nil }
                        }
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, Space.large)
                .padding(.vertical, Space.tiny)
                .animation(Motion.gated(Motion.arrival, reduceMotion: reduceMotion), value: rows.map(\.id))
            }
            .scrollIndicators(.automatic)
            .frame(height: listHeight(rows.count))
            .onChange(of: model.selection) { _, id in
                guard let id else { return }
                withAnimation(Motion.gated(Motion.preview, reduceMotion: reduceMotion)) { proxy.scrollTo(id) }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            let hidden = model.visibleRows.count - Metrics.visibleRows
            if hidden > 0 {
                Rectangle().fill(theme.hairline).frame(height: 1)
                Text("\(hidden) more below")
                    .font(Typography.metadata)
                    .foregroundStyle(theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Space.medium)
            }
            Rectangle().fill(theme.hairline).frame(height: 1)
            HStack(spacing: Space.large) {
                KeyHint(action: "Copy", key: "↩")
                KeyHint(action: "Preview", key: "␣")
                KeyHint(action: model.selectedRow?.isKept == true ? "Release" : "Keep", key: "⌘K")
                Spacer()
                KeyHint(
                    action: model.filter == .collection ? "Everything" : "Collection",
                    key: model.filter == .collection ? "⌘0" : "⌘1"
                )
            }
            .padding(.horizontal, Space.large + Space.xsmall)
            .padding(.vertical, Space.medium)
        }
        .padding(.top, Space.small)
    }

    // MARK: Behavior

    private func listHeight(_ count: Int) -> CGFloat {
        let visible = CGFloat(min(count, Metrics.visibleRows))
        return visible * rowHeight + max(visible - 1, 0) * Space.small + Space.xsmall
    }

    private func thumbnail(_ id: UUID) -> NSImage? {
        model.payloads[id].flatMap { thumbnails.thumbnail(for: id, clip: $0) }
    }

    private func copy(_ id: UUID) {
        model.selection = id
        Task {
            if await model.copySelection() { onClose() }
        }
    }

    private func handle(_ press: KeyPress) -> KeyPress.Result {
        switch press.key {
        case .upArrow: moveSelection(by: -1)
        case .downArrow: moveSelection(by: 1)
        case .escape:
            guard model.previewID != nil else { return .ignored }
            model.previewID = nil
        case .return:
            if let id = model.selection { copy(id) }
        case .space: model.togglePreview()
        case .delete, .deleteForward: Task { await model.requestDeleteSelection() }
        default: return .ignored
        }
        return .handled
    }

    /// With the preview open, arrows move through items and the preview follows.
    private func moveSelection(by offset: Int) {
        model.moveSelection(by: offset)
        if model.previewID != nil { model.previewID = model.selection }
    }
}

extension EnvironmentValues {
    /// Set by snapshot renders only.
    @Entry var staticRendering: Bool = false
}

struct KeyHint: View {
    @Environment(\.theme) private var theme
    let action: String
    let key: String

    var body: some View {
        HStack(spacing: Space.xsmall) {
            Text(action)
            Text(key)
                .padding(.horizontal, Space.xsmall)
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(theme.strong, lineWidth: 1))
        }
        .font(Typography.metadata)
        .foregroundStyle(theme.textSecondary)
        .accessibilityElement(children: .combine)
    }
}

/// Shown while every place holds a kept item (design proposal §7.2).
struct CapacityBanner: View {
    @Environment(\.theme) private var theme
    let message: String
    let onRaiseLimit: () -> Void
    let onReviewCollection: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.small) {
            Text("No room on the table")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.textPrimary)
            Text(message)
                .font(Typography.metadata)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Space.medium) {
                Button("Raise limit…", action: onRaiseLimit)
                Button("Review collection", action: onReviewCollection)
            }
            .controlSize(.small)
            .padding(.top, Space.xsmall)
        }
        .padding(Space.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.label, in: RoundedRectangle(cornerRadius: Radius.label, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.label, style: .continuous).strokeBorder(
            theme.strong,
            lineWidth: 1
        ))
    }
}

/// First run, or after clearing (design proposal §7.2).
struct EmptyStateView: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: Space.large) {
            RoundedRectangle(cornerRadius: Radius.label, style: .continuous)
                .fill(theme.label)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.label, style: .continuous)
                        .strokeBorder(theme.hairline, lineWidth: 1)
                )
                .frame(width: 72, height: 44)
                .accessibilityHidden(true)
            Text("Your memory is waiting.")
                .font(Typography.emptyHeadline)
                .foregroundStyle(theme.textPrimary)
            Text("Copy anything. It stays here until you quit, unless you keep it.")
                .font(Typography.metadata)
                .foregroundStyle(theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Space.xxxlarge)
        .padding(.vertical, Space.xxxlarge + Space.large)
        .frame(maxWidth: .infinity)
    }
}
