import Foundation
import NeedlbarCore
import NeedlbarWidgetSupport

// What an AI row draws (spec 2026-12-15, sections 1, 4.2 and 5): the figure and its bar, the
// caption, the one status mark, and Claude's window lines. All of it is words and numbers, built
// here so a test can read it without a view.

/// The figure and bar of a quota row.
public struct QuotaRowFigure: Equatable, Sendable {
    /// "72%" or "—".
    public let text: String
    /// The remaining fraction, 0 to 1. `nil` draws an empty track.
    public let fraction: Double?
    /// `nil`: no figure, a reset has passed, or Claude Code did not report plan usage.
    public let level: WidgetRemainingLevel?
    /// A last-known reading: the figure and the bar are drawn at the last-known opacity.
    public let isDimmed: Bool
}

/// One window under Quota details: "Weekly", "81%", "resets in 4d".
public struct QuotaWindowLine: Equatable, Sendable, Identifiable {
    /// The window's ID.
    public let id: String
    public let title: String
    public let value: String
    public let note: String
    /// The absolute reset time, for the tooltip.
    public let help: String?
    public let accessibilityValue: String
}

/// The one status mark of a row, after its name. A stream status ("Stale", "Sign-in required",
/// "Error") wins over Critical, which wins over Low.
public enum RowMark: Equatable, Sendable {
    case status(String)
    case level(WidgetRemainingLevel)
}

enum QuotaRowContent {
    struct Result {
        var figure: QuotaRowFigure?
        var caption = ""
        var captionWithoutChecked = ""
        var captionHelp: String?
        var mark: RowMark?
        var showsCheckingIndicator = false
        var detailWindows: [QuotaWindowLine] = []
        var accessibilitySummary = ""
    }

    struct Input {
        var provider: ProviderID
        var snapshot: ProviderSnapshot?
        var isQuotaRow: Bool
        var figure: ProviderQuotaFigure
        var texts: QuotaFigureTexts
        var isLastKnown: Bool
        /// The row's value for a plain row, "—" for a quota row without a reading.
        var plainValue: String
        var plainCaption: String
        var compactCaptionLabel: String
        var markStatus: String?
        var checkInFlight: Bool
        var checkNowOnRow: Bool
        var now: Date
    }

    static func make(_ input: Input) -> Result {
        var result = Result()
        let usesQuotaCaption = input.isQuotaRow
        let reading = input.figure.reading

        let mark: RowMark?
        var level: WidgetRemainingLevel?
        if input.isQuotaRow, let reading {
            let planUsageUnavailable = input.snapshot?.claudeQuotaFailureReason == .planUsageUnavailable
            if !input.isLastKnown, !planUsageUnavailable {
                level = WidgetPresentation.remainingLevel(percent: Int(reading.remainingPercent.rounded()))
            }
        }
        if let status = input.markStatus {
            mark = .status(status)
        } else if let level, level != .normal {
            mark = .level(level)
        } else {
            mark = nil
        }
        result.mark = mark

        if input.isQuotaRow {
            result.figure = QuotaRowFigure(
                text: input.texts.percent ?? "—",
                fraction: reading.map { max(0, min(1, $0.remainingPercent / 100)) },
                level: level,
                isDimmed: input.isLastKnown && reading != nil)
        }

        var spokenCaption = ""
        if usesQuotaCaption {
            let captions = Self.quotaCaption(input)
            result.caption = captions.visible
            result.captionWithoutChecked = captions.withoutChecked
            spokenCaption = captions.spoken
            if captions.hasAge {
                result.captionHelp = input.texts.lastCheckedText.map { "\(input.texts.observationLabel) \($0)" }
            }
        } else {
            result.caption = input.plainCaption
            result.captionWithoutChecked = input.plainCaption
            spokenCaption = input.plainCaption
        }

        result.showsCheckingIndicator = input.isQuotaRow && input.provider == .claude
            && input.checkInFlight && !input.checkNowOnRow
        if input.isQuotaRow, input.provider == .claude {
            result.detailWindows = detailWindows(snapshot: input.snapshot, figure: input.figure, now: input.now)
        }
        result.accessibilitySummary = summary(input, result: result, spokenCaption: spokenCaption)
        return result
    }

    // MARK: Caption

    private struct Caption {
        var visible = ""
        var withoutChecked = ""
        var spoken = ""
        var hasAge = false
    }

    private static func quotaCaption(_ input: Input) -> Caption {
        let isClaude = input.provider == .claude
        guard let reading = input.figure.reading else {
            // No figure: Claude's caption is its reason or state; Codex has no caption line
            // unless it is awaiting a fresh reading.
            if isClaude { return Caption(visible: input.compactCaptionLabel, withoutChecked: input.compactCaptionLabel, spoken: input.compactCaptionLabel) }
            if input.texts.awaitingText != nil {
                let text = String(localized: "Awaiting fresh reading")
                return Caption(visible: text, withoutChecked: text, spoken: text)
            }
            return Caption()
        }
        var visible: [String] = []
        var spoken: [String] = []
        if input.isLastKnown {
            visible.append(String(localized: "Last known"))
            spoken.append(String(localized: "Last known"))
        } else {
            if let name = QuotaWindowTitles.title(for: reading.windowID, provider: input.provider) {
                visible.append(name)
                spoken.append(name)
            }
            if let reset = reading.resetsAt, let countdown = WidgetPresentation.countdown(until: reset, now: input.now) {
                visible.append(String(localized: "resets in \(countdown.text)"))
                spoken.append(String(localized: "resets in \(countdown.spokenText)"))
            }
        }
        var caption = Caption()
        // Claude names its age on every reading; another provider only on one that is not current.
        let showsAge = input.provider == .claude || input.isLastKnown
        if showsAge, let checkedAt = input.texts.readingCheckedAt {
            let age = QuotaAgeFormatter.text(since: checkedAt, now: input.now)
            let spokenAge = QuotaAgeFormatter.spokenText(since: checkedAt, now: input.now)
            caption.visible = (visible + [String(localized: "checked \(age)")]).joined(separator: " · ")
            caption.withoutChecked = (visible + [age]).joined(separator: " · ")
            caption.spoken = (spoken + [String(localized: "checked \(spokenAge)")]).joined(separator: ", ")
            caption.hasAge = true
        } else {
            caption.visible = visible.joined(separator: " · ")
            caption.withoutChecked = caption.visible
            caption.spoken = spoken.joined(separator: ", ")
        }
        return caption
    }

    // MARK: VoiceOver

    private static func summary(_ input: Input, result: Result, spokenCaption: String) -> String {
        var parts: [String] = []
        if let figure = result.figure {
            if figure.fraction != nil {
                let percent = figure.text.replacingOccurrences(of: "%", with: "")
                let remaining = String(localized: "\(percent) percent remaining")
                let pieces = spokenCaption.components(separatedBy: ", ")
                if figure.isDimmed, pieces.first == String(localized: "Last known") {
                    // "Last known, 72 percent remaining, checked 2 hours ago"
                    parts = [pieces[0], remaining] + pieces.dropFirst()
                } else {
                    parts.append(remaining)
                    if !spokenCaption.isEmpty { parts.append(spokenCaption) }
                }
            } else if !spokenCaption.isEmpty {
                parts.append(spokenCaption)
            }
        } else {
            if !input.plainValue.isEmpty { parts.append(input.plainValue) }
            if !spokenCaption.isEmpty { parts.append(spokenCaption) }
        }
        switch result.mark {
        case .level(.low): parts.append(String(localized: "low"))
        case .level(.critical): parts.append(String(localized: "critical"))
        case let .status(text): parts.append(text)
        case .level(.normal), nil: break
        }
        if result.showsCheckingIndicator { parts.append(String(localized: "checking")) }
        return parts.joined(separator: ", ")
    }

    // MARK: Claude's windows under Quota details

    private static func detailWindows(
        snapshot: ProviderSnapshot?, figure: ProviderQuotaFigure, now: Date
    ) -> [QuotaWindowLine] {
        guard let snapshot else { return [] }
        let selected = ClaudeQuotaPresentationSelector.select(snapshot: snapshot, now: now)
        let shown = figure.reading?.windowID
        let superseded = Dictionary(figure.supersededByReset.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
        var lines: [QuotaWindowLine] = []
        let main: [(id: String, title: String, window: DisplayedClaudeWindow?)] = [
            ("claude.session", "Session", selected.fiveHour),
            ("claude.weekly", "Weekly", selected.sevenDay),
        ]
        for entry in main where entry.id != shown {
            if let reading = superseded[entry.id] {
                lines.append(QuotaWindowLine(
                    id: entry.id, title: entry.title, value: "—", note: String(localized: "Awaiting fresh reading"),
                    help: absoluteReset(reading.resetsAt), accessibilityValue: String(localized: "Awaiting fresh reading")))
            } else if let window = entry.window {
                lines.append(line(id: entry.id, title: entry.title, window: window, now: now))
            }
        }
        if let fable = selected.fable {
            lines.append(line(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", window: fable, now: now))
        }
        return lines
    }

    private static func line(id: String, title: String, window: DisplayedClaudeWindow, now: Date) -> QuotaWindowLine {
        let value = MetricFormatter.quotaRemaining(window.remainingPercent)
        let percent = value.replacingOccurrences(of: "%", with: "")
        let remaining = String(localized: "\(percent) percent remaining")
        let note: String
        let spokenNote: String
        if window.isLastKnown {
            note = String(localized: "Last known")
            spokenNote = String(localized: "last known")
        } else if let reset = window.resetsAt, let countdown = WidgetPresentation.countdown(until: reset, now: now) {
            note = String(localized: "resets in \(countdown.text)")
            spokenNote = String(localized: "resets in \(countdown.spokenText)")
        } else {
            note = ""
            spokenNote = ""
        }
        return QuotaWindowLine(
            id: id, title: title, value: value, note: note,
            help: absoluteReset(window.resetsAt),
            accessibilityValue: spokenNote.isEmpty ? remaining : "\(remaining), \(spokenNote)")
    }

    private static func absoluteReset(_ date: Date?) -> String? {
        guard let date, date.timeIntervalSince1970.isFinite else { return nil }
        let text = DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short)
        return String(localized: "Resets \(text)")
    }
}
