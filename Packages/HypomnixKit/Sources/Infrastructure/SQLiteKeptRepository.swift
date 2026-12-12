public import Application
public import CryptoKit
internal import Domain
public import Foundation
internal import SQLite3

enum SQLiteError: Error, Equatable {
    case open(Int32)
    case statement(Int32)
    /// The store was written by a newer Hypomnix; it is left untouched.
    case unsupportedSchema(Int32)
}

/// Stores kept items in SQLite. Only the id, accession number, kind and dates are in clear;
/// they are authenticated together with the sealed blob, which holds everything else.
public actor SQLiteKeptRepository: KeptRepository {
    private let database: OpaquePointer
    private let sealer: PayloadSealer
    /// Authenticates the highest-number counter, which is not part of any sealed row.
    private let counterKey: SymmetricKey
    private let bookmarker: any FileBookmarking

    /// `~/Library/Application Support/Hypomnix`, where the default store lives.
    public static func defaultDirectory() throws -> URL {
        try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("Hypomnix", isDirectory: true)
    }

    public static let fileName = "kept.sqlite"
    /// Schema this build reads and writes (`PRAGMA user_version`).
    static let schemaVersion: Int32 = 1
    /// How long a write waits for another connection to release the database, in milliseconds.
    static let busyTimeout: Int32 = 2000

    /// Opens (or creates) the default store in Application Support, keyed from the Keychain.
    public static func makeDefault() throws -> (SQLiteKeptRepository, KeychainBackend) {
        let (key, backend) = try KeychainKeyStore().keyAndBackend()
        let repository = try SQLiteKeptRepository(
            directory: defaultDirectory(),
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
        let path = directory.appendingPathComponent(Self.fileName).path

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOMUTEX
        let status = sqlite3_open_v2(path, &handle, flags, nil)
        guard status == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw SQLiteError.open(status)
        }
        sqlite3_busy_timeout(handle, Self.busyTimeout)
        let version = Self.userVersion(handle)
        guard version <= Self.schemaVersion else {
            sqlite3_close(handle)
            throw SQLiteError.unsupportedSchema(version)
        }
        database = handle
        sealer = PayloadSealer(key: key)
        counterKey = HKDF<SHA256>.deriveKey(
            inputKeyMaterial: key, info: Data("hypomnix.meta.v1".utf8), outputByteCount: 32
        )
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
        CREATE TABLE IF NOT EXISTS meta_tags (key TEXT PRIMARY KEY, tag BLOB NOT NULL);
        PRAGMA user_version = 1;
        """)
    }

    isolated deinit {
        sqlite3_close(database)
    }

    public func save(_ record: KeptRecord) throws {
        try save(record, bookmarks: record.clip.fileURLs.map { bookmarker.bookmark(for: $0) ?? Data() })
    }

    /// Saves with explicit bookmark bytes, one per file URL (used when refreshing stale bookmarks).
    func save(_ record: KeptRecord, bookmarks: [Data]) throws {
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
            bookmarks: bookmarks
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
        var refreshes: [(KeptRecord, [Data])] = []
        var unreadable = 0
        var status = sqlite3_step(statement)
        while status == SQLITE_ROW {
            if let decoded = decode(statement) {
                records.append(decoded.record)
                if let bookmarks = decoded.refreshedBookmarks { refreshes.append((decoded.record, bookmarks)) }
            } else {
                unreadable += 1
            }
            status = sqlite3_step(statement)
        }
        // A scan that stops early must not look like a complete restore.
        guard status == SQLITE_DONE else { throw SQLiteError.statement(status) }
        sqlite3_reset(statement)
        // Re-seal rows whose bookmarks changed, keeping every bookmark that did not resolve.
        for (record, bookmarks) in refreshes {
            try? save(record, bookmarks: bookmarks)
        }
        let highestRow = records.compactMap { record -> Int? in
            if case let .kept(number) = record.item.retention { return number.value }
            return nil
        }.max() ?? 0
        return try KeptSnapshot(
            records: records,
            highestAccession: max(highestAccession(), highestRow),
            unreadableCount: unreadable
        )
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
            INSERT INTO kept_items (id, accession, kind, captured_at, kept_at, sealed)
            VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET accession = excluded.accession, kind = excluded.kind,
                captured_at = excluded.captured_at, kept_at = excluded.kept_at, sealed = excluded.sealed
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
            try writeHighestAccession(max(highestAccession(), row.accession))
            try Self.execute(database, "COMMIT")
        } catch {
            try? Self.execute(database, "ROLLBACK")
            throw error
        }
    }

    private func decode(_ statement: OpaquePointer) -> (record: KeptRecord, refreshedBookmarks: [Data]?)? {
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
        let files = resolveFiles(payload)
        let urls = files.urls
        if let first = urls.first {
            representations[PasteboardType.fileURL] = Data(first.absoluteString.utf8)
        }
        let clip = CapturedClip(
            kind: kind,
            contentHash: ContentHash(payload.contentHash),
            representations: representations,
            // File names follow renames; other kinds keep the text stored when they were kept.
            previewText: kind == .fileReference && !urls.isEmpty
                ? urls.map(\.lastPathComponent).joined(separator: ", ")
                : payload.previewText,
            fileURLs: urls
        )
        let item = ClipItem(
            id: id,
            kind: kind,
            contentHash: clip.contentHash,
            capturedAt: Date(timeIntervalSince1970: row.capturedAt),
            retention: .kept(AccessionNumber(row.accession))
        )
        let record = KeptRecord(
            item: item,
            clip: clip,
            keptAt: Date(timeIntervalSince1970: row.keptAt),
            missingFileURLs: files.missing
        )
        return (record, files.bookmarks == payload.bookmarks ? nil : files.bookmarks)
    }

    private struct ResolvedFiles {
        var urls: [URL] = []
        var bookmarks: [Data] = []
        var missing: [URL] = []
    }

    /// Current location of each kept file, the bookmarks to store from now on, and the files not found.
    /// A bookmark that does not resolve (missing file, unmounted volume) is kept untouched.
    private func resolveFiles(_ payload: SealedPayload) -> ResolvedFiles {
        var files = ResolvedFiles()
        for (index, stored) in payload.fileURLs.enumerated() {
            guard let storedURL = URL(string: stored) else { continue }
            let original = index < payload.bookmarks.count ? payload.bookmarks[index] : Data()
            var url = storedURL
            var bookmark = original
            if !original.isEmpty, let resolved = bookmarker.resolve(original) {
                url = resolved.url
                let moved = storedURL.resolvingSymlinksInPath().path != url.resolvingSymlinksInPath().path
                if let refreshed = resolved.refreshed {
                    bookmark = refreshed
                } else if moved, let fresh = bookmarker.bookmark(for: url) {
                    bookmark = fresh
                }
            }
            if !FileManager.default.fileExists(atPath: url.path) {
                files.missing.append(url)
            }
            files.urls.append(url)
            files.bookmarks.append(bookmark)
        }
        return files
    }
}

// MARK: Highest-number counter

extension SQLiteKeptRepository {
    /// The highest accession ever stored, or 0 when the counter is missing or does not verify.
    /// Restore also takes the highest number of the (authenticated) rows, so an edited or deleted
    /// counter can never lower the next number below a kept item's.
    private func highestAccession() throws -> Int {
        let statement = try prepare("""
        SELECT meta.value, meta_tags.tag FROM meta JOIN meta_tags ON meta.key = meta_tags.key
        WHERE meta.key = 'highest_accession'
        """)
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW, let bytes = sqlite3_column_blob(statement, 1) else { return 0 }
        let value = Int(sqlite3_column_int64(statement, 0))
        let tag = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 1)))
        return HMAC<SHA256>.isValidAuthenticationCode(tag, authenticating: counterMessage(value), using: counterKey)
            ? value : 0
    }

    private func writeHighestAccession(_ value: Int) throws {
        let mark = try prepare("""
        INSERT INTO meta (key, value) VALUES ('highest_accession', ?)
        ON CONFLICT(key) DO UPDATE SET value = excluded.value
        """)
        defer { sqlite3_finalize(mark) }
        sqlite3_bind_int64(mark, 1, Int64(value))
        try step(mark)

        let tag = Data(HMAC<SHA256>.authenticationCode(for: counterMessage(value), using: counterKey))
        let sign = try prepare("""
        INSERT INTO meta_tags (key, tag) VALUES ('highest_accession', ?)
        ON CONFLICT(key) DO UPDATE SET tag = excluded.tag
        """)
        defer { sqlite3_finalize(sign) }
        _ = tag.withUnsafeBytes { bytes in
            sqlite3_bind_blob(sign, 1, bytes.baseAddress, Int32(bytes.count), Self.transient)
        }
        try step(sign)
    }

    private func counterMessage(_ value: Int) -> Data {
        Data("v1|highest_accession|\(value)".utf8)
    }
}

// MARK: SQLite helpers

extension SQLiteKeptRepository {
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private static func userVersion(_ database: OpaquePointer) -> Int32 {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, "PRAGMA user_version", -1, &statement, nil) == SQLITE_OK else { return 0 }
        defer { sqlite3_finalize(statement) }
        return sqlite3_step(statement) == SQLITE_ROW ? sqlite3_column_int(statement, 0) : 0
    }

    /// Test support: the busy timeout of this connection.
    func busyTimeoutMilliseconds() throws -> Int32 {
        let statement = try prepare("PRAGMA busy_timeout")
        defer { sqlite3_finalize(statement) }
        return sqlite3_step(statement) == SQLITE_ROW ? sqlite3_column_int(statement, 0) : 0
    }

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
