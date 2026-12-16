import AppKit
import Testing
@testable import NeedlbarApp

/// The panel's window and surface (spec 2026-12-15 P1): a real window shadow that follows rounded
/// corners, and one tint over one material. Nothing here puts a window on screen.
@Suite(.serialized, .mainActorHangGuard)
@MainActor
struct MenuPanelChromeTests {
    @Test func theWindowHasAShadowAndKeepsItsPanelBehaviour() {
        let window = AppKitMenuPanelWindow()
        #expect(window.hasShadow)
        #expect(window.allowsToolTipsWhenApplicationIsInactive)
        #expect(!window.isOpaque)
        #expect(window.backgroundColor == .clear)
        #expect(window.styleMask.contains(.nonactivatingPanel))
        #expect(window.canBecomeKey)
        #expect(!window.becomesKeyOnlyIfNeeded)
        #expect(window.level == .popUpMenu)
    }

    @Test func theContentViewIsAPopoverMaterialWithARoundedMask() throws {
        let controller = MenuPanelContentViewController(contentViewController: NSViewController())
        let effect = try #require(controller.view as? NSVisualEffectView)
        #expect(effect.material == .popover)
        let mask = try #require(effect.maskImage)
        #expect(mask.size == NSSize(width: 37, height: 37))
        #expect(mask.capInsets.top == 18 && mask.capInsets.left == 18)
        #expect(mask.capInsets.bottom == 18 && mask.capInsets.right == 18)
        #expect(mask.resizingMode == .stretch)
        let layer = try #require(effect.layer)
        #expect(layer.cornerRadius == 18)
        #expect(effect.subviews.count == 1)
    }

    @Test func theMaskIsTransparentAtTheCornerAndOpaqueAtTheCentre() throws {
        let representation = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 37, pixelsHigh: 37, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        representation.size = NSSize(width: 37, height: 37)
        let context = try #require(NSGraphicsContext(bitmapImageRep: representation))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        MenuPanelChrome.maskImage().draw(in: NSRect(x: 0, y: 0, width: 37, height: 37))
        NSGraphicsContext.restoreGraphicsState()
        #expect(try #require(representation.colorAt(x: 0, y: 0)).alphaComponent == 0)
        #expect(try #require(representation.colorAt(x: 18, y: 18)).alphaComponent == 1)
    }

    /// AppKit may draw the mask on any thread; the handler must not trap on main-actor isolation.
    @Test func theMaskDrawsFromABackgroundQueue() async {
        final class ImageBox: @unchecked Sendable {
            let image: NSImage
            init(_ image: NSImage) { self.image = image }
        }
        let box = ImageBox(MenuPanelChrome.maskImage())
        let drawn: Bool = await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                var rect = NSRect(x: 0, y: 0, width: 37, height: 37)
                continuation.resume(returning: box.image.cgImage(forProposedRect: &rect, context: nil, hints: nil) != nil)
            }
        }
        #expect(drawn)
    }

    // MARK: - The tint

    /// The material under the tint, as measured on macOS 27.2.1 over a white and a black backdrop
    /// (spec P1 table), and the tints the window colour takes in each appearance.
    private static let lightMaterial = StatusPalette.RGB(0xA5, 0xA5, 0xA6)
    private static let darkMaterial = StatusPalette.RGB(0x8A, 0x8B, 0x8B)

    private static func composite(_ tint: StatusPalette.RGB, over material: StatusPalette.RGB) -> StatusPalette.RGB {
        func channel(_ top: Int, _ bottom: Int) -> Int {
            Int((DashboardSurfaceTint.opacity * Double(top) + (1 - DashboardSurfaceTint.opacity) * Double(bottom)).rounded())
        }
        return .init(
            channel(tint.red, material.red), channel(tint.green, material.green), channel(tint.blue, material.blue))
    }

    @Test func theTintKeepsStatusTextReadableOnTheWorstBackdrops() {
        let light = [StatusPalette.RGB(0xFF, 0xFF, 0xFF), .init(0xEC, 0xEC, 0xEC)]
        let dark = [StatusPalette.RGB(0x2F, 0x2F, 0x2F), .init(0x32, 0x32, 0x32)]
        for tone in [StatusTone.warning, .error] {
            for tint in light {
                let ratio = StatusStyleTests.contrast(
                    StatusPalette.rgb(tone, dark: false), Self.composite(tint, over: Self.lightMaterial))
                #expect(ratio >= 4.5, "\(tone) light over \(tint) is \(ratio)")
            }
            for tint in dark {
                let ratio = StatusStyleTests.contrast(
                    StatusPalette.rgb(tone, dark: true), Self.composite(tint, over: Self.darkMaterial))
                #expect(ratio >= 4.5, "\(tone) dark over \(tint) is \(ratio)")
            }
        }
    }

    @Test func theTintOpacityIsTheMeasuredValue() {
        #expect(DashboardSurfaceTint.opacity == 0.85)
    }
}
