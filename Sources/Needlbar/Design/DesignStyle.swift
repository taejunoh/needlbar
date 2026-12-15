import AppKit
import NeedlbarWidgetSupport
import SwiftUI

/// SwiftUI `Color` and `Font` for the design tokens (spec 2026-12-15, section 2). The numbers
/// live in `DesignTokens`, which the widget compiles too; this file only turns them into
/// something SwiftUI draws.
///
/// Colours are dynamic `NSColor`s that follow the appearance and the system's Increase Contrast
/// setting, because a bare `Color` passed into a `Canvas` or a chart cannot read the SwiftUI
/// environment. They are fixed values, not the system accent, so an orange or red accent cannot
/// make a bar read as a warning.
enum DesignStyle {
    /// Whether the system's Increase Contrast setting is on. AppKit re-resolves a dynamic colour
    /// when the setting changes.
    static func systemIncreasedContrast() -> Bool {
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    }

    private static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    // MARK: Colour

    /// Brand cobalt. The one colour for data: quota bars, capacity bars, the first series.
    static let data = Color(nsColor: dataNSColor())
    /// The second series only, in the same chart as `data`.
    static let dataSecondary = Color(nsColor: dataSecondaryNSColor())
    /// The empty part of a bar.
    static let track = Color(nsColor: trackNSColor())
    /// The sparkline background.
    static let plot = Color(nsColor: plotNSColor())

    static func dataNSColor() -> NSColor {
        NSColor(name: nil) { appearance in
            let rgb = DesignTokens.data(dark: isDark(appearance))
            return NSColor(
                srgbRed: CGFloat(rgb.red) / 255, green: CGFloat(rgb.green) / 255, blue: CGFloat(rgb.blue) / 255,
                alpha: 1)
        }
    }

    /// Black in light and white in dark, at `opacity`. `increasedContrast` is read each time the
    /// colour resolves, so a test can set it and the app reads the system setting.
    private static func grey(
        increasedContrast: @escaping @Sendable () -> Bool,
        opacity: @escaping @Sendable (_ dark: Bool, _ increasedContrast: Bool) -> Double
    ) -> NSColor {
        NSColor(name: nil) { appearance in
            let dark = isDark(appearance)
            return NSColor(white: dark ? 1 : 0, alpha: CGFloat(opacity(dark, increasedContrast())))
        }
    }

    static func dataSecondaryNSColor(increasedContrast: @escaping @Sendable () -> Bool = systemIncreasedContrast) -> NSColor {
        grey(increasedContrast: increasedContrast) { dark, increased in
            DesignTokens.dataSecondaryOpacity(dark: dark, increasedContrast: increased)
        }
    }

    static func trackNSColor(increasedContrast: @escaping @Sendable () -> Bool = systemIncreasedContrast) -> NSColor {
        grey(increasedContrast: increasedContrast) { _, increased in
            DesignTokens.trackOpacity(increasedContrast: increased)
        }
    }

    static func plotNSColor(increasedContrast: @escaping @Sendable () -> Bool = systemIncreasedContrast) -> NSColor {
        grey(increasedContrast: increasedContrast) { _, increased in
            DesignTokens.plotOpacity(increasedContrast: increased)
        }
    }

    /// The opacity of a last-known figure and bar.
    static func lastKnownOpacity(_ contrast: ColorSchemeContrast) -> Double {
        DesignTokens.lastKnownOpacity(increasedContrast: contrast == .increased)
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
