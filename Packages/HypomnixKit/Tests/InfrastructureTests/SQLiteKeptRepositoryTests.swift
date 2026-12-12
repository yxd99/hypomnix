import Application
import CryptoKit
import Domain
import Foundation
import SQLite3
import Testing
@testable import Infrastructure

private struct NoBookmarks: FileBookmarking {
    func bookmark(for _: URL) -> Data? { nil }
    func resolve(_: Data) -> ResolvedBookmark? { nil }
}

private func textRecord(_ text: String, number: Int, at seconds: Double) throws -> KeptRecord {
    let snapshot = PasteboardSnapshot(
        changeCount: 1,
        items: [PasteboardItemSnapshot([PasteboardType.plainText: Data(text.utf8)])]
    )
    let clip = try #require(ClipExtractor.extract(snapshot, policy: CapturePolicy()).capturedClip)
    let item = ClipItem(
        kind: clip.kind,
        contentHash: clip.contentHash,
        capturedAt: Date(timeIntervalSince1970: seconds),
        retention: .kept(AccessionNumber(number))
    )
    return KeptRecord(item: item, clip: clip, keptAt: Date(timeIntervalSince1970: seconds + 5))
}

@Suite("SQLite kept repository")
struct SQLiteKeptRepositoryTests {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("hypomnix-tests-\(UUID().uuidString)")
    let key = SymmetricKey(size: .bits256)

    func open(key: SymmetricKey? = nil) throws -> SQLiteKeptRepository {
        try SQLiteKeptRepository(directory: directory, key: key ?? self.key, bookmarker: NoBookmarks())
    }

    func cleanup() {
        try? FileManager.default.removeItem(at: directory)
    }

    @Test("Saved items come back after reopening, with numbers, dates and content")
    func roundTrip() async throws {
        defer { cleanup() }
        let record = try textRecord("Meeting moved to 4:30", number: 3, at: 1_800_000_000.25)
        try await open().save(record)

        let snapshot = try await open().loadAll()

        #expect(snapshot.records == [record])
        #expect(snapshot.highestAccession == 3)
        #expect(snapshot.unreadableCount == 0)
    }

    @Test("The database file contains neither the content nor its hash")
    func encryptedAtRest() async throws {
        defer { cleanup() }
        let record = try textRecord("my bank pin is 4921", number: 1, at: 1_800_000_000)
        try await open().save(record)

        let bytes = try Data(contentsOf: directory.appendingPathComponent("kept.sqlite"))
        #expect(bytes.range(of: Data("4921".utf8)) == nil)
        #expect(bytes.range(of: Data(record.item.contentHash.value.utf8)) == nil)
    }

    @Test("Delete removes the row; the highest number is remembered")
    func deleteKeepsHighWaterMark() async throws {
        defer { cleanup() }
        let repository = try open()
        let record = try textRecord("a", number: 9, at: 1_800_000_000)
        try await repository.save(record)
        try await repository.delete(record.item.id)

        let snapshot = try await open().loadAll()
        #expect(snapshot.records.isEmpty)
        #expect(snapshot.highestAccession == 9)
    }

    @Test("Rows sealed with another key are counted as unreadable and left on disk")
    func unreadableRows() async throws {
        defer { cleanup() }
        try await open().save(textRecord("a", number: 1, at: 1_800_000_000))

        let wrongKey = try await open(key: SymmetricKey(size: .bits256)).loadAll()
        #expect(wrongKey.records.isEmpty)
        #expect(wrongKey.unreadableCount == 1)
        #expect(try await open().loadAll().records.count == 1)
    }

    @Test("Editing a clear column on disk makes the row unreadable")
    func clearColumnsAuthenticated() async throws {
        defer { cleanup() }
        try await open().save(textRecord("a", number: 1, at: 1_800_000_000))

        var database: OpaquePointer?
        let path = directory.appendingPathComponent("kept.sqlite").path
        #expect(sqlite3_open(path, &database) == SQLITE_OK)
        #expect(sqlite3_exec(database, "UPDATE kept_items SET accession = 42", nil, nil, nil) == SQLITE_OK)
        sqlite3_close(database)

        #expect(try await open().loadAll().unreadableCount == 1)
    }

    @Test("Directory is private to the user (0700) and the file is 0600")
    func permissions() async throws {
        defer { cleanup() }
        try await open().save(textRecord("a", number: 1, at: 1_800_000_000))

        let manager = FileManager.default
        let dirMode = try manager.attributesOfItem(atPath: directory.path)[.posixPermissions] as? Int
        let fileMode = try manager
            .attributesOfItem(atPath: directory.appendingPathComponent("kept.sqlite").path)[.posixPermissions] as? Int
        #expect(dirMode == 0o700)
        #expect(fileMode == 0o600)
    }

    @Test("An edited highest-number counter on disk is ignored")
    func editedCounterIgnored() async throws {
        defer { cleanup() }
        try await open().save(textRecord("a", number: 3, at: 1_800_000_000))
        var database: OpaquePointer?
        let path = directory.appendingPathComponent("kept.sqlite").path
        #expect(sqlite3_open(path, &database) == SQLITE_OK)
        #expect(sqlite3_exec(database, "UPDATE meta SET value = 999", nil, nil, nil) == SQLITE_OK)
        sqlite3_close(database)

        #expect(try await open().loadAll().highestAccession == 3)
    }

    @Test("A store written by a newer version is refused and left untouched")
    func newerSchemaRefused() async throws {
        defer { cleanup() }
        try await open().save(textRecord("a", number: 1, at: 1_800_000_000))
        let path = directory.appendingPathComponent("kept.sqlite").path
        var database: OpaquePointer?
        #expect(sqlite3_open(path, &database) == SQLITE_OK)
        #expect(sqlite3_exec(database, "PRAGMA user_version = 2", nil, nil, nil) == SQLITE_OK)
        sqlite3_close(database)

        #expect(throws: SQLiteError.unsupportedSchema(2)) { try open() }

        #expect(sqlite3_open(path, &database) == SQLITE_OK)
        var statement: OpaquePointer?
        sqlite3_prepare_v2(database, "PRAGMA user_version", -1, &statement, nil)
        #expect(sqlite3_step(statement) == SQLITE_ROW)
        #expect(sqlite3_column_int(statement, 0) == 2)
        sqlite3_finalize(statement)
        sqlite3_close(database)
    }

    @Test("The connection waits for a busy database instead of failing at once")
    func busyTimeoutSet() async throws {
        defer { cleanup() }
        #expect(try await open().busyTimeoutMilliseconds() == SQLiteKeptRepository.busyTimeout)
        #expect(SQLiteKeptRepository.busyTimeout > 0)
    }

    @Test("A duplicate accession number fails instead of replacing another kept item")
    func duplicateAccessionRejected() async throws {
        defer { cleanup() }
        let repository = try open()
        let original = try textRecord("original", number: 1, at: 1_800_000_000)
        try await repository.save(original)

        await #expect(throws: (any Error).self) {
            try await repository.save(textRecord("intruder", number: 1, at: 1_800_000_100))
        }
        #expect(try await open().loadAll().records == [original])
    }
}
