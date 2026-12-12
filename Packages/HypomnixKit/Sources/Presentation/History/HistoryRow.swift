public import Domain
public import Foundation

public enum RowGlyph: Sendable, Equatable {
    case text, richText, html, image, file, missingFile, link

    /// SF Symbol name (design proposal §5).
    public var symbolName: String {
        switch self {
        case .text: "text.alignleft"
        case .richText: "textformat"
        case .html: "chevron.left.forwardslash.chevron.right"
        case .image: "photo"
        case .file: "doc"
        case .missingFile: "questionmark.folder"
        case .link: "link"
        }
    }
}

public enum RowTrailing: Sendable, Equatable {
    case time(String)
    case accession(String)
}

/// Everything a row view needs, already formatted.
public struct HistoryRow: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let glyph: RowGlyph
    public let title: String
    public let detail: String?
    public let trailing: RowTrailing
    public let isKept: Bool
    public let isMissing: Bool
    public let accessibilityLabel: String
}

public struct ImageInfo: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public let type: String
    public let byteCount: Int

    public init(width: Int, height: Int, type: String, byteCount: Int) {
        self.width = width
        self.height = height
        self.type = type
        self.byteCount = byteCount
    }
}
