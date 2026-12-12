public import Application
public import Domain
public import Foundation

/// Turns a history item and its content into display text. Pure apart from the injected lookups.
public struct RowFormatter: Sendable {
    public let time: @Sendable (Date) -> String
    public let fileExists: @Sendable (URL) -> Bool
    public let imageInfo: @Sendable (CapturedClip) -> ImageInfo?

    public init(
        time: @escaping @Sendable (Date) -> String,
        fileExists: @escaping @Sendable (URL) -> Bool,
        imageInfo: @escaping @Sendable (CapturedClip) -> ImageInfo?
    ) {
        self.time = time
        self.fileExists = fileExists
        self.imageInfo = imageInfo
    }

    public func row(for item: ClipItem, clip: CapturedClip) -> HistoryRow {
        let copiedAt = time(item.capturedAt)
        var accession: AccessionNumber?
        if case let .kept(number) = item.retention { accession = number }
        let content = describe(clip)

        let status = if let accession {
            "Kept, number H \(accession.value)."
        } else {
            "Copied \(copiedAt). Temporary."
        }
        return HistoryRow(
            id: item.id,
            glyph: content.glyph,
            title: content.title,
            detail: content.detail,
            trailing: accession.map { .accession($0.displayValue) } ?? .time(copiedAt),
            isKept: accession != nil,
            isMissing: content.isMissing,
            accessibilityLabel: "\(content.spokenKind). \(content.title). \(status)"
        )
    }

    private struct Content {
        var glyph: RowGlyph
        var title: String
        var detail: String?
        var isMissing = false
        var spokenKind: String
    }

    private func describe(_ clip: CapturedClip) -> Content {
        switch clip.kind {
        case .plainText, .richText, .html:
            let title = Self.oneLine(clip.previewText)
            if clip.kind == .plainText, let link = Self.link(title) {
                return Content(glyph: .link, title: link, spokenKind: "Link")
            }
            let glyph: RowGlyph = clip.kind == .richText ? .richText : (clip.kind == .html ? .html : .text)
            return Content(glyph: glyph, title: title, spokenKind: "Text")
        case .image:
            let detail = imageInfo(clip).map { "\($0.width) × \($0.height) · \($0.type)" }
            return Content(glyph: .image, title: "Image", detail: detail, spokenKind: "Image")
        case .fileReference:
            return fileContent(clip.fileURLs)
        }
    }

    private func fileContent(_ urls: [URL]) -> Content {
        guard let first = urls.first else { return Content(glyph: .missingFile, title: "File", spokenKind: "File") }
        let title = urls.count > 1 ? "\(first.lastPathComponent) + \(urls.count - 1) more" : first.lastPathComponent
        guard urls.allSatisfy(fileExists) else {
            return Content(
                glyph: .missingFile,
                title: title,
                detail: "Moved or deleted",
                isMissing: true,
                spokenKind: "File"
            )
        }
        let folders = first.deletingLastPathComponent().pathComponents.suffix(2).filter { $0 != "/" }
        return Content(glyph: .file, title: title, detail: folders.joined(separator: " › "), spokenKind: "File")
    }

    static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func link(_ text: String) -> String? {
        guard !text.contains(" "), let url = URL(string: text), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", let host = url.host() else { return nil }
        let path = url.path() == "/" ? "" : url.path()
        return host + path
    }
}
