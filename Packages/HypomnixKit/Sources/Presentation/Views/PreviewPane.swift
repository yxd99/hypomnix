internal import AppKit
public import Application
internal import ImageIO
public import SwiftUI

/// Side preview (design proposal §7.2, §9): content first, then Type / Size / Copied / Status.
struct PreviewPane: View {
    @Environment(\.theme) private var theme
    let row: HistoryRow
    let clip: CapturedClip
    let onCopy: () -> Void
    let onClose: () -> Void

    /// Explicit way back to the list; Esc does the same.
    private var backBar: some View {
        HStack {
            Button(action: onClose) {
                HStack(spacing: Space.xsmall) {
                    Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold))
                    Text("Back")
                }
                .font(Typography.metadata)
                .foregroundStyle(theme.textSecondary)
                .padding(.vertical, Space.xsmall)
                .padding(.trailing, Space.medium)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Back to the list (Esc)")
            .accessibilityLabel("Back to the list")
            Spacer()
            if !row.isMissing {
                Button(action: onCopy) {
                    HStack(spacing: Space.xsmall) {
                        Image(systemName: "doc.on.doc").font(.system(size: 11, weight: .semibold))
                        Text("Copy")
                        Text("↩")
                            .padding(.horizontal, Space.xsmall)
                            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(theme.strong, lineWidth: 1))
                            .accessibilityHidden(true)
                    }
                    .font(Typography.metadata)
                    .foregroundStyle(theme.textPrimary)
                    .padding(.vertical, Space.xsmall)
                    .padding(.horizontal, Space.small)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Copy this item (Return)")
                .accessibilityLabel("Copy")
            }
            Text("Esc")
                .font(Typography.metadata)
                .foregroundStyle(theme.textSecondary)
                .padding(.horizontal, Space.small)
                .padding(.vertical, 1)
                .overlay(RoundedRectangle(cornerRadius: Radius.control).strokeBorder(theme.hairline, lineWidth: 1))
                .accessibilityHidden(true)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.large) {
            backBar
            content
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(Space.large)
                .background(theme.label, in: RoundedRectangle(cornerRadius: Radius.label, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.label, style: .continuous)
                        .strokeBorder(row.isKept ? theme.kept : theme.hairline, lineWidth: 1)
                )
            Grid(alignment: .leading, horizontalSpacing: Space.large, verticalSpacing: Space.xsmall) {
                ForEach(metadata, id: \.0) { name, value in
                    GridRow {
                        Text(name).foregroundStyle(theme.textSecondary)
                        Text(value).foregroundStyle(theme.textPrimary).lineLimit(2)
                    }
                }
            }
            .font(Typography.metadata)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Space.large)
        .padding(.bottom, Space.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(theme.wall)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, onClose)
        .accessibilityLabel("Preview")
    }

    @ViewBuilder private var content: some View {
        switch clip.kind {
        case .image:
            if let image = Self.thumbnail(clip) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 220)
                    .accessibilityLabel("Image preview")
            }
        case .fileReference:
            VStack(alignment: .leading, spacing: Space.small) {
                if let url = clip.fileURLs.first, !row.isMissing {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                        .resizable().frame(width: 48, height: 48)
                        .accessibilityHidden(true)
                }
                Text(row.title).font(Typography.preview).foregroundStyle(theme.textPrimary)
                if let detail = row.detail {
                    Text(detail).font(Typography.metadata).foregroundStyle(theme.textSecondary)
                }
            }
        case .plainText, .richText, .html:
            Text(clip.previewText)
                .font(Typography.preview)
                .foregroundStyle(theme.textPrimary)
                .textSelection(.enabled)
                .lineLimit(18)
        }
    }

    private var metadata: [(String, String)] {
        var rows: [(String, String)] = [("Type", typeText)]
        if let size = sizeText { rows.append(("Size", size)) }
        if case let .time(time) = row.trailing { rows.append(("Copied", "Today \(time)")) }
        rows.append(("Status", row.isKept ? "Kept · \(accession)" : "On the table · forgotten on quit"))
        return rows
    }

    private var accession: String {
        if case let .accession(number) = row.trailing { return number }
        return ""
    }

    private var typeText: String {
        switch clip.kind {
        case .plainText: "Plain text · \(clip.previewText.count) characters"
        case .richText: "Rich text · \(clip.previewText.count) characters"
        case .html: "HTML · \(clip.previewText.count) characters"
        case .image: Self.imageInfo(clip).map { "\($0.type) image" } ?? "Image"
        case .fileReference: clip.fileURLs.count > 1 ? "\(clip.fileURLs.count) file references" : "File reference"
        }
    }

    private var sizeText: String? {
        guard clip.kind == .image, let info = Self.imageInfo(clip) else { return nil }
        let bytes = ByteCountFormatter.string(fromByteCount: Int64(info.byteCount), countStyle: .file)
        return "\(info.width) × \(info.height) · \(bytes)"
    }

    /// Largest image the preview decodes, in pixels. Read from the header first, so a small file
    /// that claims huge dimensions is never expanded in memory.
    nonisolated static let maxPreviewPixels = 50_000_000

    /// Downsampled once to at most `maxPixelSize` px; the original stays untouched for copying.
    nonisolated static func thumbnail(_ clip: CapturedClip, maxPixelSize: Int = 520) -> NSImage? {
        guard let info = imageInfo(clip), info.width * info.height <= maxPreviewPixels,
              let data = clip.representations.values.first,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    }

    nonisolated static func imageInfo(_ clip: CapturedClip) -> ImageInfo? {
        guard clip.kind == .image, let (type, data) = clip.representations.first,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        let name = type.split(separator: ".").last.map { $0.uppercased() } ?? "Image"
        return ImageInfo(width: width, height: height, type: name, byteCount: data.count)
    }
}

public extension RowFormatter {
    /// Formatter wired to the real clock, file system and image metadata.
    static let live = RowFormatter(
        time: { $0.formatted(date: .omitted, time: .shortened) },
        fileExists: { FileManager.default.fileExists(atPath: $0.path) },
        imageInfo: { PreviewPane.imageInfo($0) }
    )
}
