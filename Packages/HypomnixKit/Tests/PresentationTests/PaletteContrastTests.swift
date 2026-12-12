import AppKit
import Testing
@testable import Presentation

private func luminance(_ hex: Int) -> Double {
    func channel(_ value: Int) -> Double {
        let scaled = Double(value) / 255
        return scaled <= 0.040_45 ? scaled / 12.92 : pow((scaled + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * channel((hex >> 16) & 0xFF) + 0.7152 * channel((hex >> 8) & 0xFF) + 0.0722 * channel(hex & 0xFF)
}

private func contrast(_ first: Int, _ second: Int) -> Double {
    let (x, y) = (luminance(first), luminance(second))
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}

/// Text pairs from design proposal §3, measured with the WCAG 2.x formula.
@Suite("Palette contrast (§3)")
struct PaletteContrastTests {
    @Test("Every text pair reaches 4.5:1", arguments: [
        ("primary on label, light", Stone.s1, Stone.s10),
        ("primary on label, dark", Stone.s9, Stone.s2),
        ("primary on wall, light", Stone.s1, Stone.s9),
        ("primary on wall, dark", Stone.s9, Stone.s1),
        ("secondary on label, light", Stone.s5, Stone.s10),
        ("secondary on label, dark", Stone.s6, Stone.s2),
        ("secondary on wall, light", Stone.s5, Stone.s9),
        ("secondary on wall, dark", Stone.s6, Stone.s1),
        ("bronze on label, light", 0x8A6630, Stone.s10),
        ("bronze on label, dark", 0xC49A5C, Stone.s2),
        ("bronze on wall, dark", 0xC49A5C, Stone.s1),
        ("destructive on label, light", 0xA8452C, Stone.s10),
        ("destructive on label, dark", 0xE07A5F, Stone.s2),
    ])
    func textPairs(name: String, foreground: Int, background: Int) {
        #expect(contrast(foreground, background) >= 4.5, "\(name): \(contrast(foreground, background))")
    }

    @Test("Bronze on the light wall stays below 4.5:1, so it must never be used there")
    func bronzeOnLightWall() {
        #expect(contrast(0x8A6630, Stone.s9) < 4.5)
    }
}
