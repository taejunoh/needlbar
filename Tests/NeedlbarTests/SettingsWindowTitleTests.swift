import AppKit
import Foundation
import NeedlbarCore
import SwiftUI
import Testing
@testable import NeedlbarApp

// The window title. AppKit's own title is hidden, because it starts right after the window buttons
// and so straddles the sidebar's edge; the page draws its title over the page pane. The window is
// drawn offscreen, frame and all, and never shown.
@Suite("SettingsWindowTitle", .serialized, .mainActorHangGuard)
@MainActor
struct SettingsWindowTitleTests {
    private static let width = SettingsWindowMetrics.contentWidth
    /// Where the page pane starts: the sidebar and the 1 pt divider.
    private static let paneLeft = SettingsWindowMetrics.sidebarWidth + 1
    private static let paneWidth = SettingsWindowMetrics.contentWidth - paneLeft

    private func controller() throws -> (SettingsWindowController, cleanup: () -> Void) {
        let name = "SettingsWindowTitle.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        let controller = SettingsWindowController(
            configuration: ModuleConfiguration(defaults: defaults),
            actions: SettingsActions(),
            notificationPreferences: preferences,
            notificationService: QuotaNotificationService(store: ProviderSnapshotStore(), preferences: preferences),
            openCursorSpending: {},
            frameAutosaveName: nil,
            show: { _ in })
        return (controller, { defaults.removePersistentDomain(forName: name) })
    }

    // MARK: The window

    @Test func theWindowHidesItsOwnTitleAndStillCarriesThePageTitle() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        let window = try #require(controller.window)
        #expect(window.titleVisibility == .hidden)
        #expect(window.title == "Menu Bar & Dashboard")
        for page in SettingsStudioPage.sidebarPages {
            controller.selectedPage = page
            #expect(window.title == page.title, "\(page)")
            #expect(window.titleVisibility == .hidden, "\(page)")
        }
    }

    @Test func everyTitleFitsThePagePaneOnOneLine() {
        let font = NSFont.titleBarFont(ofSize: 0)
        let padding = 2 * SettingsWindowMetrics.padding
        for page in SettingsStudioPage.sidebarPages {
            let size = (page.title as NSString).size(withAttributes: [.font: font])
            #expect(size.width + padding <= 520, "\(page.title): \(size.width)")
        }
    }

    @Test func theTitleDimsWithTheWindowAndIsHiddenFromAccessibility() throws {
        #expect(SettingsTitleText.titleOpacity(isActive: false) < SettingsTitleText.titleOpacity(isActive: true))
        try AccessibilityHostedView(
            SettingsTitleText(title: "Menu Bar & Dashboard").frame(width: 519, height: 28), width: 519
        ) { hosted in
            #expect(hosted.items.isEmpty, "the window title already says it: \(hosted.items)")
        }
    }

    @Test func theStripTakesNoMouseEventsSoItStillDragsTheWindow() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        let window = try #require(controller.window)
        let content = try #require(window.contentView)
        window.setContentSize(NSSize(width: Self.width, height: SettingsWindowMetrics.defaultHeight))
        content.layoutSubtreeIfNeeded()
        let strip = try #require(content.subviews.compactMap { $0 as? SettingsTitleStripHostingView }.first)
        #expect(content.subviews.last === strip, "the strip is above the page")
        // A point over the page pane in the title bar: the strip would be hit if it took the event.
        let inTitleBar = strip.convert(NSPoint(x: Self.paneLeft + 60, y: strip.bounds.midY), to: content.superview)
        #expect(strip.hitTest(inTitleBar) == nil)
        #expect(strip.hitTest(strip.convert(NSPoint(x: 40, y: strip.bounds.midY), to: content.superview)) == nil)
        #expect(!strip.isAccessibilityElement())
        #expect(strip.frame.width == Self.width)
        #expect(abs(strip.frame.height - (window.frame.height - window.contentLayoutRect.height)) < 0.5,
                "the strip is as high as the title bar")
    }

    @Test func aDimmedTitleIsDrawnFainterThanAnActiveOne() throws {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            func strongest(_ state: ControlActiveState) throws -> Double {
                let bitmap = try SettingsRendering.bitmap(
                    SettingsTitleText(title: "Menu Bar & Dashboard")
                        .ignoresSafeArea()
                        .environment(\.controlActiveState, state),
                    size: NSSize(width: 300, height: 28), appearance: appearance)
                // The text sits on nothing, so its strength is how opaque its pixels are.
                var best = 0.0
                for y in 0..<28 { for x in 0..<300 {
                    if let c = bitmap.colorAt(x: x, y: y) { best = max(best, Double(c.alphaComponent)) }
                } }
                return best
            }
            let active = try strongest(.key), inactive = try strongest(.inactive)
            #expect(active > 0.8, "\(appearance.rawValue): \(active)")
            #expect(inactive < active - 0.2, "\(appearance.rawValue): active \(active), inactive \(inactive)")
        }
    }

    // MARK: The drawn window

    /// The whole window, title bar and buttons included, drawn offscreen.
    static func render(
        _ controller: SettingsWindowController, page: SettingsStudioPage, appearance: NSAppearance.Name,
        height: CGFloat = SettingsWindowMetrics.defaultHeight, scale: Int = 1, scrolled: Bool = false
    ) throws -> (bitmap: NSBitmapImageRep, geometry: Geometry) {
        _ = NSApplication.shared
        let window = try #require(controller.window)
        controller.selectedPage = page
        window.appearance = try #require(NSAppearance(named: appearance))
        window.setContentSize(NSSize(width: width, height: height))
        let content = try #require(window.contentView)
        let frameView = try #require(content.superview)
        func settle() {
            for _ in 0..<8 {
                window.display()
                content.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.015))
            }
        }
        settle()
        if scrolled {
            for scroll in Self.scrollViews(in: content, rightOf: paneLeft - 1) {
                if let document = scroll.documentView {
                    let target = max(0, document.frame.height - scroll.contentView.bounds.height)
                    scroll.contentView.scroll(to: NSPoint(x: 0, y: document.isFlipped ? target : 0))
                    scroll.reflectScrolledClipView(scroll.contentView)
                }
            }
            settle()
        }
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(frameView.bounds.width) * scale,
            pixelsHigh: Int(frameView.bounds.height) * scale, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        rep.size = frameView.bounds.size
        frameView.cacheDisplay(in: frameView.bounds, to: rep)
        func topLeft(_ view: NSView) -> NSRect {
            let rect = frameView.convert(view.bounds, from: view)
            return frameView.isFlipped ? rect
                : NSRect(x: rect.minX, y: frameView.bounds.height - rect.maxY, width: rect.width, height: rect.height)
        }
        let buttons = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton]
            .compactMap { window.standardWindowButton($0) }.map(topLeft)
        let titleBar = window.frame.height - window.contentLayoutRect.height
        return (rep, Geometry(titleBarHeight: titleBar, buttons: buttons, contentHeight: height))
    }

    struct Geometry {
        let titleBarHeight: CGFloat
        /// The window buttons, in points from the window's top left.
        let buttons: [NSRect]
        let contentHeight: CGFloat
        var buttonsRight: CGFloat { buttons.map(\.maxX).max() ?? 0 }
        var buttonsCentreY: CGFloat { buttons.map(\.midY).reduce(0, +) / CGFloat(max(1, buttons.count)) }
    }

    static func scrollViews(in view: NSView, rightOf minX: CGFloat) -> [NSScrollView] {
        var found: [NSScrollView] = []
        func walk(_ v: NSView) {
            if let scroll = v as? NSScrollView,
               let root = v.window?.contentView, root.convert(v.bounds, from: v).minX >= minX {
                found.append(scroll)
            }
            for subview in v.subviews { walk(subview) }
        }
        walk(view)
        return found
    }

    /// How different `a` and `b` are in `rect` (points from the top left): the share of pixels that
    /// differ by more than a rounding error.
    static func differingShare(_ a: NSBitmapImageRep, _ b: NSBitmapImageRep, in rect: NSRect, scale: Int = 1) -> Double {
        var differing = 0, total = 0
        for y in Int(rect.minY) * scale..<Int(rect.maxY) * scale {
            for x in Int(rect.minX) * scale..<Int(rect.maxX) * scale {
                guard let p = a.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
                      let q = b.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                total += 1
                if max(abs(p.redComponent - q.redComponent), abs(p.greenComponent - q.greenComponent),
                       abs(p.blueComponent - q.blueComponent)) > 0.02 { differing += 1 }
            }
        }
        return total == 0 ? 0 : Double(differing) / Double(total)
    }

    /// The box of the pixels in `rect` that differ from the pixel at its bottom right corner.
    static func inkBounds(_ bitmap: NSBitmapImageRep, in rect: NSRect) -> NSRect? {
        guard let base = bitmap.colorAt(x: Int(rect.maxX) - 1, y: Int(rect.maxY) - 1)?.usingColorSpace(.deviceRGB)
        else { return nil }
        var minX = Int.max, maxX = Int.min, minY = Int.max, maxY = Int.min
        for y in Int(rect.minY)..<Int(rect.maxY) {
            for x in Int(rect.minX)..<Int(rect.maxX) {
                guard let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                if max(abs(c.redComponent - base.redComponent), abs(c.greenComponent - base.greenComponent),
                       abs(c.blueComponent - base.blueComponent)) > 0.1 {
                    minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
                }
            }
        }
        return minX > maxX ? nil : NSRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    @Test func eachPagesTitleIsOverThePagePaneAndNotOverTheSidebar() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        let font = NSFont.titleBarFont(ofSize: 0)
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for page in SettingsStudioPage.sidebarPages {
                let label = "\(page.title) \(appearance.rawValue)"
                let (bitmap, geometry) = try Self.render(controller, page: page, appearance: appearance)
                let bar = geometry.titleBarHeight
                #expect(bar > 20 && bar < 60, "\(label): title bar \(bar)")
                // Over the sidebar, right of the window buttons: nothing.
                let sidebarStrip = NSRect(
                    x: geometry.buttonsRight + 6, y: 1,
                    width: SettingsWindowMetrics.sidebarWidth - 4 - (geometry.buttonsRight + 6), height: bar - 2)
                let sidebarInk = Self.inkBounds(bitmap, in: sidebarStrip)
                #expect(sidebarInk == nil, "\(label): ink over the sidebar \(String(describing: sidebarInk))")
                // Over the page: the title, one line, from the page content's left edge.
                let textWidth = (page.title as NSString).size(withAttributes: [.font: font]).width
                // Short of the window's rounded top right corner, which macOS 15 draws in the picture;
                // still past the page's right padding, so a title that runs on is seen.
                let strip = NSRect(x: Self.paneLeft + 2, y: 1, width: Self.paneWidth - 2 - 14, height: bar - 2)
                let ink = try #require(Self.inkBounds(bitmap, in: strip), "\(label): no title over the page")
                let leftEdge = Self.paneLeft + SettingsWindowMetrics.padding
                #expect(abs(ink.minX - leftEdge) <= 3, "\(label): starts at \(ink.minX), want \(leftEdge)")
                #expect(abs(ink.width - textWidth) <= 6, "\(label): \(ink.width) wide, want \(textWidth)")
                #expect(ink.maxX < Self.width - SettingsWindowMetrics.padding, "\(label): runs to \(ink.maxX)")
                #expect(abs(ink.midY - geometry.buttonsCentreY) <= 3.5,
                        "\(label): centred at \(ink.midY), the buttons at \(geometry.buttonsCentreY)")
                // The strip covers the title bar only: the sidebar and the page are still drawn below it.
                let sidebarBelow = NSRect(x: 0, y: bar + 1, width: SettingsWindowMetrics.sidebarWidth - 2, height: 200)
                let sidebarShare = SettingsRendering.inkShare(bitmap, in: sidebarBelow)
                #expect(sidebarShare > 0.01, "\(label): no sidebar below the title bar")
                let pageBelow = NSRect(x: Self.paneLeft + 2, y: bar + 1, width: Self.paneWidth - 4, height: 300)
                let pageShare = SettingsRendering.inkShare(bitmap, in: pageBelow)
                #expect(pageShare > 0.001, "\(label): no page below the title bar")
                // The strip is the page's surface: no seam to the page below it.
                let above = try #require(bitmap.colorAt(x: Int(Self.width) - 30, y: Int(bar) - 3)?.usingColorSpace(.deviceRGB))
                let below = try #require(bitmap.colorAt(x: Int(Self.width) - 30, y: Int(bar) + 3)?.usingColorSpace(.deviceRGB))
                let seam = max(abs(above.redComponent - below.redComponent), abs(above.greenComponent - below.greenComponent),
                               abs(above.blueComponent - below.blueComponent))
                #expect(seam <= 0.02, "\(label): the strip and the page differ by \(seam)")
            }
        }
    }

    @Test func aScrolledPageLeavesTheStripAsItWas() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for page in [SettingsStudioPage.layout, .provider(.claude)] {
                let label = "\(page.title) \(appearance.rawValue)"
                let height = SettingsWindowMetrics.minimumHeight
                let (before, geometry) = try Self.render(controller, page: page, appearance: appearance, height: height)
                let (after, _) = try Self.render(controller, page: page, appearance: appearance, height: height, scrolled: true)
                let strip = NSRect(x: Self.paneLeft, y: 0, width: Self.paneWidth, height: geometry.titleBarHeight)
                let below = NSRect(x: Self.paneLeft, y: geometry.titleBarHeight + 1, width: Self.paneWidth,
                                   height: height - geometry.titleBarHeight - 1)
                let stripChange = Self.differingShare(before, after, in: strip)
                let pageChange = Self.differingShare(before, after, in: below)
                #expect(stripChange == 0, "\(label): the strip changed")
                #expect(pageChange > 0.01, "\(label): the page did not scroll")
            }
        }
    }

    // MARK: Review images

    /// Writes the whole window, offscreen, at 2x, when `NEEDLBAR_SETTINGS_TITLE_IMAGES` names a
    /// directory. Draws only: the window is never ordered onto the screen.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["NEEDLBAR_SETTINGS_TITLE_IMAGES"] != nil))
    func writesTheReviewImages() throws {
        let directory = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["NEEDLBAR_SETTINGS_TITLE_IMAGES"]),
                            isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        let shots: [(String, SettingsStudioPage, Bool, CGFloat)] = [
            ("menu-bar-and-dashboard", .layout, false, SettingsWindowMetrics.defaultHeight),
            ("claude", .provider(.claude), false, SettingsWindowMetrics.defaultHeight),
            ("menu-bar-and-dashboard-scrolled", .layout, true, SettingsWindowMetrics.minimumHeight),
        ]
        for (name, page, scrolled, height) in shots {
            for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                let (bitmap, _) = try Self.render(
                    controller, page: page, appearance: appearance, height: height, scale: 2, scrolled: scrolled)
                let png = try #require(bitmap.representation(using: .png, properties: [:]))
                try png.write(to: directory.appendingPathComponent("\(name)-\(suffix).png"), options: .atomic)
            }
        }
    }
}
