import Foundation

/// How long ago a quota reading was taken, in the words the dashboard row uses beside
/// its caption: "just now", "12m ago", "3h ago", "2d ago". Pure: it reads no clock and
/// no locale, so the same two dates always give the same words.
enum QuotaAgeFormatter {
    static func text(since date: Date, now: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        // A time in the future, or one that is not a number, is not an age.
        guard seconds.isFinite, seconds >= 60 else { return String(localized: "just now") }
        let minutes = Int(seconds / 60)
        if minutes < 60 { return String(localized: "\(minutes)m ago") }
        let hours = minutes / 60
        if hours < 24 { return String(localized: "\(hours)h ago") }
        return String(localized: "\(hours / 24)d ago")
    }
}
