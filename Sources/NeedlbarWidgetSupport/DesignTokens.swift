import Foundation

/// The design values of the dashboard and Settings redesign (spec 2026-12-15, section 2), as
/// plain numbers with no UI framework. They live in this folder because the widget extension
/// is compiled from it and cannot link the app; the app's `DesignStyle` turns them into
/// SwiftUI `Color` and `Font`.
public enum DesignTokens {
    // MARK: Type

    public enum Weight: Sendable {
        case regular
        case medium
        case semibold
    }

    /// A type role: point size, line height and weight. Tabular figures and the medium weight
    /// that system labels use are applied where the role is drawn (`DesignStyle`).
    public struct TypeRole: Equatable, Sendable {
        public let size: Double
        public let lineHeight: Double
        public let weight: Weight
    }

    /// Quota percent in a provider row. Tabular.
    public static let figure = TypeRole(size: 24, lineHeight: 28, weight: .semibold)
    /// System readouts and a plain row's figure. Tabular.
    public static let value = TypeRole(size: 17, lineHeight: 22, weight: .semibold)
    /// Provider name and header.
    public static let title = TypeRole(size: 13, lineHeight: 16, weight: .semibold)
    /// System labels (drawn medium) and Settings rows.
    public static let body = TypeRole(size: 13, lineHeight: 16, weight: .regular)
    /// Captions, legends, details, footer and panel buttons. Inline values are semibold and tabular.
    public static let label = TypeRole(size: 11, lineHeight: 14, weight: .regular)

    // MARK: Colour

    /// The one data colour: brand cobalt, fixed so the system accent cannot turn a bar into a
    /// warning. The same value under Increase Contrast.
    public static func data(dark: Bool) -> WidgetStatusRGB {
        dark ? WidgetStatusRGB(0x7C, 0x97, 0xFF) : WidgetStatusRGB(0x23, 0x47, 0xD9)
    }

    /// The panel's text buttons. Fixed like `data`, and lighter in dark so 11 pt text reaches 4.5:1
    /// on the panel (`data` reaches 4.25:1 there).
    public static func action(dark: Bool) -> WidgetStatusRGB {
        dark ? WidgetStatusRGB(0x9D, 0xB2, 0xFF) : WidgetStatusRGB(0x23, 0x47, 0xD9)
    }

    /// The second series only, drawn black in light and white in dark. It differs from `data` in
    /// form as well (a thinner line with no fill).
    public static func dataSecondaryOpacity(dark: Bool, increasedContrast: Bool) -> Double {
        if increasedContrast { return 0.60 }
        return dark ? 0.40 : 0.45
    }

    /// The empty part of a bar, black in light and white in dark. Increase Contrast raises it only
    /// in light: in dark a 20% white track drops the cobalt fill to 2.28:1 against it.
    public static func trackOpacity(dark: Bool, increasedContrast: Bool) -> Double {
        increasedContrast && !dark ? 0.20 : 0.10
    }

    /// The sparkline background, black in light and white in dark.
    public static func plotOpacity(increasedContrast: Bool) -> Double {
        increasedContrast ? 0.08 : 0.045
    }

    /// The opacity of a last-known figure and bar in the menu bar and the dashboard. The widget
    /// keeps its own 0.45.
    public static func lastKnownOpacity(increasedContrast: Bool) -> Double {
        increasedContrast ? 0.70 : 0.55
    }

    /// Hover and pressed backgrounds are the primary colour at these opacities.
    public static let hoverOpacity = 0.08
    public static let pressedOpacity = 0.14

    // MARK: Spacing, radii and sizes

    /// The panel's spacing steps. Settings uses `settings`.
    public enum Spacing {
        public static let hairline = 2.0
        public static let small = 4.0
        public static let medium = 8.0
        public static let large = 12.0
        public static let extraLarge = 16.0
        public static let settings = 20.0
        /// Vertical padding of a dashboard row.
        public static let rowVertical = 8.0
    }

    public enum Radius {
        /// Hover backgrounds and the sparkline plot. Bars are capsules.
        public static let small = 6.0
        public static let panel = 18.0
    }

    public enum Size {
        public static let bar = 6.0
        /// Sparkline series 1 and 2.
        public static let sparklinePrimaryLine = 1.5
        public static let sparklineSecondaryLine = 1.0
        /// Opacity of the area under series 1.
        public static let sparklineAreaOpacity = 0.12
        public static let hairline = 1.0
        public static let providerIcon = 18.0
        public static let headerGlyph = 16.0
        public static let minimumClickTargetHeight = 24.0
    }
}
