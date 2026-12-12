import Application
import CryptoKit
import Domain
import Foundation
import Testing
@testable import Infrastructure

/// Kept file references must survive rename and move (user decision, Phase 6 L2).
@Suite("Kept file references")
struct KeptFileBookmarkTests {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("hypomnix-files-\(UUID().uuidString)")
    let key = SymmetricKey(size: .bits256)

    func repository() throws -> SQLiteKeptRepository {
        try SQLiteKeptRepository(
            directory: root.appendingPathComponent("store"),
            key: key,
            bookmarker: SystemFileBookmarker()
        )
    }

    func makeFile(_ name: String) throws -> URL {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let url = root.appendingPathComponent(name)
        try Data("budget".utf8).write(to: url)
        return url.resolvingSymlinksInPath()
    }

    func record(for url: URL) throws -> KeptRecord {
        let snapshot = PasteboardSnapshot(changeCount: 1, items: [
            PasteboardItemSnapshot([PasteboardType.fileURL: Data(url.absoluteString.utf8)]),
        ])
        let clip = try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy(captureFiles: true)).capturedClip)
        let item = ClipItem(
            kind: .fileReference,
            contentHash: clip.contentHash,
            capturedAt: Date(timeIntervalSince1970: 1_800_000_000),
            retention: .kept(AccessionNumber(1))
        )
        return KeptRecord(item: item, clip: clip, keptAt: Date(timeIntervalSince1970: 1_800_000_001))
    }

    @Test("A renamed file is found at its new name")
    func rename() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let original = try makeFile("Budget-2027.xlsx")
        try await repository().save(record(for: original))
        let renamed = root.appendingPathComponent("Budget-2027-final.xlsx").resolvingSymlinksInPath()
        try FileManager.default.moveItem(at: original, to: renamed)

        let clip = try #require(try await repository().loadAll().records.first?.clip)

        #expect(clip.fileURLs.map(\.lastPathComponent) == ["Budget-2027-final.xlsx"])
        #expect(clip.representations[PasteboardType.fileURL].flatMap { String(bytes: $0, encoding: .utf8) }?
            .hasSuffix("Budget-2027-final.xlsx") == true)
    }

    @Test("A file moved to another folder is found there")
    func move() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let original = try makeFile("Notes.txt")
        try await repository().save(record(for: original))
        let folder = root.appendingPathComponent("Archive")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: original, to: folder.appendingPathComponent("Notes.txt"))

        let url = try #require(try await repository().loadAll().records.first?.clip.fileURLs.first)

        #expect(url.deletingLastPathComponent().lastPathComponent == "Archive")
    }

    @Test("A deleted file keeps its last known location")
    func deleted() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let original = try makeFile("Gone.txt")
        try await repository().save(record(for: original))
        try FileManager.default.removeItem(at: original)

        let url = try #require(try await repository().loadAll().records.first?.clip.fileURLs.first)

        #expect(url.lastPathComponent == "Gone.txt")
    }
}
