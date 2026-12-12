public import SwiftUI

/// Spacing, radius, size and motion tokens (design proposal §3 and §10).
public enum Space {
    public static let xxs: CGFloat = 2
    public static let xs: CGFloat = 4
    public static let sm: CGFloat = 6
    public static let md: CGFloat = 8
    public static let lg: CGFloat = 12
    public static let xl: CGFloat = 16
    public static let xxl: CGFloat = 20
    public static let xxxl: CGFloat = 24
}

public enum Radius {
    public static let label: CGFloat = 6
    public static let control: CGFloat = 5
}

public enum Metrics {
    public static let popoverWidth: CGFloat = 340
    public static let previewWidth: CGFloat = 300
    public static let visibleRows = 6
}

public enum Motion {
    public static let keep = Animation.easeOut(duration: 0.24)
    public static let release = Animation.easeOut(duration: 0.16)
    public static let delete = Animation.easeOut(duration: 0.18)
    public static let deleteReduced = Animation.easeOut(duration: 0.12)
    public static let arrival = Animation.spring(duration: 0.2, bounce: 0)
    public static let preview = Animation.easeOut(duration: 0.12)
    public static let previewDelay: Duration = .milliseconds(400)

    /// Reduce Motion makes every authored moment instant.
    public static func gated(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}

/// Type roles (design proposal §4). One list size; hierarchy by weight and color.
public enum Typography {
    public static let preview = Font.system(size: 13)
    public static let metadata = Font.system(size: 11).monospacedDigit()
    public static let section = Font.system(size: 10, weight: .semibold)
    public static let accession = Font.system(size: 11, weight: .semibold, design: .monospaced)
    public static let emptyHeadline = Font.system(size: 15, weight: .semibold)
}
