import AppKit
import NeedlbarWidgetSupport
import SwiftUI

/// SwiftUI `Color`, `ShapeStyle` and `Font` for the design tokens (spec 2026-12-15, section 2). The
/// numbers live in `DesignTokens`, which the widget compiles too; this file only turns them into
/// something SwiftUI draws.
///
/// The greys (second series, track, plot) are `ShapeStyle`s that resolve from the environment's
/// `colorScheme` and `colorSchemeContrast`, so a view and a `Canvas` (through
/// `context.environment`) follow the setting in the same pass that SwiftUI uses for everything
/// else. Nothing here reads `NSWorkspace`. The colours are fixed values, not the system accent,
/// so an orange or red accent cannot make a bar read as a warning.
enum DesignStyle {
    // MARK: Colour

    /// Brand cobalt. The one colour for data: quota bars, capacity bars, the first series.
    static let data = Color(nsColor: dataNSColor())
    /// The panel's text buttons. The panel opens without activating the app, and there AppKit draws
    /// the system accent as grey, so the buttons would look like captions.
    static let action = Color(nsColor: dynamicNSColor { DesignTokens.action(dark: $0) })

    static func dataNSColor() -> NSColor { dynamicNSColor { DesignTokens.data(dark: $0) } }

    private static func dynamicNSColor(_ token: @escaping @Sendable (_ dark: Bool) -> WidgetStatusRGB) -> NSColor {
        NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let rgb = token(dark)
            return NSColor(
                srgbRed: CGFloat(rgb.red) / 255, green: CGFloat(rgb.green) / 255, blue: CGFloat(rgb.blue) / 255,
                alpha: 1)
        }
    }

    /// The empty part of a bar.
    static let track = Grey.track
    /// The sparkline background.
    static let plot = Grey.plot
    /// The second series only, in the same chart as `data`.
    static let dataSecondary = Grey.dataSecondary
    /// The strip behind the menu bar preview in Settings: black 6%, white 8% in dark.
    static let previewStrip = Grey.previewStrip

    /// A grey that is black in light and white in dark, at the token's opacity for the
    /// environment. A `ShapeStyle`, so it resolves where it is drawn.
    enum Grey: ShapeStyle, Equatable {
        case dataSecondary
        case track
        case plot
        case previewStrip

        func opacity(dark: Bool, increasedContrast: Bool) -> Double {
            switch self {
            case .dataSecondary: DesignTokens.dataSecondaryOpacity(dark: dark, increasedContrast: increasedContrast)
            case .track: DesignTokens.trackOpacity(dark: dark, increasedContrast: increasedContrast)
            case .plot: DesignTokens.plotOpacity(increasedContrast: increasedContrast)
            case .previewStrip: dark ? 0.08 : 0.06
            }
        }

        func color(in environment: EnvironmentValues) -> Color {
            let dark = environment.colorScheme == .dark
            let alpha = opacity(dark: dark, increasedContrast: environment.designIncreasedContrast)
            return Color(white: dark ? 1 : 0, opacity: alpha)
        }

        func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
            color(in: environment)
        }
    }

    /// The colour of a chart series. Used for the legend dot, the line and the fill, so they cannot
    /// disagree.
    enum Series: ShapeStyle, Equatable {
        case data
        case dataSecondary

        func color(in environment: EnvironmentValues) -> Color {
            switch self {
            case .data:
                let rgb = DesignTokens.data(dark: environment.colorScheme == .dark)
                return Color(.sRGB, red: Double(rgb.red) / 255, green: Double(rgb.green) / 255, blue: Double(rgb.blue) / 255)
            case .dataSecondary:
                return Grey.dataSecondary.color(in: environment)
            }
        }

        func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
            color(in: environment)
        }
    }

    /// The opacity of a last-known figure and bar.
    static func lastKnownOpacity(in environment: EnvironmentValues) -> Double {
        DesignTokens.lastKnownOpacity(increasedContrast: environment.designIncreasedContrast)
    }

    // MARK: Type

    private static func weight(_ weight: DesignTokens.Weight) -> Font.Weight {
        switch weight {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        }
    }

    /// Quota percent in a provider row: 24 pt, semibold, tabular.
    static let figure = Font.system(size: DesignTokens.figure.size, weight: weight(DesignTokens.figure.weight))
        .monospacedDigit()
    /// System readouts and a plain row's figure: 17 pt, semibold, tabular.
    static let value = Font.system(size: DesignTokens.value.size, weight: weight(DesignTokens.value.weight))
        .monospacedDigit()
    /// Provider name and header: 13 pt, semibold.
    static let title = Font.system(size: DesignTokens.title.size, weight: weight(DesignTokens.title.weight))
    /// Settings rows: 13 pt, regular.
    static let body = Font.system(size: DesignTokens.body.size, weight: weight(DesignTokens.body.weight))
    /// System labels: 13 pt, medium.
    static let bodyLabel = Font.system(size: DesignTokens.body.size, weight: .medium)
    /// Captions, legends, details, footer and panel buttons: 11 pt, regular.
    static let label = Font.system(size: DesignTokens.label.size, weight: weight(DesignTokens.label.weight))
    /// An inline value inside a caption or legend: 11 pt, semibold, tabular.
    static let labelValue = Font.system(size: DesignTokens.label.size, weight: .semibold).monospacedDigit()
}

// MARK: Environment

private struct DesignContrastOverrideKey: EnvironmentKey {
    static let defaultValue: ColorSchemeContrast? = nil
}

extension EnvironmentValues {
    /// A way to set the contrast that SwiftUI's own `colorSchemeContrast` does not offer: it is
    /// read-only, so a test or a preview cannot change it. The app never sets this; with `nil`
    /// the system setting decides.
    var designContrastOverride: ColorSchemeContrast? {
        get { self[DesignContrastOverrideKey.self] }
        set { self[DesignContrastOverrideKey.self] = newValue }
    }

    /// Whether Increase Contrast is on for the views below: the override if there is one,
    /// otherwise `colorSchemeContrast`.
    var designIncreasedContrast: Bool {
        (designContrastOverride ?? colorSchemeContrast) == .increased
    }
}
