import AppKit
import Application
import Testing
@testable import Infrastructure

/// Runs against a private named pasteboard, never the user's general pasteboard.
@MainActor
@Suite("SystemPasteboard (private pasteboard)")
struct SystemPasteboardTests {
    let raw = NSPasteboard(name: NSPasteboard.Name("dev.yesidhernandez.Hypomnix.tests.\(UUID().uuidString)"))

    @Test("Written representations read back with the origin marker")
    func roundTrip() {
        let pasteboard = SystemPasteboard(pasteboard: raw)
        defer { raw.releaseGlobally() }
        let before = pasteboard.changeCount

        let after = pasteboard.write([[
            PasteboardType.plainText: Data("hello".utf8),
            PasteboardType.hypomnixOrigin: Data(),
        ]])

        #expect(after > before)
        #expect(after == pasteboard.changeCount)
        let item = pasteboard.readSnapshot().items.first
        #expect(item?.data[PasteboardType.plainText] == Data("hello".utf8))
        #expect(item?.data[PasteboardType.hypomnixOrigin] != nil)
    }

    @Test("Several items are written as separate pasteboard items")
    func writesSeveralItems() {
        let pasteboard = SystemPasteboard(pasteboard: raw)
        defer { raw.releaseGlobally() }
        let urls = ["file:///tmp/a.txt", "file:///tmp/b.txt"]

        _ = pasteboard.write(urls.map { [PasteboardType.fileURL: Data($0.utf8)] })

        #expect(pasteboard.readSnapshot().items.compactMap { $0.data[PasteboardType.fileURL] } == urls
            .map { Data($0.utf8) })
    }

    @Test("Marker types are reported without reading their data")
    func markersDetected() {
        defer { raw.releaseGlobally() }
        raw.clearContents()
        let item = NSPasteboardItem()
        item.setString("secret", forType: .string)
        item.setData(Data("x".utf8), forType: NSPasteboard.PasteboardType(PasteboardType.concealed))
        raw.writeObjects([item])

        let snapshot = SystemPasteboard(pasteboard: raw).readSnapshot()

        #expect(snapshot.items.first?.data[PasteboardType.concealed] == Data())
    }

    @Test("Types outside the readable list are ignored")
    func unknownTypesIgnored() {
        defer { raw.releaseGlobally() }
        raw.clearContents()
        raw.setData(Data("x".utf8), forType: NSPasteboard.PasteboardType("com.example.private"))

        #expect(SystemPasteboard(pasteboard: raw).readSnapshot().items.first?.data.isEmpty == true)
    }

    @Test("Image data is not read when the item has text")
    func imageSkippedWhenTextPresent() {
        defer { raw.releaseGlobally() }
        raw.clearContents()
        let item = NSPasteboardItem()
        item.setString("caption", forType: .string)
        item.setData(Data([0x89, 0x50]), forType: .png)
        raw.writeObjects([item])

        let data = SystemPasteboard(pasteboard: raw).readSnapshot().items.first?.data

        #expect(data?[PasteboardType.plainText] == Data("caption".utf8))
        #expect(data?[PasteboardType.png] == nil)
    }

    @Test("Only the first image representation is read")
    func onlyFirstImageRead() {
        defer { raw.releaseGlobally() }
        raw.clearContents()
        let item = NSPasteboardItem()
        item.setData(Data([0x89, 0x50]), forType: .png)
        item.setData(Data([0x4D, 0x4D]), forType: .tiff)
        raw.writeObjects([item])

        let data = SystemPasteboard(pasteboard: raw).readSnapshot().items.first?.data

        #expect(data?[PasteboardType.png] == Data([0x89, 0x50]))
        #expect(data?[PasteboardType.tiff] == nil)
    }

    @Test("Items after the first are read for file references and markers only")
    func laterItemsReadFileURLsOnly() {
        defer { raw.releaseGlobally() }
        raw.clearContents()
        let first = NSPasteboardItem()
        first.setString("one", forType: .string)
        let second = NSPasteboardItem()
        second.setString("two", forType: .string)
        second.setData(Data("x".utf8), forType: NSPasteboard.PasteboardType(PasteboardType.concealed))
        raw.writeObjects([first, second])

        let items = SystemPasteboard(pasteboard: raw).readSnapshot().items

        #expect(items.count == 2)
        #expect(items[1].data[PasteboardType.plainText] == nil)
        #expect(items[1].data[PasteboardType.concealed] == Data())
    }

    @Test("Finder file references are read as URLs only")
    func fileURLs() throws {
        defer { raw.releaseGlobally() }
        raw.clearContents()
        let url = URL(fileURLWithPath: "/Users/demo/Budget-2027.xlsx")
        raw.writeObjects([url as NSURL])

        let snapshot = SystemPasteboard(pasteboard: raw).readSnapshot()
        let clip = try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy(captureFiles: true)).capturedClip)

        #expect(clip.fileURLs == [url])
    }
}
