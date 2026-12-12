public import SwiftUI

/// The drawn HYPOMNIX wordmark: monoline capitals, a perfect circle for the O,
/// and the H crossbar in bronze, the one accessioned stroke (design proposal §2).
public struct Wordmark: View {
    @Environment(\.theme) private var theme
    let height: CGFloat

    public init(height: CGFloat = 11) {
        self.height = height
    }

    public var body: some View {
        let scale = height / 54
        ZStack {
            WordmarkLetters().stroke(theme.textPrimary, style: Self.stroke(scale))
            WordmarkCrossbar().stroke(theme.kept, style: Self.stroke(scale))
        }
        .frame(width: 350 * scale, height: height)
        .accessibilityElement()
        .accessibilityLabel("Hypomnix")
        .accessibilityAddTraits(.isHeader)
    }

    static func stroke(_ scale: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: max(5 * scale, 1), lineCap: .square, lineJoin: .miter)
    }
}

/// Wordmark geometry in its own 350 × 54 box (SVG viewBox -3 -3 350 54).
private struct WordmarkLetters: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        // H uprights
        path.move(to: p(0, 0)); path.addLine(to: p(0, 48))
        path.move(to: p(32, 0)); path.addLine(to: p(32, 48))
        // Y
        path.move(to: p(46, 0)); path.addLine(to: p(62, 24)); path.addLine(to: p(78, 0))
        path.move(to: p(62, 24)); path.addLine(to: p(62, 48))
        // P
        path.move(to: p(92, 48)); path.addLine(to: p(92, 0)); path.addLine(to: p(110, 0))
        path.addArc(center: p(110, 12), radius: 12, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: p(92, 24))
        // O
        path.addEllipse(in: CGRect(x: 136 + 3, y: 3, width: 48, height: 48))
        // M
        path.move(to: p(198, 48)); path.addLine(to: p(198, 0)); path.addLine(to: p(218, 36))
        path.addLine(to: p(238, 0)); path.addLine(to: p(238, 48))
        // N
        path.move(to: p(252, 48)); path.addLine(to: p(252, 0)); path.addLine(to: p(284, 48)); path.addLine(to: p(
            284,
            0
        ))
        // I
        path.move(to: p(298, 0)); path.addLine(to: p(298, 48))
        // X
        path.move(to: p(312, 0)); path.addLine(to: p(344, 48))
        path.move(to: p(344, 0)); path.addLine(to: p(312, 48))
        return path.applying(Self.fit(rect))
    }

    static func fit(_ rect: CGRect) -> CGAffineTransform {
        let scale = rect.height / 54
        return CGAffineTransform(scaleX: scale, y: scale).translatedBy(x: rect.minX / scale, y: rect.minY / scale)
    }
}

private struct WordmarkCrossbar: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: p(0, 24)); path.addLine(to: p(32, 24))
        return path.applying(WordmarkLetters.fit(rect))
    }
}

/// Converts a point from the SVG coordinate space (origin at -3, -3).
private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: x + 3, y: y + 3)
}
