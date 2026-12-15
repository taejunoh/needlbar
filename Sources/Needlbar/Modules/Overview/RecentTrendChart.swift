import NeedlbarWidgetSupport
import SwiftUI

/// How one series of a trend chart is drawn. The chart, the legend dot and the tests all read
/// the same two values, so what the legend says is what the plot draws.
struct TrendSeriesStyle: Equatable {
    let series: DesignStyle.Series
    let lineWidth: Double
    /// The opacity of the area under the line, or `nil` for no fill.
    let areaOpacity: Double?

    /// Series 1: `data`, a 1.5 pt line over a 12% area fill.
    static let first = TrendSeriesStyle(
        series: .data, lineWidth: DesignTokens.Size.sparklinePrimaryLine,
        areaOpacity: DesignTokens.Size.sparklineAreaOpacity)
    /// Series 2: `dataSecondary`, a 1 pt line with no fill.
    static let second = TrendSeriesStyle(
        series: .dataSecondary, lineWidth: DesignTokens.Size.sparklineSecondaryLine, areaOpacity: nil)
}

/// Two series on one plot. They differ in form as well as colour (`TrendSeriesStyle`), so the pair
/// reads in greyscale and under Increase Contrast.
struct RecentTrendChart: View {
    let samples: [(Double?, Double?)]

    var body: some View {
        Canvas { context, size in
            let values = samples.flatMap { [$0.0, $0.1] }.compactMap { $0 }
            guard let maximum = values.max(), maximum > 0, samples.count > 1 else { return }
            // Series 2 first, so series 1 and its fill sit on top.
            drawSeries(samples.map(\.1), style: .second, maximum: maximum, size: size, context: &context)
            drawSeries(samples.map(\.0), style: .first, maximum: maximum, size: size, context: &context)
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
        _ values: [Double?], style: TrendSeriesStyle, maximum: Double, size: CGSize,
        context: inout GraphicsContext
    ) {
        // The canvas resolves its colours from its own environment, which carries the colour
        // scheme and the contrast of the view it sits in.
        let color = style.series.color(in: context.environment)
        var line = Path()
        var area = Path()
        for run in Self.segments(values, maximum: maximum, size: size) {
            line.move(to: run[0])
            for point in run.dropFirst() { line.addLine(to: point) }
            // A single sample has no line to fill under.
            guard style.areaOpacity != nil, run.count > 1, let first = run.first, let last = run.last else { continue }
            area.move(to: CGPoint(x: first.x, y: size.height))
            for point in run { area.addLine(to: point) }
            area.addLine(to: CGPoint(x: last.x, y: size.height))
            area.closeSubpath()
        }
        if let areaOpacity = style.areaOpacity {
            context.fill(area, with: .color(color.opacity(areaOpacity)))
        }
        context.stroke(line, with: .color(color), lineWidth: style.lineWidth)
    }
}
