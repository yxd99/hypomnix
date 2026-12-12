public import AppKit

/// Menu bar icon: the label card with the H, as a monochrome template image so macOS tints it.
public enum MenuBarGlyph {
    public static func image() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 14), flipped: false) { _ in
            NSColor.black.set()
            let card = NSBezierPath(roundedRect: NSRect(x: 1, y: 1.5, width: 16, height: 11), xRadius: 2, yRadius: 2)
            card.lineWidth = 1.3
            card.stroke()
            let letter = NSBezierPath()
            letter.lineWidth = 1.6
            letter.move(to: NSPoint(x: 6.5, y: 4)); letter.line(to: NSPoint(x: 6.5, y: 10))
            letter.move(to: NSPoint(x: 11.5, y: 4)); letter.line(to: NSPoint(x: 11.5, y: 10))
            letter.move(to: NSPoint(x: 6.5, y: 7)); letter.line(to: NSPoint(x: 11.5, y: 7))
            letter.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Hypomnix"
        return image
    }
}
