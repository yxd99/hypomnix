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

/// Semantic colors resolved for one appearance (design proposal §3).
/// Bronze (`kept`) has one meaning only: an item is kept. It never sits on the light wall.
public struct Theme: Sendable, Equatable {
    public let wall: Color
    public let label: Color
    public let labelHover: Color
    public let textPrimary: Color
    public let textSecondary: Color
    public let hairline: Color
    public let strong: Color
    public let kept: Color
    public let destructive: Color
    public let focus = Color(nsColor: .keyboardFocusIndicatorColor)

    public static func resolve(_ scheme: ColorScheme, increasedContrast: Bool = false) -> Theme {
        let dark = scheme == .dark
        return Theme(
            wall: rgb(dark ? Stone.s1 : Stone.s9),
            label: rgb(dark ? Stone.s2 : Stone.s10),
            labelHover: rgb(dark ? Stone.s3 : 0xFBF9F4),
            textPrimary: rgb(dark ? Stone.s9 : Stone.s1),
            textSecondary: rgb(dark ? Stone.s6 : Stone.s5),
            // Increase Contrast moves hairlines one ramp step stronger.
            hairline: rgb(dark ? (increasedContrast ? Stone.s4 : Stone.s3) : (increasedContrast ? Stone.s7 : Stone.s8)),
            strong: rgb(dark ? (increasedContrast ? Stone.s5 : Stone.s4) : (increasedContrast ? Stone.s6 : Stone.s7)),
            kept: rgb(dark ? 0xC49A5C : 0x8A6630),
            destructive: rgb(dark ? 0xE07A5F : 0xA8452C)
        )
    }

    static func rgb(_ hex: Int) -> Color {
        Color(nsColor: NSColor(hex: hex))
    }

    private init(
        wall: Color,
        label: Color,
        labelHover: Color,
        textPrimary: Color,
        textSecondary: Color,
        hairline: Color,
        strong: Color,
        kept: Color,
        destructive: Color
    ) {
        self.wall = wall
        self.label = label
        self.labelHover = labelHover
        self.textPrimary = textPrimary
        self.textSecondary = textSecondary
        self.hairline = hairline
        self.strong = strong
        self.kept = kept
        self.destructive = destructive
    }
}

public extension EnvironmentValues {
    @Entry var theme: Theme = .resolve(.light)
}

/// Resolves the theme from the current appearance and contrast setting for everything inside.
struct ThemeRoot<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    let content: Content

    var body: some View {
        content.environment(\.theme, Theme.resolve(scheme, increasedContrast: contrast == .increased))
    }
}

public extension View {
    func themed() -> some View {
        ThemeRoot(content: self)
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
