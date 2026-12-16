import Foundation
import NeedlbarWidgetSupport

/// The one quota figure a provider shows in the menu bar, the dashboard row and
/// Settings: the lowest window that is still valid, and whether it is current.
public struct ProviderQuotaFigure: Equatable, Sendable {
    public enum Freshness: Equatable, Sendable {
        case current
        case lastKnown
    }

    public struct Reading: Equatable, Sendable {
        public let windowID: String
        public let windowTitle: String
        public let remainingPercent: Double
        /// `nil` when the window has no reset time or the time is not finite.
        public let resetsAt: Date?
        public let freshness: Freshness
        /// `nil` when the time is missing, not finite or after `now`.
        public let checkedAt: Date?
        /// `.direct` for every provider but Claude.
        public let source: ClaudeWindowSource

        public init(
            windowID: String,
            windowTitle: String,
            remainingPercent: Double,
            resetsAt: Date?,
            freshness: Freshness,
            checkedAt: Date?,
            source: ClaudeWindowSource
        ) {
            self.windowID = windowID
            self.windowTitle = windowTitle
            self.remainingPercent = remainingPercent
            self.resetsAt = resetsAt
            self.freshness = freshness
            self.checkedAt = checkedAt
            self.source = source
        }
    }

    /// The reading to show. `nil` means "—".
    public let reading: Reading?
    /// Readings left out because their limit reset after they were taken.
    public let supersededByReset: [Reading]

    public var awaitsFreshReading: Bool { !supersededByReset.isEmpty }

    public init(reading: Reading?, supersededByReset: [Reading]) {
        self.reading = reading
        self.supersededByReset = supersededByReset
    }
}

public enum ProviderQuotaFigureSelector {
    public static func select(snapshot: ProviderSnapshot, now: Date) -> ProviderQuotaFigure {
        var valid: [ProviderQuotaFigure.Reading] = []
        var superseded: [ProviderQuotaFigure.Reading] = []
        for candidate in candidates(snapshot: snapshot, now: now) {
            if isSupersededByReset(candidate, now: now) {
                superseded.append(lastKnown(candidate))
            } else {
                valid.append(candidate)
            }
        }
        var lowest: ProviderQuotaFigure.Reading?
        for candidate in valid {
            guard let best = lowest else {
                lowest = candidate
                continue
            }
            let isLower = candidate.remainingPercent < best.remainingPercent
            let isCurrentTie = candidate.remainingPercent == best.remainingPercent
                && candidate.freshness == .current && best.freshness == .lastKnown
            if isLower || isCurrentTie {
                lowest = candidate
            }
        }
        return ProviderQuotaFigure(reading: lowest, supersededByReset: superseded)
    }

    /// The short time on the day of `now`, otherwise the short date and time: the
    /// widget's "Last checked" format.
    public static func checkedTimeText(
        _ checkedAt: Date, now: Date, calendar: Calendar, locale: Locale
    ) -> String {
        WidgetPresentation.lastCheckedTime(checkedAt, now: now, calendar: calendar, locale: locale)
    }

    private static let claudeMainWindowIDs = ["claude.session", "claude.weekly"]

    private static func candidates(snapshot: ProviderSnapshot, now: Date) -> [ProviderQuotaFigure.Reading] {
        switch snapshot.provider {
        case .claude:
            return claudeCandidates(snapshot: snapshot, now: now)
        case .codex:
            return codexCandidates(snapshot: snapshot, now: now)
        case .cursor, .gemini:
            return []
        }
    }

    private static func claudeCandidates(snapshot: ProviderSnapshot, now: Date) -> [ProviderQuotaFigure.Reading] {
        let selected = ClaudeQuotaPresentationSelector.select(snapshot: snapshot, now: now)
        var main: [ProviderQuotaFigure.Reading] = []
        if let window = selected.fiveHour {
            main.append(reading(id: "claude.session", title: "Session", window: window))
        }
        if let window = selected.sevenDay {
            main.append(reading(id: "claude.weekly", title: "Weekly", window: window))
        }
        if !main.isEmpty {
            return main.filter { $0.remainingPercent.isFinite }
        }
        let others = (snapshot.quota?.windows ?? []).filter { window in
            !claudeMainWindowIDs.contains(window.id) && window.id != QuotaWindow.claudeFableWeeklyID
        }
        return others.map { window in
            reading(
                id: window.id,
                title: window.title,
                window: ClaudeQuotaPresentationSelector.directWindow(window, snapshot: snapshot, now: now)
            )
        }.filter { $0.remainingPercent.isFinite }
    }

    private static func reading(
        id: String, title: String, window: DisplayedClaudeWindow
    ) -> ProviderQuotaFigure.Reading {
        ProviderQuotaFigure.Reading(
            windowID: id,
            windowTitle: title,
            remainingPercent: window.remainingPercent,
            resetsAt: window.resetsAt,
            freshness: window.isLastKnown ? .lastKnown : .current,
            checkedAt: window.observedAt,
            source: window.source
        )
    }

    private static func codexCandidates(snapshot: ProviderSnapshot, now: Date) -> [ProviderQuotaFigure.Reading] {
        let freshness: ProviderQuotaFigure.Freshness = snapshot.quotaStatus == .fresh ? .current : .lastKnown
        let checkedAt = usableTime(snapshot.quotaLastSuccessfulAt, now: now)
        return (snapshot.quota?.windows ?? []).filter { $0.remainingPercent.isFinite }.map { window in
            ProviderQuotaFigure.Reading(
                windowID: window.id,
                windowTitle: window.title,
                remainingPercent: window.remainingPercent,
                resetsAt: window.resetsAt.flatMap { $0.timeIntervalSince1970.isFinite ? $0 : nil },
                freshness: freshness,
                checkedAt: checkedAt,
                source: .direct
            )
        }
    }

    private static func usableTime(_ date: Date?, now: Date) -> Date? {
        guard now.timeIntervalSince1970.isFinite, let date,
              date.timeIntervalSince1970.isFinite, date <= now else { return nil }
        return date
    }

    /// A reset makes a reading wrong only when the reading was taken before it. An
    /// unknown reading time cannot show that it was taken after.
    private static func isSupersededByReset(_ reading: ProviderQuotaFigure.Reading, now: Date) -> Bool {
        isSupersededByReset(resetsAt: reading.resetsAt, checkedAt: reading.checkedAt, now: now)
    }

    /// The same rule for a window that is not a candidate for the figure (Claude's Fable weekly):
    /// a reset makes a reading wrong only when the reading was taken before it.
    public static func isSupersededByReset(resetsAt: Date?, checkedAt: Date?, now: Date) -> Bool {
        guard let reset = resetsAt, reset <= now else { return false }
        guard let checkedAt else { return true }
        return checkedAt < reset
    }

    private static func lastKnown(_ reading: ProviderQuotaFigure.Reading) -> ProviderQuotaFigure.Reading {
        ProviderQuotaFigure.Reading(
            windowID: reading.windowID,
            windowTitle: reading.windowTitle,
            remainingPercent: reading.remainingPercent,
            resetsAt: reading.resetsAt,
            freshness: .lastKnown,
            checkedAt: reading.checkedAt,
            source: reading.source
        )
    }
}
