public import Application
public import CryptoKit
internal import Domain
public import Foundation
internal import SQLite3

enum SQLiteError: Error, Equatable {
    case open(Int32)
    case statement(Int32)
}

/// Stores kept items in SQLite. Only the id, accession number, kind and dates are in clear;
/// they are authenticated together with the sealed blob, which holds everything else.
public actor SQLiteKeptRepository: KeptRepository {
    private let database: OpaquePointer
    private let sealer: PayloadSealer
    private let bookmarker: any FileBookmarking

    /// Opens (or creates) the default store in Application Support, keyed from the Keychain.
    public static func makeDefault() throws -> (SQLiteKeptRepository, KeychainBackend) {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        let (key, backend) = try KeychainKeyStore().keyAndBackend()
        let repository = try SQLiteKeptRepository(
            directory: support.appendingPathComponent("Hypomnix", isDirectory: true),
            key: key,
            bookmarker: SystemFileBookmarker()
        )
        return (repository, backend)
    }

    init(directory: URL, key: SymmetricKey, bookmarker: any FileBookmarking) throws {
        let manager = FileManager.default
        try manager.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        let path = directory.appendingPathComponent("kept.sqlite").path

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOMUTEX
        let status = sqlite3_open_v2(path, &handle, flags, nil)
        guard status == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw SQLiteError.open(status)
        }
        database = handle
        sealer = PayloadSealer(key: key)
        self.bookmarker = bookmarker
        try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)
        try Self.execute(handle, """
        PRAGMA secure_delete = ON;
        CREATE TABLE IF NOT EXISTS kept_items (
            id TEXT PRIMARY KEY,
            accession INTEGER NOT NULL UNIQUE,
            kind TEXT NOT NULL,
            captured_at REAL NOT NULL,
            kept_at REAL NOT NULL,
            sealed BLOB NOT NULL
        );
        CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value INTEGER NOT NULL);
        PRAGMA user_version = 1;
        """)
    }

    isolated deinit {
        sqlite3_close(database)
    }

    public func save(_ record: KeptRecord) throws {
        guard case let .kept(number) = record.item.retention else { return }
        let row = Row(
            id: record.item.id,
            accession: number.value,
            kind: record.item.kind.rawValue,
            capturedAt: record.item.capturedAt.timeIntervalSince1970,
            keptAt: record.keptAt.timeIntervalSince1970
        )
        let payload = SealedPayload(
            kind: record.clip.kind.rawValue,
            contentHash: record.clip.contentHash.value,
            representations: record.clip.representations,
            previewText: record.clip.previewText,
            fileURLs: record.clip.fileURLs.map(\.absoluteString),
            bookmarks: record.clip.fileURLs.map { bookmarker.bookmark(for: $0) ?? Data() }
        )
        try write(row, sealed: sealer.seal(payload, context: row.context))
    }

    public func delete(_ id: UUID) throws {
        let statement = try prepare("DELETE FROM kept_items WHERE id = ?")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id.uuidString)
        try step(statement)
    }

    public func loadAll() throws -> KeptSnapshot {
        let statement = try prepare("SELECT id, accession, kind, captured_at, kept_at, sealed FROM kept_items")
        defer { sqlite3_finalize(statement) }
        var records: [KeptRecord] = []
        var stale: [KeptRecord] = []
        var unreadable = 0
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let (record, isStale) = decode(statement) else {
                unreadable += 1
                continue
            }
            records.append(record)
            if isStale { stale.append(record) }
        }
        sqlite3_reset(statement)
        // Re-seal rows whose bookmarks macOS reported as stale, so they keep resolving.
        for record in stale {
            try? save(record)
        }
        return try KeptSnapshot(records: records, highestAccession: highestAccession(), unreadableCount: unreadable)
    }

    // MARK: Rows

    private struct Row {
        let id: UUID
        let accession: Int
        let kind: String
        let capturedAt: Double
        let keptAt: Double

        /// Authenticated data: any edit to a clear column breaks decryption.
        var context: Data {
            Data("v1|\(id.uuidString)|\(accession)|\(kind)|\(capturedAt.bitPattern)|\(keptAt.bitPattern)".utf8)
        }
    }

    private func write(_ row: Row, sealed: Data) throws {
        try Self.execute(database, "BEGIN IMMEDIATE")
        do {
            let insert = try prepare("""
            INSERT OR REPLACE INTO kept_items (id, accession, kind, captured_at, kept_at, sealed)
            VALUES (?, ?, ?, ?, ?, ?)
            """)
            defer { sqlite3_finalize(insert) }
            bind(insert, 1, row.id.uuidString)
            sqlite3_bind_int64(insert, 2, Int64(row.accession))
            bind(insert, 3, row.kind)
            sqlite3_bind_double(insert, 4, row.capturedAt)
            sqlite3_bind_double(insert, 5, row.keptAt)
            _ = sealed.withUnsafeBytes { bytes in
                sqlite3_bind_blob(insert, 6, bytes.baseAddress, Int32(bytes.count), Self.transient)
            }
            try step(insert)

            let mark = try prepare("""
            INSERT INTO meta (key, value) VALUES ('highest_accession', ?)
            ON CONFLICT(key) DO UPDATE SET value = max(value, excluded.value)
            """)
            defer { sqlite3_finalize(mark) }
            sqlite3_bind_int64(mark, 1, Int64(row.accession))
            try step(mark)
            try Self.execute(database, "COMMIT")
        } catch {
            try? Self.execute(database, "ROLLBACK")
            throw error
        }
    }

    private func decode(_ statement: OpaquePointer) -> (KeptRecord, stale: Bool)? {
        guard let idText = sqlite3_column_text(statement, 0), let id = UUID(uuidString: String(cString: idText)),
              let kindText = sqlite3_column_text(statement, 2),
              let blob = sqlite3_column_blob(statement, 5) else { return nil }
        let row = Row(
            id: id,
            accession: Int(sqlite3_column_int64(statement, 1)),
            kind: String(cString: kindText),
            capturedAt: sqlite3_column_double(statement, 3),
            keptAt: sqlite3_column_double(statement, 4)
        )
        let sealed = Data(bytes: blob, count: Int(sqlite3_column_bytes(statement, 5)))
        guard let payload = try? sealer.open(sealed, context: row.context),
              let kind = ClipKind(rawValue: payload.kind), kind.rawValue == row.kind else { return nil }

        var representations = payload.representations
        let (urls, stale) = resolveFiles(payload)
        if let first = urls.first {
            representations[PasteboardType.fileURL] = Data(first.absoluteString.utf8)
        }
        let clip = CapturedClip(
            kind: kind,
            contentHash: ContentHash(payload.contentHash),
            representations: representations,
            previewText: payload.previewText,
            fileURLs: urls
        )
        let item = ClipItem(
            id: id,
            kind: kind,
            contentHash: clip.contentHash,
            capturedAt: Date(timeIntervalSince1970: row.capturedAt),
            retention: .kept(AccessionNumber(row.accession))
        )
        return (KeptRecord(item: item, clip: clip, keptAt: Date(timeIntervalSince1970: row.keptAt)), stale)
    }

    /// Current location of each kept file; the last known URL when a bookmark cannot be resolved.
    private func resolveFiles(_ payload: SealedPayload) -> ([URL], stale: Bool) {
        var stale = false
        let urls = payload.fileURLs.enumerated().compactMap { index, stored -> URL? in
            let bookmark = index < payload.bookmarks.count ? payload.bookmarks[index] : Data()
            if !bookmark.isEmpty, let resolved = bookmarker.resolve(bookmark) {
                if resolved.refreshed != nil || resolved.url.absoluteString != stored { stale = true }
                return resolved.url
            }
            return URL(string: stored)
        }
        return (urls, stale)
    }

    private func highestAccession() throws -> Int {
        let statement = try prepare("SELECT value FROM meta WHERE key = 'highest_accession'")
        defer { sqlite3_finalize(statement) }
        return sqlite3_step(statement) == SQLITE_ROW ? Int(sqlite3_column_int64(statement, 0)) : 0
    }

    // MARK: SQLite helpers

    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private static func execute(_ database: OpaquePointer, _ sql: String) throws {
        let status = sqlite3_exec(database, sql, nil, nil, nil)
        guard status == SQLITE_OK else { throw SQLiteError.statement(status) }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        var statement: OpaquePointer?
        let status = sqlite3_prepare_v2(database, sql, -1, &statement, nil)
        guard status == SQLITE_OK, let statement else { throw SQLiteError.statement(status) }
        return statement
    }

    private func bind(_ statement: OpaquePointer, _ index: Int32, _ text: String) {
        sqlite3_bind_text(statement, index, text, -1, Self.transient)
    }

    private func step(_ statement: OpaquePointer) throws {
        let status = sqlite3_step(statement)
        guard status == SQLITE_DONE else { throw SQLiteError.statement(status) }
    }
}

/// Plain (non security-scoped) bookmarks: Hypomnix is not sandboxed.
struct SystemFileBookmarker: FileBookmarking {
    func bookmark(for url: URL) -> Data? {
        try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    func resolve(_ data: Data) -> ResolvedBookmark? {
        var stale = false
        guard let url = try? URL(
            resolvingBookmarkData: data,
            options: [.withoutUI, .withoutMounting],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        ) else { return nil }
        return ResolvedBookmark(url: url, refreshed: stale ? bookmark(for: url) : nil)
    }
}
