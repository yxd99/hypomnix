import AppKit
import Application
import Testing
@testable import Infrastructure

/// Runs against a private named pasteboard, never the user's general pasteboard.
@MainActor
@Suite("SystemPasteboard (private pasteboard)")
struct SystemPasteboardTests {
    let raw = NSPasteboard(name: NSPasteboard.Name("app.hypomnix.tests.\(UUID().uuidString)"))

    @Test("Written representations read back with the origin marker")
    func roundTrip() {
        let pasteboard = SystemPasteboard(pasteboard: raw)
        defer { raw.releaseGlobally() }
        let before = pasteboard.changeCount

        let after = pasteboard.write([
            PasteboardType.plainText: Data("hello".utf8),
            PasteboardType.hypomnixOrigin: Data(),
        ])

        #expect(after > before)
        #expect(after == pasteboard.changeCount)
        let item = pasteboard.readSnapshot().items.first
        #expect(item?.data[PasteboardType.plainText] == Data("hello".utf8))
        #expect(item?.data[PasteboardType.hypomnixOrigin] != nil)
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
