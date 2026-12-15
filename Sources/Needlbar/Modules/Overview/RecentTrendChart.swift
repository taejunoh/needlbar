import NeedlbarWidgetSupport
import SwiftUI

/// Two series on one plot. They differ in form as well as colour: series 1 is a 1.5 pt line over a
/// 12% area fill, series 2 a 1 pt line with no fill, so the pair reads in greyscale and under
/// Increase Contrast.
struct RecentTrendChart: View {
    let samples: [(Double?, Double?)]
    let firstColor: Color
    let secondColor: Color

    var body: some View {
        Canvas { context, size in
            let values = samples.flatMap { [$0.0, $0.1] }.compactMap { $0 }
            guard let maximum = values.max(), maximum > 0, samples.count > 1 else { return }
            // Series 2 first, so series 1 and its fill sit on top.
            drawSeries(
                samples.map(\.1), color: secondColor, lineWidth: DesignTokens.Size.sparklineSecondaryLine,
                fillsArea: false, maximum: maximum, size: size, context: &context)
            drawSeries(
                samples.map(\.0), color: firstColor, lineWidth: DesignTokens.Size.sparklinePrimaryLine,
                fillsArea: true, maximum: maximum, size: size, context: &context)
        }
        .background(
            DesignStyle.plot, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.small, style: .continuous)
        )
        .accessibilityHidden(true)
    }

    /// The points of each unbroken run of samples. A missing sample ends a run.
    nonisolated static func segments(_ values: [Double?], maximum: Double, size: CGSize) -> [[CGPoint]] {
        var runs: [[CGPoint]] = []
        var current: [CGPoint] = []
        for (index, value) in values.enumerated() {
            guard let value else {
                if !current.isEmpty { runs.append(current) }
                current = []
                continue
            }
            let x = size.width * CGFloat(index) / CGFloat(max(1, values.count - 1))
            let y = size.height * (1 - CGFloat(value / maximum))
            current.append(CGPoint(x: x, y: y))
        }
        if !current.isEmpty { runs.append(current) }
        return runs
    }

    private func drawSeries(
        _ values: [Double?], color: Color, lineWidth: Double, fillsArea: Bool, maximum: Double,
        size: CGSize, context: inout GraphicsContext
    ) {
        var line = Path()
        var area = Path()
        for run in Self.segments(values, maximum: maximum, size: size) {
            line.move(to: run[0])
            for point in run.dropFirst() { line.addLine(to: point) }
            // A single sample has no line to fill under.
            guard fillsArea, run.count > 1, let first = run.first, let last = run.last else { continue }
            area.move(to: CGPoint(x: first.x, y: size.height))
            for point in run { area.addLine(to: point) }
            area.addLine(to: CGPoint(x: last.x, y: size.height))
            area.closeSubpath()
        }
        if fillsArea {
            context.fill(area, with: .color(color.opacity(DesignTokens.Size.sparklineAreaOpacity)))
        }
        context.stroke(line, with: .color(color), lineWidth: lineWidth)
    }
}
