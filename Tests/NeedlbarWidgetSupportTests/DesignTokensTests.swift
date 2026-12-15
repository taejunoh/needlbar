import Foundation
import Testing
@testable import NeedlbarWidgetSupport

/// The design values of spec 2026-12-15 section 2. The numbers are the contract: the app draws
/// from them and the widget compiles them, so a change here is a design change.
@Suite
struct DesignTokensTests {
    @Test
    func theTypeRolesAreTheSpecifiedSizesLinesAndWeights() {
        #expect(DesignTokens.figure == .init(size: 24, lineHeight: 28, weight: .semibold))
        #expect(DesignTokens.value == .init(size: 17, lineHeight: 22, weight: .semibold))
        #expect(DesignTokens.title == .init(size: 13, lineHeight: 16, weight: .semibold))
        #expect(DesignTokens.body == .init(size: 13, lineHeight: 16, weight: .regular))
        #expect(DesignTokens.label == .init(size: 11, lineHeight: 14, weight: .regular))
    }

    @Test
    func dataIsBrandCobaltInLightAndADarkVariant() {
        #expect(DesignTokens.data(dark: false) == WidgetStatusRGB(0x23, 0x47, 0xD9))
        #expect(DesignTokens.data(dark: true) == WidgetStatusRGB(0x7C, 0x97, 0xFF))
    }

    @Test
    func theOpacitiesFollowTheContrastColumn() {
        #expect(DesignTokens.dataSecondaryOpacity(dark: false, increasedContrast: false) == 0.45)
        #expect(DesignTokens.dataSecondaryOpacity(dark: true, increasedContrast: false) == 0.40)
        #expect(DesignTokens.dataSecondaryOpacity(dark: false, increasedContrast: true) == 0.60)
        #expect(DesignTokens.dataSecondaryOpacity(dark: true, increasedContrast: true) == 0.60)
        #expect(DesignTokens.trackOpacity(dark: false, increasedContrast: false) == 0.10)
        #expect(DesignTokens.trackOpacity(dark: true, increasedContrast: false) == 0.10)
        #expect(DesignTokens.trackOpacity(dark: false, increasedContrast: true) == 0.20)
        // A 20% white track would drop the cobalt bar to 2.28:1 against it, so dark keeps 10%.
        #expect(DesignTokens.trackOpacity(dark: true, increasedContrast: true) == 0.10)
        #expect(DesignTokens.plotOpacity(increasedContrast: false) == 0.045)
        #expect(DesignTokens.plotOpacity(increasedContrast: true) == 0.08)
        #expect(DesignTokens.lastKnownOpacity(increasedContrast: false) == 0.55)
        #expect(DesignTokens.lastKnownOpacity(increasedContrast: true) == 0.70)
        #expect(DesignTokens.hoverOpacity == 0.08)
        #expect(DesignTokens.pressedOpacity == 0.14)
    }

    @Test
    func theDarkTrackStillLeavesTheCobaltBarThreeToOne() {
        // The bar fill against the track it sits on, over the worst dark backdrop.
        func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
            func lin(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
            return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        }
        let backdrop = 0x39 / 255.0
        let fill = DesignTokens.data(dark: true)
        let opacity = DesignTokens.trackOpacity(dark: true, increasedContrast: true)
        let track = opacity + (1 - opacity) * backdrop
        let bar = luminance(Double(fill.red) / 255, Double(fill.green) / 255, Double(fill.blue) / 255)
        let ratio = (bar + 0.05) / (luminance(track, track, track) + 0.05)
        #expect(ratio >= 3, "bar against its dark track is \(ratio)")
        // The rejected 20% white track.
        let rejected = 0.20 + 0.80 * backdrop
        #expect((bar + 0.05) / (luminance(rejected, rejected, rejected) + 0.05) < 3)
    }

    @Test
    func increaseContrastNeverWeakensAnOpacity() {
        for dark in [false, true] {
            #expect(
                DesignTokens.dataSecondaryOpacity(dark: dark, increasedContrast: true)
                    > DesignTokens.dataSecondaryOpacity(dark: dark, increasedContrast: false))
        }
        #expect(
            DesignTokens.trackOpacity(dark: false, increasedContrast: true)
                > DesignTokens.trackOpacity(dark: false, increasedContrast: false))
        #expect(DesignTokens.plotOpacity(increasedContrast: true) > DesignTokens.plotOpacity(increasedContrast: false))
        #expect(DesignTokens.lastKnownOpacity(increasedContrast: true) > DesignTokens.lastKnownOpacity(increasedContrast: false))
    }

    @Test
    func spacingRadiiAndSizesAreTheSpecifiedConstants() {
        typealias Spacing = DesignTokens.Spacing
        #expect([Spacing.hairline, Spacing.small, Spacing.medium, Spacing.large, Spacing.extraLarge] == [2, 4, 8, 12, 16])
        #expect(Spacing.settings == 20)
        #expect(Spacing.rowVertical == 8)
        #expect(DesignTokens.Radius.small == 6)
        #expect(DesignTokens.Radius.panel == 18)
        #expect(DesignTokens.Size.bar == 6)
        #expect(DesignTokens.Size.sparklinePrimaryLine == 1.5)
        #expect(DesignTokens.Size.sparklineSecondaryLine == 1)
        #expect(DesignTokens.Size.sparklineAreaOpacity == 0.12)
        #expect(DesignTokens.Size.hairline == 1)
        #expect(DesignTokens.Size.providerIcon == 18)
        #expect(DesignTokens.Size.headerGlyph == 16)
        #expect(DesignTokens.Size.minimumClickTargetHeight == 24)
    }
}
