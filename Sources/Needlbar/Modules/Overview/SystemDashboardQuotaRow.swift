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

/// The one status mark of a row, after its name. A sign-in or an error wins, then Critical, then
/// Low, then a stale usage stream: a red or orange bar must never stand beside a word that does
/// not explain it.
public enum RowMark: Equatable, Sendable {
    case status(String)
    case level(WidgetRemainingLevel)
}

/// The words of a row's status: the compact phrase, and whether it is a sign-in or an error (which
/// beat a level) rather than only stale.
struct RowStatus: Equatable, Sendable {
    let text: String
    let needsAction: Bool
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
        /// The figure's text for a quota row.
        var quotaValue: String
        /// A plain row's figure.
        var plainValue: String
        var plainCaption: String
        var compactCaptionLabel: String
        var status: RowStatus?
        /// The quota stream needs a sign-in or failed: a Codex row without a reading says why
        /// through its mark and has no caption line.
        var quotaStreamBlocked: Bool
        var checkInFlight: Bool
        var checkNowOnRow: Bool
        var now: Date
    }

    static func make(_ input: Input) -> Result {
        var result = Result()
        let reading = input.figure.reading

        var level: WidgetRemainingLevel?
        if input.isQuotaRow, let reading {
            let planUsageUnavailable = input.snapshot?.claudeQuotaFailureReason == .planUsageUnavailable
            if !input.isLastKnown, !planUsageUnavailable {
                level = WidgetPresentation.remainingLevel(percent: Int(reading.remainingPercent.rounded()))
            }
        }
        let levelMark: RowMark? = level.flatMap { $0 == .normal ? nil : RowMark.level($0) }
        if let status = input.status, status.needsAction {
            result.mark = .status(status.text)
        } else if let levelMark {
            result.mark = levelMark
        } else if let status = input.status {
            result.mark = .status(status.text)
        }

        if input.isQuotaRow {
            result.figure = QuotaRowFigure(
                text: input.quotaValue,
                fraction: reading.map { max(0, min(1, $0.remainingPercent / 100)) },
                level: level,
                isDimmed: input.isLastKnown && reading != nil)
        }

        var caption = Caption()
        if input.isQuotaRow {
            caption = Self.quotaCaption(input)
            result.caption = caption.visible
            result.captionWithoutChecked = caption.withoutChecked
            if caption.hasAge {
                result.captionHelp = input.texts.lastCheckedText.map { "\(input.texts.observationLabel) \($0)" }
            }
        } else {
            caption = Caption(plain: input.plainCaption)
            result.caption = input.plainCaption
            result.captionWithoutChecked = input.plainCaption
        }

        result.showsCheckingIndicator = input.isQuotaRow && input.provider == .claude
            && input.checkInFlight && !input.checkNowOnRow
        if input.isQuotaRow, input.provider == .claude {
            result.detailWindows = detailWindows(
                snapshot: input.snapshot, figure: input.figure, now: input.now)
        }
        result.accessibilitySummary = summary(input, figure: result.figure, level: level, caption: caption,
                                              showsChecking: result.showsCheckingIndicator)
        return result
    }

    // MARK: Caption

    /// The caption as pieces, once for the eye and once for the ear.
    private struct Caption {
        /// "Last known" leads the pieces (so VoiceOver can put the figure after it).
        var leadsWithLastKnown = false
        var visibleLead: [String] = []
        var spokenLead: [String] = []
        /// "12m ago" and "12 minutes ago"; nil when the reading's time is unknown or not shown.
        var age: (visible: String, spoken: String)?
        /// The complete caption when it is not built from pieces (a reason, "Not checked yet").
        var whole: String?

        init() {}

        init(plain text: String) { whole = text }

        var visible: String {
            if let whole { return whole }
            var pieces = visibleLead
            if let age { pieces.append(String(localized: "checked \(age.visible)")) }
            return pieces.joined(separator: " · ")
        }

        var withoutChecked: String {
            if let whole { return whole }
            var pieces = visibleLead
            if let age { pieces.append(age.visible) }
            return pieces.joined(separator: " · ")
        }

        /// The spoken pieces after any leading "Last known", which VoiceOver says before the figure.
        var spokenPieces: [String] {
            if let whole { return whole.isEmpty ? [] : [whole] }
            var pieces = spokenLead
            if let age { pieces.append(String(localized: "checked \(age.spoken)")) }
            return pieces
        }

        var hasAge: Bool { age != nil }
    }

    private static func quotaCaption(_ input: Input) -> Caption {
        let isClaude = input.provider == .claude
        guard let reading = input.figure.reading else {
            // No figure. Claude's caption is its reason or state. Codex says it is awaiting a
            // fresh reading, says nothing when a sign-in or an error already has its mark, and
            // otherwise says there is no reading.
            if isClaude { return Caption(plain: input.compactCaptionLabel) }
            if input.texts.awaitingText != nil { return Caption(plain: String(localized: "Awaiting fresh reading")) }
            if input.quotaStreamBlocked { return Caption(plain: "") }
            return Caption(plain: String(localized: "No current reading"))
        }
        var caption = Caption()
        if input.isLastKnown {
            caption.leadsWithLastKnown = true
            caption.visibleLead = [String(localized: "Last known")]
            caption.spokenLead = [String(localized: "Last known")]
        } else {
            if let name = QuotaWindowTitles.title(for: reading.windowID, provider: input.provider) {
                caption.visibleLead.append(name)
                caption.spokenLead.append(name)
            }
            if let reset = reading.resetsAt, let countdown = WidgetPresentation.countdown(until: reset, now: input.now) {
                caption.visibleLead.append(String(localized: "resets in \(countdown.text)"))
                caption.spokenLead.append(String(localized: "resets in \(countdown.spokenText)"))
            }
        }
        // Claude names its age on every reading; another provider only on one that is not current.
        if input.provider == .claude || input.isLastKnown, let checkedAt = input.texts.readingCheckedAt {
            caption.age = (
                QuotaAgeFormatter.text(since: checkedAt, now: input.now),
                QuotaAgeFormatter.spokenText(since: checkedAt, now: input.now))
        }
        return caption
    }

    // MARK: VoiceOver

    /// The pieces VoiceOver says for the row's one summary element, joined with ", ". A level
    /// (low or critical) is always spoken when the bar has it, then the status, whichever of the
    /// two the mark shows.
    private static func summary(
        _ input: Input, figure: QuotaRowFigure?, level: WidgetRemainingLevel?, caption: Caption,
        showsChecking: Bool
    ) -> String {
        var pieces: [String] = []
        if let figure {
            if figure.fraction != nil {
                let percent = figure.text.replacingOccurrences(of: "%", with: "")
                let remaining = String(localized: "\(percent) percent remaining")
                if figure.isDimmed, caption.leadsWithLastKnown {
                    // "Last known, 72 percent remaining, checked 2 hours ago"
                    var spoken = caption.spokenPieces
                    pieces.append(spoken.removeFirst())
                    pieces.append(remaining)
                    pieces += spoken
                } else {
                    pieces.append(remaining)
                    pieces += caption.spokenPieces
                }
            } else {
                pieces += caption.spokenPieces
            }
        } else {
            let spoken = caption.spokenPieces
            // A dash the caption explains ("Quota is in Grok Spending") is not read out.
            if !(input.plainValue == "—" && !spoken.isEmpty) { pieces.append(input.plainValue) }
            pieces += spoken
        }
        switch level {
        case .low: pieces.append(String(localized: "low"))
        case .critical: pieces.append(String(localized: "critical"))
        case .normal, nil: break
        }
        if let status = input.status { pieces.append(status.text) }
        if showsChecking { pieces.append(String(localized: "checking")) }
        return pieces.joined(separator: ", ")
    }

    // MARK: Claude's windows under Quota details

    private static func detailWindows(
        snapshot: ProviderSnapshot?, figure: ProviderQuotaFigure, now: Date
    ) -> [QuotaWindowLine] {
        guard let snapshot else { return [] }
        let selected = ClaudeQuotaPresentationSelector.select(snapshot: snapshot, now: now)
        let shown = figure.reading?.windowID
        let superseded = Dictionary(
            figure.supersededByReset.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
        var lines: [QuotaWindowLine] = []
        let main: [(id: String, title: String, window: DisplayedClaudeWindow?)] = [
            ("claude.session", "Session", selected.fiveHour),
            ("claude.weekly", "Weekly", selected.sevenDay),
        ]
        for entry in main where entry.id != shown {
            if let reading = superseded[entry.id] {
                lines.append(awaiting(id: entry.id, title: entry.title, resetsAt: reading.resetsAt))
            } else if let window = entry.window {
                lines.append(line(id: entry.id, title: entry.title, window: window, now: now))
            }
        }
        if let fable = selected.fable {
            // The same rule as for the other windows: a reset makes a reading wrong only when it
            // was taken before the reset.
            if ProviderQuotaFigureSelector.isSupersededByReset(
                resetsAt: fable.resetsAt, checkedAt: fable.observedAt, now: now) {
                lines.append(awaiting(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", resetsAt: fable.resetsAt))
            } else {
                lines.append(line(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", window: fable, now: now))
            }
        }
        return lines
    }

    private static func awaiting(id: String, title: String, resetsAt: Date?) -> QuotaWindowLine {
        QuotaWindowLine(
            id: id, title: title, value: "—", note: String(localized: "Awaiting fresh reading"),
            help: absoluteReset(resetsAt), accessibilityValue: String(localized: "Awaiting fresh reading"))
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
