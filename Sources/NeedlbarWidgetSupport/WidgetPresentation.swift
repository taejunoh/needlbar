import Foundation

public enum WidgetDisplayFreshness: Equatable, Sendable {
    case fresh
    case stale
    case unavailable
}

/// A reset countdown, rounded down: whole days from one day, whole hours from one hour.
public enum WidgetCountdown: Equatable, Sendable {
    case days(Int)
    case hours(Int)
    case underOneHour

    public var text: String {
        switch self {
        case .days(let days): "\(days)d"
        case .hours(let hours): "\(hours)h"
        case .underOneHour: "<1h"
        }
    }

    public var spokenText: String {
        switch self {
        case .days(let days): days == 1 ? "1 day" : "\(days) days"
        case .hours(let hours): hours == 1 ? "1 hour" : "\(hours) hours"
        case .underOneHour: "less than 1 hour"
        }
    }
}

/// The level of a shown percent. A column without a value has no level. The widget marks
/// low and critical with a word and a symbol as well as colour.
public enum WidgetRemainingLevel: Equatable, Sendable {
    case normal
    /// Below 20 percent.
    case low
    /// Below 10 percent.
    case critical
}


/// An sRGB colour in whole 0...255 channels.
public struct WidgetStatusRGB: Equatable, Sendable {
    public let red: Int
    public let green: Int
    public let blue: Int

    public init(_ red: Int, _ green: Int, _ blue: Int) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}

/// The warning and error text colours, fixed sRGB so they do not drift with the OS system
/// colours. The widget extension compiles this file and cannot link the app module, so this
/// is the single place the literals live: the app's `StatusPalette` and the widget's tint
/// both read them from here.
public enum WidgetStatusPalette {
    public static func warning(dark: Bool) -> WidgetStatusRGB {
        dark ? WidgetStatusRGB(0xFF, 0x9F, 0x0A) : WidgetStatusRGB(0x8F, 0x44, 0x00)
    }

    public static func error(dark: Bool) -> WidgetStatusRGB {
        dark ? WidgetStatusRGB(0xFF, 0x9A, 0x90) : WidgetStatusRGB(0xA8, 0x23, 0x1C)
    }

    /// Low is a warning and critical an error; a normal level has no status colour.
    public static func rgb(for level: WidgetRemainingLevel, dark: Bool) -> WidgetStatusRGB? {
        switch level {
        case .low: warning(dark: dark)
        case .critical: error(dark: dark)
        case .normal: nil
        }
    }
}

/// What a quota column shows, before any text is made.
public enum WidgetQuotaStatus: Equatable, Sendable {
    case fresh(WidgetQuotaHeadline)
    case stale(WidgetQuotaHeadline, lastCheckedAt: Date)
    /// Claude Code stopped reporting plan usage after this reading.
    case planUsageUnavailable(WidgetQuotaHeadline, lastCheckedAt: Date)
    case awaitingFreshReading(WidgetQuotaHeadline)
    case unavailable
}

/// The small Fable text beside the Claude figure.
public struct WidgetFableText: Equatable, Sendable {
    /// `Fable 71%`, or `Fable —` once Fable's own reset has passed.
    public let text: String
    /// The level of the shown percent, or `nil` for the dash. Low and critical are drawn
    /// semibold in the primary colour; anything else uses the secondary colour.
    public let level: WidgetRemainingLevel?
}

/// Everything the widget draws for one provider column.
public struct WidgetQuotaColumn: Equatable, Sendable {
    public let title: String
    public let figure: String
    /// Bar fill from 0 to 1. `nil` draws an empty track.
    public let fraction: Double?
    /// `nil` means no colour.
    public let level: WidgetRemainingLevel?
    public let isDimmed: Bool
    /// Whether the column says its level in words. `false` for a reading that cannot
    /// say how much is left now (past its reset, or no longer updating); a last-known
    /// reading is dimmed but still shows it.
    public let showsLevel: Bool
    public let detail: String
    /// A shorter caption for when `detail` does not fit at full size. `nil` when the
    /// caption has no shorter form.
    public let compactDetail: String?
    /// `nil` hides the text: no Fable value, or the column shows no figure.
    public let fable: WidgetFableText?
    public let accessibilityLabel: String

    /// The opacity of a last-known column's content. The widget keeps its own value rather than
    /// the app's `DesignTokens.lastKnownOpacity` (0.55).
    public static let dimmedOpacity = 0.45

    /// What every part of the column draws at: the figure, the bar and the Fable text dim
    /// together, so a last-known column never has one part at full strength beside a dimmed
    /// figure.
    public var contentOpacity: Double { isDimmed ? Self.dimmedOpacity : 1 }

    /// `Low` or `Critical`, so the level never rests on colour alone. `nil` when the level
    /// is normal, there is no figure, or the column does not show a level (a reading past
    /// its reset must not say `Critical`).
    public var levelText: String? {
        guard showsLevel else { return nil }
        switch level {
        case .low: return "Low"
        case .critical: return "Critical"
        case .normal, nil: return nil
        }
    }

    init(
        title: String,
        figure: String,
        fraction: Double?,
        level: WidgetRemainingLevel?,
        isDimmed: Bool,
        showsLevel: Bool = true,
        detail: String,
        compactDetail: String? = nil,
        fable: WidgetFableText? = nil,
        accessibilityLabel: String
    ) {
        self.title = title
        self.figure = figure
        self.fraction = fraction
        self.level = level
        self.isDimmed = isDimmed
        self.showsLevel = showsLevel
        self.detail = detail
        self.compactDetail = compactDetail
        self.fable = fable
        self.accessibilityLabel = accessibilityLabel
    }
}

public struct WidgetTodayFooter: Equatable, Sendable {
    public let tokens: String
    public let cost: String
}

/// What the widget draws in place of its columns when it has nothing to show.
public struct WidgetEmptyState: Equatable, Sendable {
    public let title: String
    public let message: String
    public let accessibilityLabel: String
}

public enum WidgetPresentation {
    public static let freshnessHorizon: TimeInterval = 15 * 60
    /// Claude quota has no timed refresh, while Codex and usage refresh every 5
    /// minutes, so its row keeps the app's 20-minute window.
    public static let claudeQuotaFreshnessHorizon: TimeInterval = 20 * 60
    /// The widget never asks WidgetKit to reload sooner than this after the current entry.
    public static let minimumReloadInterval: TimeInterval = 60

    private static let secondsPerDay: TimeInterval = 86_400
    private static let secondsPerHour: TimeInterval = 3_600

    private static func quotaHorizon(for provider: WidgetProvider) -> TimeInterval {
        provider == .claude ? claudeQuotaFreshnessHorizon : freshnessHorizon
    }

    public static func freshness(
        _ state: WidgetStreamState,
        lastSuccessfulAt: Date?,
        now: Date,
        horizon: TimeInterval = freshnessHorizon
    ) -> WidgetDisplayFreshness {
        guard let timestamp = lastSuccessfulAt, timestamp <= now else {
            return .unavailable
        }
        return state == .fresh && now.timeIntervalSince(timestamp) < horizon ? .fresh : .stale
    }

    public static func freshness(_ row: WidgetQuotaRow, now: Date) -> WidgetDisplayFreshness {
        freshness(row.stream, lastSuccessfulAt: row.lastSuccessfulAt, now: now, horizon: quotaHorizon(for: row.provider))
    }

    public static func todayIsCurrent(_ row: WidgetUsageRow, now: Date) -> Bool {
        guard let dayKey = row.localDayKey,
              let offset = row.utcOffsetSeconds,
              offset == TimeZone.current.secondsFromGMT(for: now) else {
            return false
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: now) == dayKey
    }

    // MARK: Formatting

    /// `nil` when the reset is not in the future or is too far away to count.
    public static func countdown(until reset: Date, now: Date) -> WidgetCountdown? {
        let remaining = reset.timeIntervalSince(now)
        guard remaining > 0 else { return nil }
        if remaining >= secondsPerDay {
            return Int(exactly: (remaining / secondsPerDay).rounded(.down)).map(WidgetCountdown.days)
        }
        if remaining >= secondsPerHour {
            return .hours(Int((remaining / secondsPerHour).rounded(.down)))
        }
        return .underOneHour
    }

    /// Whole tokens below 1,000; otherwise K, M, B or T with one decimal place below 100
    /// units. Rounded down, so a value never reads as the next unit up.
    public static func compactTokens(_ value: UInt64) -> String {
        let units: [(size: UInt64, suffix: String)] = [
            (1_000_000_000_000, "T"),
            (1_000_000_000, "B"),
            (1_000_000, "M"),
            (1_000, "K"),
        ]
        for unit in units where value >= unit.size {
            let tenths = value / (unit.size / 10)
            return tenths < 1_000
                ? "\(tenths / 10).\(tenths % 10)\(unit.suffix)"
                : "\(value / unit.size)\(unit.suffix)"
        }
        return "\(value)"
    }

    /// Two decimal places with a dollar sign, rounded half up, the whole part grouped in threes
    /// with a comma. The format is fixed, not the locale's: "$1,126.93".
    public static func costText(_ cost: Decimal) -> String {
        var value = cost
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 2, .plain)
        let parts = NSDecimalNumber(decimal: rounded).stringValue
            .split(separator: ".", omittingEmptySubsequences: false)
        let fraction = parts.count > 1 ? String(parts[1]) : ""
        return "$\(groupedInThrees(String(parts[0]))).\(fraction.padding(toLength: 2, withPad: "0", startingAt: 0))"
    }

    /// Commas between groups of three digits, counted from the right. A leading minus stays put.
    private static func groupedInThrees(_ digits: String) -> String {
        let sign = digits.hasPrefix("-") ? "-" : ""
        let body = Array(digits.dropFirst(sign.count))
        var grouped = ""
        for (offset, character) in body.enumerated() {
            if offset > 0, (body.count - offset) % 3 == 0 { grouped.append(",") }
            grouped.append(character)
        }
        return sign + grouped
    }

    /// Thresholds apply to the whole percent shown, so the colour never disagrees with it.
    public static func remainingLevel(percent: Int) -> WidgetRemainingLevel {
        if percent < 10 { return .critical }
        if percent < 20 { return .low }
        return .normal
    }


    // MARK: Columns and footer

    public static func providerTitle(_ provider: WidgetProvider) -> String {
        switch provider {
        case .claude: "Claude"
        case .codex: "Codex"
        case .cursor: "Grok"
        case .gemini: "Gemini"
        }
    }

    public static func quotaStatus(_ row: WidgetQuotaRow?, now: Date) -> WidgetQuotaStatus {
        guard let row,
              let headline = row.headline,
              headline.remainingPercent.isFinite,
              let checkedAt = row.lastSuccessfulAt else {
            return .unavailable
        }
        let state = freshness(row, now: now)
        guard state != .unavailable else { return .unavailable }
        // Before the reset check: after a passed reset this reading still cannot update.
        if row.staleReason == .planUsageUnavailable {
            return .planUsageUnavailable(headline, lastCheckedAt: checkedAt)
        }
        if let reset = headline.resetsAt, reset <= now {
            return .awaitingFreshReading(headline)
        }
        return state == .fresh ? .fresh(headline) : .stale(headline, lastCheckedAt: checkedAt)
    }

    public static func quotaColumn(
        for provider: WidgetProvider,
        in projection: WidgetProjection?,
        now: Date,
        calendar: Calendar,
        locale: Locale
    ) -> WidgetQuotaColumn {
        let title = providerTitle(provider)
        let row = projection?.quotaRows.first { $0.provider == provider }
        let headline: WidgetQuotaHeadline
        let detail: String
        let spokenDetail: String
        var compactDetail: String?
        var isDimmed = false
        var showsLevel = true
        switch quotaStatus(row, now: now) {
        case .unavailable:
            return unavailableColumn(title: title)
        case .fresh(let value):
            headline = value
            let window = value.id.categoryLabel
            if let reset = value.resetsAt, let countdown = countdown(until: reset, now: now) {
                detail = "\(window) · resets in \(countdown.text)"
                spokenDetail = "\(window.lowercased()), resets in \(countdown.spokenText)"
            } else {
                detail = window
                spokenDetail = window.lowercased()
            }
        case .stale(let value, let checkedAt):
            headline = value
            let time = lastCheckedTime(checkedAt, now: now, calendar: calendar, locale: locale)
            isDimmed = true
            detail = "Last known · \(time)"
            spokenDetail = "last known, checked \(time)"
        case .planUsageUnavailable(let value, let checkedAt):
            headline = value
            isDimmed = true
            showsLevel = false
            let time = lastCheckedTime(checkedAt, now: now, calendar: calendar, locale: locale)
            detail = "Sign in to Claude Code · \(time)"
            compactDetail = "Sign in to Claude Code"
            spokenDetail = "not updating, sign in to Claude Code, last checked \(time)"
        case .awaitingFreshReading(let value):
            headline = value
            isDimmed = true
            showsLevel = false
            detail = "Awaiting fresh reading"
            spokenDetail = "awaiting fresh reading"
        }
        // `quotaStatus` has already refused a value that is not finite; never show zero if that changes.
        guard let percent = wholePercent(headline.remainingPercent) else {
            return unavailableColumn(title: title)
        }
        // Reached only when the column shows a figure, so Fable never sits beside a dash.
        // The row type already refuses Fable on Codex; the check keeps that true here too.
        let fable = provider == .claude ? fableReadout(row?.fable, now: now) : nil
        let level = remainingLevel(percent: percent)
        let spokenLevel: String
        switch (showsLevel, level) {
        case (true, .low): spokenLevel = ", low"
        case (true, .critical): spokenLevel = ", critical"
        default: spokenLevel = ""
        }
        return WidgetQuotaColumn(
            title: title,
            figure: "\(percent)%",
            fraction: min(max(headline.remainingPercent, 0), 100) / 100,
            level: level,
            isDimmed: isDimmed,
            showsLevel: showsLevel,
            detail: detail,
            compactDetail: compactDetail,
            fable: fable?.text,
            accessibilityLabel: "\(title), \(percent) percent remaining\(spokenLevel), \(spokenDetail)"
                + (fable.map { ", \($0.spoken)" } ?? "")
        )
    }

    /// The widget's empty state, or `nil` when it has something to show. Empty means no
    /// projection, or both quota columns unavailable and no usage footer. One unavailable
    /// column beside a live one, or a footer with usage, keeps the normal layout.
    public static func emptyState(_ projection: WidgetProjection?, now: Date) -> WidgetEmptyState? {
        let title = "Nothing to show yet"
        let message = "Open Needlbar to check your AI quota."
        let state = WidgetEmptyState(
            title: title,
            message: message,
            accessibilityLabel: "Needlbar. \(title). \(message)"
        )
        guard let projection else { return state }
        func isUnavailable(_ provider: WidgetProvider) -> Bool {
            let row = projection.quotaRows.first { $0.provider == provider }
            if case .unavailable = quotaStatus(row, now: now) { return true }
            return false
        }
        guard isUnavailable(.claude), isUnavailable(.codex),
              todayFooter(projection, now: now) == nil else { return nil }
        return state
    }

    /// The Fable text and its spoken form. They depend only on Fable's own value and reset;
    /// the column's caption carries freshness. `nil` when there is no value to show.
    private static func fableReadout(
        _ reading: WidgetFableReading?,
        now: Date
    ) -> (text: WidgetFableText, spoken: String)? {
        // Validation has already refused a value that is not finite; never show zero if that changes.
        guard let reading, let percent = wholePercent(reading.remainingPercent) else { return nil }
        if let reset = reading.resetsAt, reset <= now {
            return (WidgetFableText(text: "Fable —", level: nil), "Fable awaiting fresh reading")
        }
        return (
            WidgetFableText(text: "Fable \(percent)%", level: remainingLevel(percent: percent)),
            "Fable \(percent) percent remaining"
        )
    }

    private static func unavailableColumn(title: String) -> WidgetQuotaColumn {
        WidgetQuotaColumn(
            title: title,
            figure: "—",
            fraction: nil,
            level: nil,
            isDimmed: false,
            detail: "Quota unavailable",
            accessibilityLabel: "\(title), quota unavailable"
        )
    }

    /// The whole percent to show, clamped to 0 through 100. `nil` for a value that is not finite.
    static func wholePercent(_ value: Double) -> Int? {
        guard value.isFinite else { return nil }
        return Int(min(max(value, 0), 100).rounded())
    }

    /// The time only when it is the same day as `now`, otherwise the short date and time.
    public static func lastCheckedTime(_ checkedAt: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateStyle = calendar.isDate(checkedAt, inSameDayAs: now) ? .none : .short
        formatter.timeStyle = .short
        return formatter.string(from: checkedAt)
    }

    /// Sums the providers whose today total is current. `nil` hides the footer.
    /// The three version 1 rows decide whether the footer shows at all. An additional row
    /// that cannot be added is left out and never hides the footer.
    public static func todayFooter(_ projection: WidgetProjection?, now: Date) -> WidgetTodayFooter? {
        guard let projection else { return nil }
        var tokens: UInt64 = 0
        var cost = Decimal.zero
        var contributors = 0
        for row in projection.usageRows where todayIsCurrent(row, now: now) {
            guard let rowTokens = row.todayTokens, let rowCost = row.todayCostUSD else { continue }
            let (next, overflow) = tokens.addingReportingOverflow(rowTokens)
            guard !overflow else { return nil }
            var left = cost
            var right = rowCost
            var sum = Decimal()
            guard NSDecimalAdd(&sum, &left, &right, .plain) == .noError else { return nil }
            tokens = next
            cost = sum
            contributors += 1
        }
        let additional: [WidgetUsageRow] = projection.additionalUsageRows ?? []
        for row in additional where todayIsCurrent(row, now: now) {
            guard let rowTokens = row.todayTokens, let rowCost = row.todayCostUSD else { continue }
            let (next, overflow) = tokens.addingReportingOverflow(rowTokens)
            if overflow { continue }
            var left = cost
            var right = rowCost
            var sum = Decimal()
            if NSDecimalAdd(&sum, &left, &right, .plain) != .noError { continue }
            tokens = next
            cost = sum
            contributors += 1
        }
        guard contributors > 0 else { return nil }
        return WidgetTodayFooter(tokens: "Today \(compactTokens(tokens)) tokens", cost: costText(cost))
    }

    // MARK: Reloads

    /// The next moment a fresh column's countdown text changes, or `nil` within the last
    /// hour, where the reset itself is the next change. Equals `now` when `now` sits exactly
    /// on a step; `nextDeadline` then waits `minimumReloadInterval`.
    public static func nextCountdownChange(until reset: Date, now: Date) -> Date? {
        switch countdown(until: reset, now: now) {
        case .days(let days):
            return reset.addingTimeInterval(-Double(days) * secondsPerDay)
        case .hours(let hours):
            return reset.addingTimeInterval(-Double(hours) * secondsPerHour)
        case .underOneHour, nil:
            return nil
        }
    }

    /// The earliest of a freshness boundary, a reset, local midnight and a fresh column's
    /// next countdown step, but never sooner than `minimumReloadInterval` after `now`.
    /// Fable's reset counts as a reset, so its text turns to a dash when it passes; Fable
    /// shows no countdown, so it adds no countdown step.
    public static func nextDeadline(
        after now: Date,
        projection: WidgetProjection,
        calendar: Calendar
    ) -> Date {
        let stale = projection.quotaRows.compactMap { row in
            row.lastSuccessfulAt?.addingTimeInterval(quotaHorizon(for: row.provider))
        } + projection.usageRows.compactMap { $0.lastSuccessfulAt?.addingTimeInterval(freshnessHorizon) }
        let reset = projection.quotaRows.compactMap(\.headline?.resetsAt)
            + projection.quotaRows.compactMap(\.fable?.resetsAt)
        let midnight = calendar.nextDate(
            after: now,
            matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        )!
        let countdownSteps = projection.quotaRows.compactMap { row -> Date? in
            guard case .fresh(let headline) = quotaStatus(row, now: now),
                  let reset = headline.resetsAt else { return nil }
            return nextCountdownChange(until: reset, now: now)
        }
        let earliest = ((stale + reset + [midnight]).filter { $0 > now } + countdownSteps).min()!
        return max(earliest, now.addingTimeInterval(minimumReloadInterval))
    }
}
