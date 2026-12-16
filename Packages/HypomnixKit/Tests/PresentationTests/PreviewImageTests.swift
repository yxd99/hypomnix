import Application
import CoreGraphics
import Domain
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Presentation

/// A grayscale PNG of the given size. Flat content compresses to a few kilobytes.
private func png(width: Int, height: Int) throws -> Data {
    let context = try #require(CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
    ))
    let image = try #require(context.makeImage())
    let output = NSMutableData()
    let destination = try #require(CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(destination, image, nil)
    #expect(CGImageDestinationFinalize(destination))
    return output as Data
}

private func imageClip(_ data: Data) -> CapturedClip {
    CapturedClip(
        kind: .image,
        contentHash: ContentHash("test"),
        representations: [PasteboardType.png: data],
        previewText: "",
        fileURLs: []
    )
}

@Suite("Image preview limits")
struct PreviewImageTests {
    @Test("An ordinary image gets a thumbnail of at most 520 px")
    func ordinaryImage() throws {
        let thumbnail = try #require(try PreviewPane.thumbnail(imageClip(png(width: 1200, height: 800))))
        #expect(max(thumbnail.size.width, thumbnail.size.height) <= 520)
    }

    @Test("A row thumbnail is at most 64 px and cached per item")
    func rowThumbnail() throws {
        let clip = try imageClip(png(width: 1200, height: 800))
        let cache = RowThumbnailCache()
        let id = UUID()
        let thumbnail = try #require(cache.thumbnail(for: id, clip: clip))
        #expect(max(thumbnail.size.width, thumbnail.size.height) <= CGFloat(RowThumbnailCache.maxPixelSize))
        #expect(cache.thumbnail(for: id, clip: clip) === thumbnail)
    }

    @Test("A non-image item has no row thumbnail")
    func noThumbnailForText() {
        let clip = CapturedClip(
            kind: .plainText, contentHash: ContentHash("text"), representations: [:], previewText: "hi", fileURLs: []
        )
        #expect(RowThumbnailCache().thumbnail(for: UUID(), clip: clip) == nil)
    }

    @Test("An image over the pixel limit is not decoded")
    func oversizedImageSkipped() throws {
        let data = try png(width: 8000, height: 7000)
        #expect(8000 * 7000 > PreviewPane.maxPreviewPixels)
        #expect(PreviewPane.thumbnail(imageClip(data)) == nil)
        #expect(PreviewPane.imageInfo(imageClip(data))?.width == 8000)
    }
}
