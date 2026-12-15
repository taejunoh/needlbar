import Foundation
import NeedlbarCore

/// The words the dashboard row and Settings show for one provider's quota figure.
/// Both build them here, so they cannot differ.
public struct QuotaFigureTexts: Equatable, Sendable {
    /// The percent of the figure's reading; `nil` when there is none.
    public let percent: String?
    /// True when the figure's reading is last known.
    public let isLastKnown: Bool
    /// Set when a reading was left out because its limit reset after it was taken.
    public let awaitingText: String?
    /// Claude only: where the described reading came from.
    public let sourceText: String?
    /// "Received locally" for a status-line reading, otherwise "Last checked".
    public let observationLabel: String
    /// The described reading's time, medium date and short time.
    public let lastCheckedText: String?
    /// When the shown reading was taken. `nil` with no reading, or an unknown time.
    public let readingCheckedAt: Date?

    public init(provider: ProviderID, figure: ProviderQuotaFigure) {
        percent = figure.reading.map { MetricFormatter.quotaRemaining($0.remainingPercent) }
        isLastKnown = figure.reading?.freshness == .lastKnown
        awaitingText = Self.awaitingText(provider: provider, figure: figure)
        // The reading shown, or when there is none the superseded one checked last.
        let described = figure.reading ?? Self.mostRecentlyChecked(figure.supersededByReset)
        if provider == .claude, let described {
            sourceText = described.source == .claudeCodeStatusLine ? "Reported by Claude Code" : "Claude usage"
        } else {
            sourceText = nil
        }
        readingCheckedAt = figure.reading?.checkedAt
        observationLabel = described?.source == .claudeCodeStatusLine ? "Received locally" : "Last checked"
        lastCheckedText = described?.checkedAt.map {
            DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .short)
        }
    }

    private static func awaitingText(provider: ProviderID, figure: ProviderQuotaFigure) -> String? {
        guard figure.awaitsFreshReading else { return nil }
        let plain = "Awaiting fresh reading"
        guard figure.reading != nil else { return plain }
        var names: [String] = []
        for reading in figure.supersededByReset {
            // Only the fixed names: a provider-supplied title is never shown here.
            guard let name = QuotaWindowTitles.title(for: reading.windowID, provider: provider) else { return plain }
            names.append(name)
        }
        return "\(names.joined(separator: ", ")) · \(plain)"
    }

    private static func mostRecentlyChecked(_ readings: [ProviderQuotaFigure.Reading]) -> ProviderQuotaFigure.Reading? {
        var latest: ProviderQuotaFigure.Reading?
        for reading in readings {
            guard let best = latest else {
                latest = reading
                continue
            }
            if let checkedAt = reading.checkedAt, checkedAt > (best.checkedAt ?? .distantPast) {
                latest = reading
            }
        }
        return latest
    }
}
