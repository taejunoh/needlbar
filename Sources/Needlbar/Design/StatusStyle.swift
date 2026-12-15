import AppKit
import NeedlbarWidgetSupport
import SwiftUI

/// What a status line means. Error is a user action that failed ("Couldn't open...", a
/// sign-in failure); everything else that needs attention is a warning.
public enum StatusTone: Equatable, Sendable {
    case warning
    case error

    var symbolName: String {
        switch self {
        case .warning: "exclamationmark.triangle.fill"
        case .error: "xmark.octagon.fill"
        }
    }
}

extension StatusTone {
    /// A user action failed: "Couldn't open ...", a sign-in failure.
    static let actionFailed: StatusTone = .error
    /// Everything else that needs attention: stale, sign in, a failed check, memory pressure.
    static let needsAttention: StatusTone = .warning

    /// The tone for the RAM pressure word: nothing for "normal" or an unknown word, and
    /// a warning for both "warning" and "critical", since no user action failed.
    static func memoryPressure(_ pressure: String?) -> StatusTone? {
        switch pressure {
        case "warning", "critical": .needsAttention
        default: nil
        }
    }
}

/// Fixed sRGB status text colours. System orange and red fail contrast on the light panel
/// and system red fails on dark, and the system backgrounds differ by macOS version, so
/// these do not follow the system colours. The literals live in `WidgetStatusPalette` so the
/// widget, which cannot link this module, uses the same values.
enum StatusPalette {
    typealias RGB = WidgetStatusRGB

    static func rgb(_ tone: StatusTone, dark: Bool) -> RGB {
        switch tone {
        case .warning: WidgetStatusPalette.warning(dark: dark)
        case .error: WidgetStatusPalette.error(dark: dark)
        }
    }

    static func nsColor(_ tone: StatusTone) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let rgb = rgb(tone, dark: isDark)
            return NSColor(
                srgbRed: CGFloat(rgb.red) / 255,
                green: CGFloat(rgb.green) / 255,
                blue: CGFloat(rgb.blue) / 255,
                alpha: 1)
        }
    }
}

extension Color {
    /// The adaptive text colour for a status line.
    static func statusText(_ tone: StatusTone) -> Color {
        Color(nsColor: StatusPalette.nsColor(tone))
    }
}

/// A status line: a symbol and the text, in the tone's colour. It takes its font from the
/// environment so each place keeps its size. One symbol per line. The symbol is hidden from
/// accessibility and the row combines into one element, so the accessible text is exactly
/// the words on every macOS version, without an explicit label that some versions read twice.
struct StatusText: View {
    let text: String
    let tone: StatusTone
    let showsSymbol: Bool

    init(_ text: String, tone: StatusTone, showsSymbol: Bool = true) {
        self.text = text
        self.tone = tone
        self.showsSymbol = showsSymbol
    }

    @ViewBuilder
    var body: some View {
        if showsSymbol {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Image(systemName: tone.symbolName)
                    .accessibilityHidden(true)
                Text(verbatim: text)
            }
            .foregroundStyle(Color.statusText(tone))
            .accessibilityElement(children: .combine)
        } else {
            Text(verbatim: text)
                .foregroundStyle(Color.statusText(tone))
        }
    }
}
