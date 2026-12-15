import NeedlbarWidgetSupport
import SwiftUI

enum DashboardReadabilityPolicy {
    static func systemStatus(_ freshness: DashboardFreshness) -> String? {
        switch freshness {
        case .fresh, .unavailable: nil
        case .stale: "Stale"
        }
    }

    static func providerStatus(usage: PresentationFreshness, quota: PresentationFreshness) -> String? {
        let abnormal = [("Usage", usage), ("Quota", quota)].filter { _, status in
            switch status {
            case .fresh, .unavailable: false
            case .stale, .requiresAuthentication, .error: true
            }
        }

        switch abnormal.count {
        case 0:
            return nil
        case 1:
            switch abnormal[0].1 {
            case .stale: return "Stale"
            case .requiresAuthentication: return "Sign-in required"
            case .error: return "Error"
            case .fresh, .unavailable: preconditionFailure("filtered above")
            }
        case 2:
            return abnormal.map { stream, status in
                let label: String
                switch status {
                case .stale: label = "stale"
                case .requiresAuthentication: label = "sign-in required"
                case .error: label = "error"
                case .fresh, .unavailable: preconditionFailure("filtered above")
                }
                return "\(stream) \(label)"
            }.joined(separator: " · ")
        default:
            preconditionFailure("filtered above")
        }
    }
}

struct DashboardMetricValue {
    let fullValue: String
    let truncation: Text.TruncationMode

    init(_ fullValue: String, truncation: Text.TruncationMode = .tail) {
        self.fullValue = fullValue
        self.truncation = truncation
    }

    var helpValue: String { fullValue }
    var accessibilityValue: String { fullValue }
}

enum DashboardSurfaceTint {
    /// Over the panel's `.popover` material. 0.85 is the lowest value that keeps the status text
    /// at 4.5:1 on the worst backdrops measured (a white or a black window behind the panel on
    /// macOS 27.2.1: light #F2F2F2, dark #393939; warning and error text 6.3 and 5.6 or better).
    /// `MenuPanelChromeTests` recomputes this, so lowering it needs a new measurement.
    static let opacity: Double = 0.85
}

struct DashboardSurface<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background {
                Rectangle().fill(Color(nsColor: .windowBackgroundColor).opacity(DashboardSurfaceTint.opacity))
            }
    }
}

extension View {
    /// SwiftUI's macOS DisclosureGroup reacts only on its triangle (about 8 pt wide).
    func disclosureLabelTap(_ toggle: @escaping () -> Void) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: toggle)
    }
}

/// The footer's text buttons: a 24 pt tall target with a rounded hover and pressed background.
struct DashboardFooterButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        DashboardFooterButtonBody(configuration: configuration)
    }
}

struct DashboardFooterButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @State private var isHovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        configuration.label
            .padding(.horizontal, 8)
            .frame(minHeight: 24)
            .contentShape(shape)
            .background(shape.fill(Color.primary.opacity(configuration.isPressed ? 0.14 : (isHovered ? 0.08 : 0))))
            .onHover { isHovered = $0 }
    }
}

struct DashboardSection<Content: View>: View {
    let title: String
    let icon: String
    let freshness: DashboardFreshness?
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Image(systemName: icon)
                    .foregroundStyle(DesignStyle.data)
                    .accessibilityHidden(true)
                Text(title).font(.headline.weight(.semibold))
                Spacer(minLength: 8)
                if let freshness, let status = DashboardReadabilityPolicy.systemStatus(freshness) {
                    StatusText(status, tone: .needsAttention)
                        .font(.caption.weight(.medium))
                        .accessibilityLabel("\(title) data \(status)")
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                freshness.flatMap(DashboardReadabilityPolicy.systemStatus).map { "\(title), \($0)" } ?? title
            )
            .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
    }
}

struct DashboardMetricRow: View {
    let label: String
    let value: DashboardMetricValue

    var body: some View {
        GridRow(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .gridColumnAlignment(.leading)
                .layoutPriority(1)
            Text(value.fullValue)
                .fontWeight(.semibold)
                .monospacedDigit()
                .lineLimit(1)
                .truncationMode(value.truncation)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .gridColumnAlignment(.trailing)
                .help(value.helpValue)
                .accessibilityValue(value.accessibilityValue)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(value.accessibilityValue)")
    }
}

struct DashboardMetricGrid<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 5) {
            content()
        }
        .frame(maxWidth: .infinity)
    }
}

struct DashboardMetricText: View {
    let value: DashboardMetricValue

    var body: some View {
        Text(value.fullValue)
            .fontWeight(.semibold)
            .monospacedDigit()
            .lineLimit(1)
            .truncationMode(value.truncation)
            .help(value.helpValue)
            .accessibilityElement(children: .ignore)
            .accessibilityValue(value.accessibilityValue)
    }
}

struct MetricGauge: View {
    let value: Double?
    let label: String
    let accessibilityMetric: String
    let tint: Color

    var body: some View {
        ZStack {
            if let value {
                Circle().stroke(tint.opacity(0.18), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: CGFloat(max(0, min(1, value / 100))))
                    .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            } else {
                Circle().strokeBorder(.tertiary, lineWidth: 7)
            }
            Text(label).font(.caption.weight(.semibold).monospacedDigit())
        }
        .frame(width: 52, height: 52)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(value.map { _ in "\(accessibilityMetric), \(label)" } ?? "\(accessibilityMetric) unavailable")
    }
}

/// What VoiceOver reads for the per-core bars: one summary instead of one stop per core.
enum PerCoreActivitySummary {
    static func value(_ values: [Double]) -> String {
        let percents = values.filter(\.isFinite).map { Int(max(0, min(100, $0)).rounded()) }
        guard let highest = percents.max() else { return "No per-core data" }
        if percents.count == 1 { return "1 core, \(percents[0])%" }
        let average = Int((Double(percents.reduce(0, +)) / Double(percents.count)).rounded())
        return "\(percents.count) cores, average \(average)%, highest \(highest)%"
    }
}

struct PerCoreActivityBars: View {
    let values: [Double]

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(values.enumerated()), id: \.offset) { _, value in
                GeometryReader { proxy in
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(DesignStyle.track)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(DesignStyle.data)
                            .frame(height: proxy.size.height * max(0, min(1, value / 100)))
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 28, maxHeight: 28)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 28, maxHeight: 28)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel("CPU cores")
        .accessibilityValue(PerCoreActivitySummary.value(values))
    }
}

struct DashboardTrendMetrics: View {
    let firstTitle: String
    let firstValue: DashboardMetricValue
    let secondTitle: String
    let secondValue: DashboardMetricValue
    let samples: [(Double?, Double?)]
    let accessibilityLabel: String

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                legend(firstTitle, firstValue, TrendSeriesStyle.first.series)
                legend(secondTitle, secondValue, TrendSeriesStyle.second.series)
            }
            RecentTrendChart(samples: samples)
                .frame(height: 34)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
        }
        .padding(.top, 3)
    }

    private func legend(_ title: String, _ value: DashboardMetricValue, _ series: DesignStyle.Series) -> some View {
        HStack(spacing: 5) {
            Circle().fill(series).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Spacer(minLength: 4)
            DashboardMetricText(value: value).font(.caption2)
        }
    }
}

// MARK: - Provider rows (spec 2026-12-15, section 1 "How a quota is drawn")

/// The 6 pt capsule bar of a quota row: the empty track, and the remaining fraction from the left
/// in `data`, or in the status colour at Low and Critical. A last-known reading is drawn at the
/// last-known opacity, and with no figure the track is empty. VoiceOver reads the number in the
/// row's summary, so the bar is hidden from it.
struct QuotaBar: View {
    let figure: QuotaRowFigure
    @Environment(\.designIncreasedContrast) private var increasedContrast

    var body: some View {
        Capsule()
            .fill(DesignStyle.track)
            .frame(height: DesignTokens.Size.bar)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    if let fraction = figure.fraction, fraction > 0 {
                        Capsule()
                            .fill(fill)
                            .frame(width: proxy.size.width * fraction)
                    }
                }
            }
            .opacity(figure.isDimmed ? DesignTokens.lastKnownOpacity(increasedContrast: increasedContrast) : 1)
            .accessibilityHidden(true)
    }

    private var fill: Color {
        switch figure.level {
        case .low: Color.statusText(.warning)
        case .critical: Color.statusText(.error)
        case .normal, nil: DesignStyle.data
        }
    }
}

/// The trailing edge of each provider figure, so a test can check they all end at the same x.
struct DashboardFigureEdgeKey: PreferenceKey {
    static let defaultValue: [CGFloat] = []
    static func reduce(value: inout [CGFloat], nextValue: () -> [CGFloat]) { value += nextValue() }
}

extension View {
    func reportsFigureEdge() -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: DashboardFigureEdgeKey.self, value: [proxy.frame(in: .global).maxX])
            }
        }
    }
}

/// The percent of a quota row, in the figure type at the primary colour. The bar fill and the mark
/// carry the status colour, not the figure.
struct QuotaFigureText: View {
    let figure: QuotaRowFigure
    @Environment(\.designIncreasedContrast) private var increasedContrast

    var body: some View {
        Text(verbatim: figure.text)
            .font(DesignStyle.figure)
            .foregroundStyle(.primary)
            .lineLimit(1)
            .fixedSize()
            .frame(height: 28)
            .reportsFigureEdge()
            .opacity(figure.isDimmed ? DesignTokens.lastKnownOpacity(increasedContrast: increasedContrast) : 1)
    }
}

/// The status mark after a provider's name: a symbol and a word. Low is a warning and Critical an
/// error; a stream status is a warning.
struct RowMarkView: View {
    let mark: RowMark

    var body: some View {
        switch mark {
        case let .status(text):
            StatusText(text, tone: .needsAttention)
        case .level(.low):
            StatusText(String(localized: "Low"), tone: .warning)
        case .level(.critical):
            StatusText(String(localized: "Critical"), tone: .error)
        case .level(.normal):
            EmptyView()
        }
    }
}

/// "Checking…" with a small spinner, in the mark slot while a check runs and Check now is not on
/// the row.
struct RowCheckingIndicator: View {
    var body: some View {
        HStack(spacing: 4) {
            ProgressView().controlSize(.mini).frame(width: 10, height: 10)
            Text("Checking…").foregroundStyle(.secondary)
        }
    }
}

/// Fable on its own line, under the caption.
struct FableOwnLine: View {
    let fable: SystemDashboardPresentation.FableQuotaDetail
    /// The caption's state is Fable's too, so the line carries no status words of its own.
    let sharesCaptionState: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.medium) {
            HStack(spacing: 4) {
                Text("Fable")
                if !sharesCaptionState, let status = fable.compactStatusText {
                    Text("·").accessibilityHidden(true)
                    StatusText(status, tone: .needsAttention)
                }
            }
            .foregroundStyle(
                sharesCaptionState || fable.statusText == nil ? Color.secondary : Color.statusText(.warning))
            Spacer(minLength: DesignTokens.Spacing.medium)
            Text("\(fable.remaining) remaining").font(DesignStyle.labelValue)
        }
        .font(DesignStyle.label)
        .frame(minHeight: 14)
    }
}

/// Line 2 of a quota row: the caption on the left and, for Claude, Fable on the right. Short of
/// room it drops the word "checked", then Fable moves to its own line under the caption. The
/// caption is part of the row's summary element, so it is hidden from VoiceOver here; Fable is
/// its own element.
struct QuotaCaptionLine: View {
    let provider: SystemDashboardPresentation.AIProvider

    var body: some View {
        let fable = provider.fable
        if let fable, fable.placement == .captionLine {
            ViewThatFits(in: .horizontal) {
                row(provider.rowCaption, fable: fable)
                row(provider.rowCaptionWithoutChecked, fable: fable)
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.small) {
                    row(provider.rowCaption, fable: nil, fixed: false)
                    FableOwnLine(fable: fable, sharesCaptionState: true)
                }
            }
            .font(DesignStyle.label)
            .padding(.top, DesignTokens.Spacing.small)
        } else if !provider.rowCaption.isEmpty || fable != nil {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.small) {
                if !provider.rowCaption.isEmpty {
                    row(provider.rowCaption, fable: nil, fixed: false)
                }
                if let fable { FableOwnLine(fable: fable, sharesCaptionState: false) }
            }
            .font(DesignStyle.label)
            .padding(.top, DesignTokens.Spacing.small)
        }
    }

    private func row(
        _ text: String, fable: SystemDashboardPresentation.FableQuotaDetail?, fixed: Bool = true
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            captionText(text)
                .fixedSize(horizontal: fixed, vertical: true)
                .accessibilityHidden(true)
            if let fable {
                Spacer(minLength: DesignTokens.Spacing.medium)
                fableOnCaptionLine(fable)
            }
        }
        .frame(minHeight: 14)
    }

    /// The window name, countdown and age, or the reason when there is no reading.
    @ViewBuilder
    private func captionText(_ text: String) -> some View {
        if let tone = provider.compactQuotaLabelTone {
            StatusText(text, tone: tone)
        } else {
            Text(verbatim: text)
                .foregroundStyle(.secondary)
                .conditionalHelp(provider.rowCaptionHelp)
        }
    }

    private func fableOnCaptionLine(_ fable: SystemDashboardPresentation.FableQuotaDetail) -> some View {
        // No status words and no orange here: on this line Fable's state is the caption's.
        // VoiceOver is told it in the value.
        HStack(spacing: 4) {
            Text("Fable").foregroundStyle(.secondary)
            Text(fable.remaining).font(DesignStyle.labelValue)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel("Fable")
        .accessibilityValue(fable.captionAccessibilityValue)
    }
}

extension View {
    /// A tooltip only when there is one: `.help("")` still makes an empty tooltip.
    @ViewBuilder
    func conditionalHelp(_ text: String?) -> some View {
        if let text { help(text) } else { self }
    }
}
