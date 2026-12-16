import NeedlbarWidgetSupport
import SwiftUI

// The system zone's pieces (spec 2026-12-15, section 4.3). A row is a 22 pt line 1 in three
// columns, 72 + 64 + 12 and a right region that takes what is left: 140 in the 288 pt content, and
// about 123 where always-visible scroll bars leave 271. Whatever sits below line 1 follows. The
// popover view puts the rows together and gives each one a single VoiceOver element.

enum SystemRowMetrics {
    static let labelWidth: CGFloat = 72
    static let valueWidth: CGFloat = 64
    static let gap: CGFloat = 12
    /// The right region's width at the 288 pt content width. It shrinks with the content.
    static let rightWidth: CGFloat = 140
    static let lineHeight: CGFloat = 22
    static let detailLineHeight: CGFloat = 14
    static let bandHeight: CGFloat = 28
    static let ipLineHeight: CGFloat = 16
    static let coreBarHeight: CGFloat = 20
}

/// Line 1 of a system row: the label (`body`, medium), the value (`value`) and a right region
/// 140 wide. A value that is a placeholder is secondary, and a stale one is at the last-known
/// opacity.
struct SystemRowLine<Right: View>: View {
    let label: String
    /// `nil` for a row without a value (Network).
    let value: String?
    var isPlaceholder = false
    var isStale = false
    /// The tooltip of the whole line: "20.5 GiB used of 32.0 GiB".
    var lineHelp: String?
    @ViewBuilder let right: () -> Right
    @Environment(\.designIncreasedContrast) private var increasedContrast

    var body: some View {
        HStack(spacing: 0) {
            Text(verbatim: label)
                .font(DesignStyle.bodyLabel)
                .lineLimit(1)
                .frame(width: SystemRowMetrics.labelWidth, alignment: .leading)
            Text(verbatim: value ?? "")
                .font(DesignStyle.value)
                .foregroundStyle(isPlaceholder ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                .lineLimit(1)
                .opacity(isStale ? DesignTokens.lastKnownOpacity(increasedContrast: increasedContrast) : 1)
                .frame(width: SystemRowMetrics.valueWidth, alignment: .leading)
            Spacer().frame(width: SystemRowMetrics.gap)
            // The right region takes what is left and never pushes the columns: what it holds
            // is an overlay, so a text wider than the region (the battery line) spills into the
            // gap on its left instead of widening the row.
            Color.clear
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) { right() }
        }
        .frame(height: SystemRowMetrics.lineHeight)
        .contentShape(Rectangle())
        .conditionalHelp(lineHelp)
    }
}

/// The warning that stands in place of a bar, the cores or the battery text while a row's data is
/// stale: a symbol and the word, `label` medium.
struct SystemStaleMark: View {
    var body: some View {
        StatusText(DashboardReadabilityPolicy.systemStatus(.stale) ?? "Stale", tone: .needsAttention)
            .font(DesignStyle.label.weight(.medium))
            .lineLimit(1)
            .fixedSize()
    }
}

/// A 140 x 6 capsule: the empty track and, from the left, the used fraction in `data`. With no
/// reading it is the empty track.
struct CapacityBar: View {
    /// 0 to 100, or `nil` for an empty track.
    let percent: Double?

    var body: some View {
        Capsule()
            .fill(DesignStyle.track)
            .frame(height: DesignTokens.Size.bar)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    if let percent, percent > 0 {
                        Capsule()
                            .fill(DesignStyle.data)
                            .frame(width: proxy.size.width * CGFloat(min(1, percent / 100)))
                    }
                }
            }
            .accessibilityHidden(true)
    }
}

/// A second line under a system row: a left text and a right text in `label` secondary, 14 high,
/// with at least 8 pt between them. The two have no other spacing, so the gap is the spacer's alone.
struct SystemDetailLine<Left: View, Right: View>: View {
    @ViewBuilder let left: () -> Left
    @ViewBuilder let right: () -> Right

    var body: some View {
        HStack(spacing: 0) {
            left()
            Spacer(minLength: DesignTokens.Spacing.medium)
            right()
        }
        .font(DesignStyle.label)
        .foregroundStyle(.secondary)
        .frame(height: SystemRowMetrics.detailLineHeight)
    }
}

/// Disk I/O and Network: two legend lines on the left (a dot, the name, the rate right-aligned at
/// x 136) and a sparkline 140 x 28 on the right. Series 1 is `data`, series 2 `dataSecondary`.
struct SystemBand: View {
    struct Legend {
        let name: String
        let rate: String
        let series: DesignStyle.Series
    }

    let first: Legend
    let second: Legend
    let samples: [(Double?, Double?)]
    var isStale = false
    @Environment(\.designIncreasedContrast) private var increasedContrast

    var body: some View {
        HStack(alignment: .top, spacing: SystemRowMetrics.gap) {
            VStack(alignment: .leading, spacing: 0) {
                legend(first)
                legend(second)
            }
            .frame(width: SystemRowMetrics.labelWidth + SystemRowMetrics.valueWidth, alignment: .leading)
            RecentTrendChart(samples: samples)
                .frame(maxWidth: .infinity)
                .frame(height: SystemRowMetrics.bandHeight)
                .opacity(isStale ? DesignTokens.lastKnownOpacity(increasedContrast: increasedContrast) : 1)
        }
        .frame(height: SystemRowMetrics.bandHeight)
    }

    private func legend(_ legend: Legend) -> some View {
        HStack(spacing: 0) {
            Circle().fill(legend.series).frame(width: 6, height: 6).accessibilityHidden(true)
            Text(legend.name)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.leading, 6)
            Spacer(minLength: DesignTokens.Spacing.small)
            Text(verbatim: legend.rate)
                .font(DesignStyle.labelValue)
                .lineLimit(1)
                .fixedSize()
        }
        .font(DesignStyle.label)
        .frame(height: SystemRowMetrics.detailLineHeight)
    }
}

/// Text that may be cut in the middle, with its whole as the tooltip and the VoiceOver value: the
/// volume name and an IP address are the only such texts on the dashboard.
struct DashboardTruncatingText: View {
    let value: DashboardMetricValue

    var body: some View {
        Text(verbatim: value.fullValue)
            .lineLimit(1)
            .truncationMode(value.truncation)
            .help(value.helpValue)
    }
}
