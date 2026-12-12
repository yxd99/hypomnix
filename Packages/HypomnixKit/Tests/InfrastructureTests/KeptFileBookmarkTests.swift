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
        #expect(try await repository().loadAll().records.first?.missingFileURLs == [])
        #expect(clip.representations[PasteboardType.fileURL].flatMap { String(bytes: $0, encoding: .utf8) }?
            .hasSuffix("Budget-2027-final.xlsx") == true)
    }

    @Test("The preview shows the new name after a rename")
    func previewFollowsRename() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let original = try makeFile("Budget-2027.xlsx")
        try await repository().save(record(for: original))
        let renamed = root.appendingPathComponent("Budget-2027-final.xlsx").resolvingSymlinksInPath()
        try FileManager.default.moveItem(at: original, to: renamed)

        let clip = try #require(try await repository().loadAll().records.first?.clip)

        #expect(clip.previewText == "Budget-2027-final.xlsx")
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

        let record = try #require(try await repository().loadAll().records.first)

        #expect(record.clip.fileURLs.map(\.lastPathComponent) == ["Gone.txt"])
        #expect(record.missingFileURLs.map(\.lastPathComponent) == ["Gone.txt"])
    }
}

/// Bookmarks keyed by their bytes, so tests control resolution and staleness.
private final class ScriptedBookmarker: FileBookmarking, @unchecked Sendable {
    var resolutions: [Data: ResolvedBookmark] = [:]
    func bookmark(for _: URL) -> Data? { nil }
    func resolve(_ data: Data) -> ResolvedBookmark? { resolutions[data] }
}

@Suite("Kept file references: refresh safety")
struct KeptBookmarkRefreshTests {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("hypomnix-refresh-\(UUID().uuidString)")
    let key = SymmetricKey(size: .bits256)

    @Test("Refreshing one stale bookmark never erases another file's bookmark")
    func refreshKeepsUnresolvedBookmarks() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let fileA = URL(fileURLWithPath: "/Volumes/Work/a.txt")
        let fileB = URL(fileURLWithPath: "/Volumes/Backup/b.txt")
        let first = ScriptedBookmarker()
        let repository = try SQLiteKeptRepository(directory: root, key: key, bookmarker: first)
        try await repository.save(fileRecord([fileA, fileB]), bookmarks: [Data("A".utf8), Data("B".utf8)])

        // Launch 1: A was moved (stale, refreshed to A2); B's volume is not mounted.
        first.resolutions = [Data("A".utf8): ResolvedBookmark(
            url: URL(fileURLWithPath: "/Volumes/Work/moved/a.txt"),
            refreshed: Data("A2".utf8)
        )]
        _ = try await repository.loadAll()

        // Launch 2: B's volume is back and B moved too.
        let second = ScriptedBookmarker()
        second.resolutions = [
            Data("A2".utf8): ResolvedBookmark(url: URL(fileURLWithPath: "/Volumes/Work/moved/a.txt"), refreshed: nil),
            Data("B".utf8): ResolvedBookmark(url: URL(fileURLWithPath: "/Volumes/Backup/moved/b.txt"), refreshed: nil),
        ]
        let reopened = try SQLiteKeptRepository(directory: root, key: key, bookmarker: second)
        let urls = try #require(try await reopened.loadAll().records.first?.clip.fileURLs)

        #expect(urls.map(\.path) == ["/Volumes/Work/moved/a.txt", "/Volumes/Backup/moved/b.txt"])
    }

    func fileRecord(_ urls: [URL]) throws -> KeptRecord {
        let snapshot = PasteboardSnapshot(changeCount: 1, items: urls.map {
            PasteboardItemSnapshot([PasteboardType.fileURL: Data($0.absoluteString.utf8)])
        })
        let clip = try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy(captureFiles: true)).capturedClip)
        let item = ClipItem(
            kind: .fileReference,
            contentHash: clip.contentHash,
            capturedAt: Date(timeIntervalSince1970: 1_800_000_000),
            retention: .kept(AccessionNumber(1))
        )
        return KeptRecord(item: item, clip: clip, keptAt: Date(timeIntervalSince1970: 1_800_000_001))
    }
}
