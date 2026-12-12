internal import Foundation

struct ResolvedBookmark: Equatable {
    let url: URL
    /// New bookmark data when macOS reports the stored one as stale.
    let refreshed: Data?
}

/// Creates and resolves macOS bookmarks, so a kept file reference survives rename or move.
protocol FileBookmarking: Sendable {
    func bookmark(for url: URL) -> Data?
    func resolve(_ data: Data) -> ResolvedBookmark?
}
