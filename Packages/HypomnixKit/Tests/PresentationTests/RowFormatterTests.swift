import Application
import Domain
import Foundation
import Testing
@testable import Presentation

private func clip(_ types: [String: Data], files: Bool = false) throws -> CapturedClip {
    let snapshot = PasteboardSnapshot(changeCount: 1, items: [PasteboardItemSnapshot(types)])
    return try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy(captureFiles: files)).capturedClip)
}

private func item(_ clip: CapturedClip, kept: Int? = nil) -> ClipItem {
    ClipItem(
        kind: clip.kind,
        contentHash: clip.contentHash,
        capturedAt: Date(timeIntervalSince1970: 0),
        retention: kept.map { .kept(AccessionNumber($0)) } ?? .temporary
    )
}

@Suite("RowFormatter")
struct RowFormatterTests {
    let formatter = RowFormatter(time: { _ in "10:42" }, fileExists: { _ in true }, imageInfo: { _ in nil })

    @Test("Temporary text row: one-line preview, time, VoiceOver label (§11)")
    func textRow() throws {
        let clip = try clip([PasteboardType.plainText: Data("Meeting moved to 4:30,\n  room 3B".utf8)])
        let row = formatter.row(for: item(clip), clip: clip)

        #expect(row.title == "Meeting moved to 4:30, room 3B")
        #expect(row.trailing == .time("10:42"))
        #expect(row.glyph == .text)
        #expect(row.accessibilityLabel == "Text. Meeting moved to 4:30, room 3B. Copied 10:42. Temporary.")
    }

    @Test("Kept row shows H·0012 instead of the time")
    func keptRow() throws {
        let clip = try clip([PasteboardType.plainText: Data("Wi-Fi guest code: atlas-river-77".utf8)])
        let row = formatter.row(for: item(clip, kept: 12), clip: clip)

        #expect(row.trailing == .accession("H·0012"))
        #expect(row.isKept)
        #expect(row.accessibilityLabel == "Text. Wi-Fi guest code: atlas-river-77. Kept, number H 12.")
    }

    @Test("A copied web address shows as a link without its scheme")
    func link() throws {
        let clip = try clip([PasteboardType.plainText: Data("https://apple.com/macos".utf8)])
        let row = formatter.row(for: item(clip), clip: clip)
        #expect(row.glyph == .link)
        #expect(row.title == "apple.com/macos")
    }

    @Test("Images show dimensions and type")
    func image() throws {
        let formatter = RowFormatter(
            time: { _ in "10:31" },
            fileExists: { _ in true },
            imageInfo: { _ in ImageInfo(
                width: 1440,
                height: 900,
                type: "PNG",
                byteCount: 412_000
            ) }
        )
        let clip = try clip([PasteboardType.png: Data(repeating: 1, count: 16)])
        let row = formatter.row(for: item(clip), clip: clip)
        #expect(row.glyph == .image)
        #expect(row.title == "Image")
        #expect(row.detail == "1440 × 900 · PNG")
    }

    @Test("Files show name and parent folders; missing files dim and say so")
    func files() throws {
        let clip = try clip(
            [PasteboardType.fileURL: Data("file:///Users/demo/Documents/Finance/Budget-2027.xlsx".utf8)],
            files: true
        )
        let present = formatter.row(for: item(clip), clip: clip)
        #expect(present.title == "Budget-2027.xlsx")
        #expect(present.detail == "Documents › Finance")
        #expect(present.glyph == .file)
        #expect(!present.isMissing)

        let gone = RowFormatter(time: { _ in "09:02" }, fileExists: { _ in false }, imageInfo: { _ in nil })
            .row(for: item(clip), clip: clip)
        #expect(gone.isMissing)
        #expect(gone.detail == "Moved or deleted")
        #expect(gone.glyph == .missingFile)
    }

    @Test("Rich text and HTML use their own glyphs")
    func richGlyphs() throws {
        let rich = try clip([PasteboardType.rtf: Data("{\\rtf1 hi}".utf8), PasteboardType.plainText: Data("hi".utf8)])
        let html = try clip([PasteboardType.html: Data("<b>hi</b>".utf8), PasteboardType.plainText: Data("hi".utf8)])
        #expect(formatter.row(for: item(rich), clip: rich).glyph == .richText)
        #expect(formatter.row(for: item(html), clip: html).glyph == .html)
    }
}
