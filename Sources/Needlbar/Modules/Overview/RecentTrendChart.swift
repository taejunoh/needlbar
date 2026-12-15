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
            // No data at all stays blank. Data that is all zero is a flat line on the baseline: the
            // scale is then 1, so zero sits at the bottom.
            let values = samples.flatMap { [$0.0, $0.1] }.compactMap { $0 }
            guard let largest = values.max() else { return }
            let maximum = largest > 0 ? largest : 1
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

    /// 3 pt above and below the lines of a plot 20 pt high or more, 2 pt in a shorter one.
    nonisolated static func verticalInset(height: CGFloat) -> CGFloat { height < 20 ? 2 : 3 }

    private func drawSeries(
        _ values: [Double?], style: TrendSeriesStyle, maximum: Double, size: CGSize,
        context: inout GraphicsContext
    ) {
        // The canvas resolves its colours from its own environment, which carries the colour
        // scheme and the contrast of the view it sits in.
        let color = style.series.color(in: context.environment)
        var line = Path()
        var area = Path()
        var dots = Path()
        // The lines stay inside the plot by their own thickness: a peak at the top edge is drawn
        // whole, not cut in half.
        let inset = Self.verticalInset(height: size.height)
        let plot = CGSize(width: size.width, height: max(1, size.height - 2 * inset))
        for run in Self.segments(values, maximum: maximum, size: plot).map({ run in
            run.map { CGPoint(x: $0.x, y: $0.y + inset) }
        }) {
            // One sample between gaps has no line to draw: it is a dot, kept inside the plot.
            if run.count == 1 {
                let radius = style.lineWidth
                let x = min(max(run[0].x, radius), max(radius, size.width - radius))
                dots.addEllipse(in: CGRect(x: x - radius, y: run[0].y - radius, width: 2 * radius, height: 2 * radius))
                continue
            }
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
        context.fill(dots, with: .color(color))
    }
}
