import AppKit
import NeedlbarWidgetSupport
import Testing

@testable import NeedlbarApp

@Suite struct StatusStyleTests {
    private static let tones: [StatusTone] = [.warning, .error]

    /// Panel backgrounds the status text can sit on. The first of each trio is the system
    /// colour on the current OS, the second the older system value, the third that value
    /// with about 6 percent wallpaper bleed.
    private static let lightBackgrounds: [(name: String, rgb: StatusPalette.RGB)] = [
        ("#FFFFFF", .init(255, 255, 255)),
        ("#ECECEC", .init(0xEC, 0xEC, 0xEC)),
        ("#DEDEDE", .init(0xDE, 0xDE, 0xDE)),
    ]
    private static let darkBackgrounds: [(name: String, rgb: StatusPalette.RGB)] = [
        ("#1E1E1E", .init(0x1E, 0x1E, 0x1E)),
        ("#323232", .init(0x32, 0x32, 0x32)),
        ("#3E3E3E", .init(0x3E, 0x3E, 0x3E)),
    ]

    private static func linear(_ channel: Int) -> Double {
        let value = Double(channel) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private static func luminance(_ rgb: StatusPalette.RGB) -> Double {
        0.2126 * linear(rgb.red) + 0.7152 * linear(rgb.green) + 0.0722 * linear(rgb.blue)
    }

    static func contrast(_ a: StatusPalette.RGB, _ b: StatusPalette.RGB) -> Double {
        let (hi, lo) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (hi + 0.05) / (lo + 0.05)
    }

    @Test func lightValuesReachFourPointFiveOnEveryLightBackground() {
        for tone in Self.tones {
            for background in Self.lightBackgrounds {
                let ratio = Self.contrast(StatusPalette.rgb(tone, dark: false), background.rgb)
                #expect(ratio >= 4.5, "\(tone) light on \(background.name) is \(ratio)")
            }
        }
    }

    @Test func darkValuesReachFourPointFiveOnEveryDarkBackground() {
        for tone in Self.tones {
            for background in Self.darkBackgrounds {
                let ratio = Self.contrast(StatusPalette.rgb(tone, dark: true), background.rgb)
                #expect(ratio >= 4.5, "\(tone) dark on \(background.name) is \(ratio)")
            }
        }
    }

    @Test func paletteLiteralsAreTheAgreedValues() {
        #expect(StatusPalette.rgb(.warning, dark: false) == .init(0x8F, 0x44, 0x00))
        #expect(StatusPalette.rgb(.warning, dark: true) == .init(0xFF, 0x9F, 0x0A))
        #expect(StatusPalette.rgb(.error, dark: false) == .init(0xA8, 0x23, 0x1C))
        #expect(StatusPalette.rgb(.error, dark: true) == .init(0xFF, 0x9A, 0x90))
    }

    @Test func widgetAndAppShareOnePaletteSource() {
        let pairs: [(StatusTone, WidgetRemainingLevel)] = [(.warning, .low), (.error, .critical)]
        for (tone, level) in pairs {
            #expect(StatusPalette.rgb(tone, dark: false) == WidgetStatusPalette.rgb(for: level, dark: false))
            #expect(StatusPalette.rgb(tone, dark: true) == WidgetStatusPalette.rgb(for: level, dark: true))
        }
        #expect(WidgetStatusPalette.rgb(for: .normal, dark: false) == nil)
        #expect(WidgetStatusPalette.rgb(for: .normal, dark: true) == nil)
    }

    @Test func dynamicColourResolvesDifferentlyInLightAndDark() throws {
        for tone in Self.tones {
            let colour = StatusPalette.nsColor(tone)
            let light = Self.resolved(colour, appearance: .aqua)
            let dark = Self.resolved(colour, appearance: .darkAqua)
            #expect(light == StatusPalette.rgb(tone, dark: false))
            #expect(dark == StatusPalette.rgb(tone, dark: true))
            #expect(light != dark)
        }
    }

    @Test func symbolsDifferByTone() {
        #expect(StatusTone.warning.symbolName == "exclamationmark.triangle.fill")
        #expect(StatusTone.error.symbolName == "xmark.octagon.fill")
    }

    private static func resolved(_ colour: NSColor, appearance name: NSAppearance.Name) -> StatusPalette.RGB? {
        guard let appearance = NSAppearance(named: name) else { return nil }
        var result: StatusPalette.RGB?
        appearance.performAsCurrentDrawingAppearance {
            guard let srgb = colour.usingColorSpace(.sRGB) else { return }
            func byte(_ value: CGFloat) -> Int { Int((value * 255).rounded()) }
            result = .init(byte(srgb.redComponent), byte(srgb.greenComponent), byte(srgb.blueComponent))
        }
        return result
    }

    // MARK: Which tone a line gets

    @Test func aFailedOpenIsAnErrorAndEveryOtherNeedForAttentionIsAWarning() {
        // Error is only for a user action that failed.
        #expect(StatusTone.actionFailed == .error)
        #expect(DashboardClaudeUsageLinkState.failureMessage.hasPrefix("Couldn't open"))
        #expect(DashboardAPIBillingLinkState.failureMessage.hasPrefix("Couldn't open"))
        // Stale, sign-in and failed-check captions are warnings.
        #expect(StatusTone.needsAttention == .warning)
    }

    @Test func memoryPressureIsAWarningNeverAnErrorBecauseNoActionFailed() {
        #expect(StatusTone.memoryPressure("normal") == nil)
        #expect(StatusTone.memoryPressure("warning") == .warning)
        #expect(StatusTone.memoryPressure("critical") == .warning)
        #expect(StatusTone.memoryPressure("unknown") == nil)
        #expect(StatusTone.memoryPressure(nil) == nil)
    }
}
