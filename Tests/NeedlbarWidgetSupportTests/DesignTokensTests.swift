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
        #expect(DesignTokens.trackOpacity(increasedContrast: false) == 0.10)
        #expect(DesignTokens.trackOpacity(increasedContrast: true) == 0.20)
        #expect(DesignTokens.plotOpacity(increasedContrast: false) == 0.045)
        #expect(DesignTokens.plotOpacity(increasedContrast: true) == 0.08)
        #expect(DesignTokens.lastKnownOpacity(increasedContrast: false) == 0.55)
        #expect(DesignTokens.lastKnownOpacity(increasedContrast: true) == 0.70)
        #expect(DesignTokens.hoverOpacity == 0.08)
        #expect(DesignTokens.pressedOpacity == 0.14)
    }

    @Test
    func increaseContrastNeverWeakensAnOpacity() {
        for dark in [false, true] {
            #expect(
                DesignTokens.dataSecondaryOpacity(dark: dark, increasedContrast: true)
                    > DesignTokens.dataSecondaryOpacity(dark: dark, increasedContrast: false))
        }
        #expect(DesignTokens.trackOpacity(increasedContrast: true) > DesignTokens.trackOpacity(increasedContrast: false))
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
