internal import AppKit
public import SwiftUI

/// One history item drawn as a museum label card (design proposal §6, §9).
/// Kept: the whole 1 pt frame turns bronze and the accession number replaces the time.
struct LabelCardRow: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let row: HistoryRow
    /// Image items show their picture instead of the generic glyph.
    var thumbnail: NSImage?
    let isSelected: Bool
    let isHovered: Bool
    let stamped: Bool
    let onCopy: () -> Void
    let onPreview: () -> Void
    let onToggleKeep: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: Space.medium) {
            leading
            VStack(alignment: .leading, spacing: Space.tiny) {
                Text(row.title)
                    .font(Typography.preview)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let detail = row.detail {
                    Text(detail)
                        .font(Typography.metadata)
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: Space.medium)
            if isSelected || isHovered {
                actions
            } else {
                trailing
            }
        }
        .padding(.horizontal, Space.large)
        .padding(.vertical, Space.medium)
        .frame(minHeight: 40)
        .background(background, in: shape)
        .overlay(shape.strokeBorder(frameColor, lineWidth: 1))
        .shadow(color: .black.opacity(isSelected ? 0.12 : 0), radius: 1, y: 1)
        .opacity(row.isMissing ? 0.55 : 1)
        .contentShape(shape)
        .animation(
            Motion.gated(row.isKept ? Motion.keep : Motion.release, reduceMotion: reduceMotion),
            value: row.isKept
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.accessibilityLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: "Copy again", onCopy)
        .accessibilityAction(named: "Preview", onPreview)
        .accessibilityAction(named: row.isKept ? "Release" : "Keep", onToggleKeep)
        .accessibilityAction(named: "Delete", onDelete)
    }

    @ViewBuilder private var leading: some View {
        if let thumbnail {
            Image(nsImage: thumbnail)
                .resizable()
                .scaledToFill()
                .frame(width: 28, height: 28)
                .clipShape(RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .strokeBorder(theme.hairline, lineWidth: 1)
                )
                .accessibilityHidden(true)
        } else {
            Image(systemName: row.glyph.symbolName)
                .font(.system(size: 12))
                .foregroundStyle(theme.textSecondary)
                .frame(width: 16)
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.label, style: .continuous)
    }

    private var background: Color {
        isHovered && !isSelected ? theme.labelHover : theme.label
    }

    private var frameColor: Color {
        if row.isKept { return theme.kept }
        if isSelected { return theme.textPrimary }
        return isHovered ? theme.strong : theme.hairline
    }

    @ViewBuilder private var trailing: some View {
        switch row.trailing {
        case let .time(time):
            Text(time)
                .font(Typography.metadata)
                .foregroundStyle(theme.textSecondary)
        case let .accession(number):
            Text(number)
                .font(Typography.accession)
                .foregroundStyle(theme.kept)
                .transition(reduceMotion ? .identity : .scale(scale: 1.6).combined(with: .opacity))
                .id(stamped ? "stamped-\(number)" : number)
        }
    }

    /// Copy again, Preview, Keep/Release, then Delete set apart by empty space.
    private var actions: some View {
        HStack(spacing: Space.xsmall) {
            RowActionButton(symbol: "doc.on.doc", label: "Copy again", tint: theme.textSecondary, action: onCopy)
                .disabled(row.isMissing)
            RowActionButton(symbol: "eye", label: "Preview", tint: theme.textSecondary, action: onPreview)
            RowActionButton(
                symbol: row.isKept ? "rectangle.badge.minus" : "rectangle.badge.plus",
                label: row.isKept ? "Release" : "Keep",
                tint: theme.kept,
                action: onToggleKeep
            )
            Spacer().frame(width: Space.large)
            RowActionButton(symbol: "trash", label: "Delete", tint: theme.destructive, action: onDelete)
        }
    }
}

struct RowActionButton: View {
    @Environment(\.theme) private var theme
    let symbol: String
    let label: String
    let tint: Color
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12))
                .foregroundStyle(tint)
                .frame(width: 22, height: 22)
                .background(
                    isHovered ? theme.labelHover : .clear,
                    in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                )
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
        .onHover { isHovered = $0 }
    }
}
