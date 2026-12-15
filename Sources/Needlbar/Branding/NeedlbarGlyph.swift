import AppKit
import SwiftUI

/// The Needlbar menu-bar glyph: a gauge arc with a gap, the used segment, and a needle.
///
/// It is drawn in code on purpose. A PDF or SVG resource would depend on the SwiftPM resource
/// bundle resolving at run time, and `Bundle.module` traps when that bundle is missing.
///
/// Geometry is defined in an 18 by 18 pt box with y pointing down. Angles are clockwise from
/// 12 o'clock. The needle pivots at (9, 14) on a hub of radius 2; the arc band runs from radius
/// 8.5 to 11 across -46.7 to +46.7 degrees. A 2 pt parallel-sided slot at +22 degrees separates the
/// remaining and used segments. The hub box and the arc's top and outer corners sit on whole
/// points, so they stay crisp at 1x and 2x.
enum NeedlbarGlyph {
    private static let designSide: CGFloat = 18
    private static let pivot = CGPoint(x: 9, y: 14)

    /// The glyph outline in a `side` by `side` box with y pointing down. Fill it non-zero.
    static func path(side: CGFloat = 18) -> CGPath {
        let path = CGMutablePath()

        // Remaining segment.
        path.move(to: CGPoint(x: 0.994, y: 6.456))
        addArc(to: path, center: pivot, radius: 11, end: CGPoint(x: 12.176, y: 3.469), clockwise: true)
        path.addLine(to: CGPoint(x: 11.235, y: 5.799))
        addArc(to: path, center: pivot, radius: 8.5, end: CGPoint(x: 2.814, y: 8.171), clockwise: false)
        path.closeSubpath()

        // Used segment.
        path.move(to: CGPoint(x: 14.031, y: 4.218))
        addArc(to: path, center: pivot, radius: 11, end: CGPoint(x: 17.006, y: 6.456), clockwise: true)
        path.addLine(to: CGPoint(x: 15.186, y: 8.171))
        addArc(to: path, center: pivot, radius: 8.5, end: CGPoint(x: 13.089, y: 6.548), clockwise: false)
        path.closeSubpath()

        // Needle: a tapered body with a half-circle tip of radius 0.75, then the hub. Both run
        // clockwise on screen, so the non-zero fill leaves no hole where they overlap.
        let tipStart = CGPoint(x: 10.508, y: 8.288)
        let tipEnd = CGPoint(x: 11.883, y: 8.844)
        path.move(to: CGPoint(x: 7.621, y: 13.188))
        path.addLine(to: tipStart)
        addArc(
            to: path,
            center: CGPoint(x: (tipStart.x + tipEnd.x) / 2, y: (tipStart.y + tipEnd.y) / 2),
            radius: 0.75,
            end: tipEnd,
            clockwise: true
        )
        path.addLine(to: CGPoint(x: 10.556, y: 14.373))
        path.closeSubpath()
        path.move(to: CGPoint(x: pivot.x + 2, y: pivot.y))
        path.addArc(center: pivot, radius: 2, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
        path.closeSubpath()

        var scale = CGAffineTransform(scaleX: side / designSide, y: side / designSide)
        return path.copy(using: &scale) ?? path
    }

    /// A template image of the glyph for a status-item button, `side` points square.
    ///
    /// AppKit may run the drawing handler off the main thread. The closure is `@Sendable` so that it
    /// does not inherit this function's main-actor isolation (a Swift 6 runtime check would trap),
    /// and it captures only `side`.
    @MainActor
    static func templateImage(side: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { @Sendable _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setFillColor(NSColor.black.cgColor)
            context.addPath(NeedlbarGlyph.path(side: side))
            context.fillPath(using: .winding)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Needlbar"
        return image
    }

    /// Adds an arc about `center` from the current point to `end`. `clockwise` is the direction on
    /// screen in a y-down space, which is increasing angle in the raw coordinates used here.
    private static func addArc(to path: CGMutablePath, center: CGPoint, radius: CGFloat, end: CGPoint, clockwise: Bool) {
        let start = path.currentPoint
        let startAngle = atan2(start.y - center.y, start.x - center.x)
        let endAngle = atan2(end.y - center.y, end.x - center.x)
        // CGPath measures `clockwise` in the y-up plane, so on-screen clockwise is `false` here.
        path.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: !clockwise)
    }
}

/// The glyph as a SwiftUI shape. It draws in the largest centred square of the rect it is given.
struct NeedlbarGlyphShape: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let origin = CGAffineTransform(translationX: rect.midX - side / 2, y: rect.midY - side / 2)
        return Path(NeedlbarGlyph.path(side: side)).applying(origin)
    }
}
