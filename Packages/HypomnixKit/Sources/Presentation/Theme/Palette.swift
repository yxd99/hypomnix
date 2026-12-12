internal import AppKit
public import SwiftUI

/// The "Stone" ramp: every neutral in both appearances (design proposal §3).
enum Stone {
    static let s0 = 0x0C1220
    static let s1 = 0x141C2E
    static let s2 = 0x1E2840
    static let s3 = 0x2A3552
    static let s4 = 0x3E4862
    static let s5 = 0x555D73
    static let s6 = 0x8E95A6
    static let s7 = 0xB8B6AE
    static let s8 = 0xD3CCBC
    static let s9 = 0xE6E1D5
    static let s10 = 0xF7F4EC
}

/// Semantic colors. Bronze (`kept`) has one meaning only: an item is kept.
public enum Palette {
    public static let wall = dynamic(light: Stone.s9, dark: Stone.s1)
    public static let label = dynamic(light: Stone.s10, dark: Stone.s2)
    public static let labelHover = dynamic(light: 0xFBF9F4, dark: Stone.s3)
    public static let textPrimary = dynamic(light: Stone.s1, dark: Stone.s9)
    public static let textSecondary = dynamic(light: Stone.s5, dark: Stone.s6)
    /// Increase Contrast moves hairlines one ramp step stronger.
    public static let hairline = dynamic(light: Stone.s8, dark: Stone.s3, lightHigh: Stone.s7, darkHigh: Stone.s4)
    public static let strong = dynamic(light: Stone.s7, dark: Stone.s4, lightHigh: Stone.s6, darkHigh: Stone.s5)
    /// Bronze. Only on a label card, never on the light wall (4.00:1 there).
    public static let kept = dynamic(light: 0x8A6630, dark: 0xC49A5C)
    public static let destructive = dynamic(light: 0xA8452C, dark: 0xE07A5F)
    public static let focus = Color(nsColor: .keyboardFocusIndicatorColor)

    static func dynamic(light: Int, dark: Int, lightHigh: Int? = nil, darkHigh: Int? = nil) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [
                .aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
            ])
            let hex = switch match {
            case .darkAqua: dark
            case .accessibilityHighContrastAqua: lightHigh ?? light
            case .accessibilityHighContrastDarkAqua: darkHigh ?? dark
            default: light
            }
            return NSColor(hex: hex)
        })
    }
}

extension NSColor {
    convenience init(hex: Int) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
