internal import AppKit
internal import Application
internal import Foundation

/// Small image thumbnails for list rows, decoded once per item and kept only in memory.
final class RowThumbnailCache {
    /// Twice the 28 pt row thumbnail, for Retina.
    static let maxPixelSize = 64

    private let cache = NSCache<NSUUID, NSImage>()

    func thumbnail(for id: UUID, clip: CapturedClip) -> NSImage? {
        guard clip.kind == .image else { return nil }
        if let cached = cache.object(forKey: id as NSUUID) { return cached }
        guard let image = PreviewPane.thumbnail(clip, maxPixelSize: Self.maxPixelSize) else { return nil }
        cache.setObject(image, forKey: id as NSUUID)
        return image
    }
}
