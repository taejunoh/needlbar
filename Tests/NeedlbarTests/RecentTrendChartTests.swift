import CoreGraphics
import NeedlbarWidgetSupport
import Testing

@testable import NeedlbarApp

/// The two series differ in form as well as colour (spec 2026-12-15 section 1): series 1 is a
/// 1.5 pt line over a 12% area fill, series 2 a 1 pt line with no fill.
@Suite struct RecentTrendChartTests {
    @Test func theSeriesFormsAreTheSpecifiedWidthsAndFill() {
        #expect(DesignTokens.Size.sparklinePrimaryLine == 1.5)
        #expect(DesignTokens.Size.sparklineSecondaryLine == 1)
        #expect(DesignTokens.Size.sparklineAreaOpacity == 0.12)
        #expect(DesignTokens.Size.sparklinePrimaryLine > DesignTokens.Size.sparklineSecondaryLine)
    }

    @Test func aMissingSampleEndsARunSoTheLineAndItsAreaNeverBridgeTheGap() {
        let runs = RecentTrendChart.segments(
            [0, 5, nil, 10, 10, nil], maximum: 10, size: CGSize(width: 50, height: 20))
        #expect(runs == [
            [CGPoint(x: 0, y: 20), CGPoint(x: 10, y: 10)],
            [CGPoint(x: 30, y: 0), CGPoint(x: 40, y: 0)],
        ])
    }

    @Test func noSamplesGiveNoRuns() {
        #expect(RecentTrendChart.segments([nil, nil], maximum: 1, size: CGSize(width: 10, height: 10)).isEmpty)
        #expect(RecentTrendChart.segments([], maximum: 1, size: CGSize(width: 10, height: 10)).isEmpty)
    }
}
