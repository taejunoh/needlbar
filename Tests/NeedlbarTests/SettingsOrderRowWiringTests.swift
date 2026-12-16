import AppKit
import Foundation
import NeedlbarCore
import SwiftUI
import Testing
import UniformTypeIdentifiers
@testable import NeedlbarApp

// The wiring of the order lists, on the real Settings window that is never shown: hit tests and
// context menus at points across a row, drops through a fake drag on a private pasteboard, the
// VoiceOver actions, and drawings into bitmaps. No event is posted or sent, so a physical drag, a
// click that focuses a row and the arrow keys after it are hand checks (docs/STATUS.md).
@Suite("SettingsOrderRowWiring", .serialized, .mainActorHangGuard)
@MainActor
struct SettingsOrderRowWiringTests {

    // MARK: Reacting over the whole row

    /// A point of a row: `inset` from its left edge, `dy` from its vertical middle (up is positive).
    private func point(
        _ host: SettingsOffscreenHost, _ row: String, count: Int = 6, inset: CGFloat, dy: CGFloat = 0
    ) -> NSPoint {
        let frame = host.rowFrame(row, count: count) ?? .zero
        return NSPoint(x: frame.minX + inset, y: frame.midY + dy)
    }

    @Test func aRowTakesADropAndOpensItsMenuAtEveryPointOfItsHeightAndWidthExceptTheCheckboxes() throws {
        try SettingsOffscreenHost.with { host in
            let board = host.dragging(.modules, "cpu")
            // Top and bottom edges of the 37 pt row, the middle, in the name, the empty middle, near the checkboxes.
            for dy: CGFloat in [-17, -12, 0, 12, 17] {
                for inset: CGFloat in [40, 120, 250, 330] {
                    let p = point(host, "Network", inset: inset, dy: dy)
                    #expect(host.accepts(board, at: p), "drop at inset \(inset) dy \(dy)")
                    let menu = host.contextMenu(at: p)
                    #expect(menu?.items.map(\.title) == ["Move Up", "Move Down"], "menu at inset \(inset) dy \(dy)")
                }
            }
        }
    }

    @Test func theCheckboxesAreControlsOfTheirOwnBesideTheEmptyMiddle() throws {
        try SettingsOffscreenHost.with { host in
            let middle = point(host, "Disk", inset: 250)
            for label in ["Show Disk in the menu bar", "Show Disk in the dashboard"] {
                let element = try #require(host.element(label))
                let role = element.value(forKey: "accessibilityRole") as? String
                #expect(role == NSAccessibility.Role.checkBox.rawValue, "\(label): \(String(describing: role))")
                let frame = try #require(host.controlFrame(label))
                #expect(frame.minX > middle.x + 60, "\(label) sits to the right of the empty middle")
                #expect(abs(frame.midY - middle.y) < 3, "\(label) is on the row")
                #expect(frame.height <= 20 && frame.width <= 20, "\(label) is only the box: \(frame)")
            }
        }
    }

    // MARK: Drops

    @Test func aRowOfTheListDroppedOnAnotherMovesItThere() throws {
        try SettingsOffscreenHost.with { host in
            let result = host.drop(host.dragging(.modules, "cpu"), at: point(host, "Disk", inset: 250))
            #expect(result == SettingsOffscreenHost.DropResult(accepted: true, performed: true))
            #expect(host.saved.order == [.memory, .disk, .cpu, .network, .battery, .ai], "dragged down it lands after")
            host.drop(host.dragging(.modules, "ai"), at: point(host, "RAM", inset: 250))
            #expect(host.saved.order == [.ai, .memory, .disk, .cpu, .network, .battery], "dragged up it lands before")
        }
    }

    @Test func theProviderListTakesProviderRowsAndMovesThem() throws {
        try SettingsOffscreenHost.with { host in
            host.drop(host.dragging(.providers, "gemini"), at: point(host, "Claude", count: 4, inset: 250))
            #expect(host.saved.aiOrder == [.gemini, .claude, .codex, .cursor], "dragged up it lands before")
            host.drop(host.dragging(.providers, "gemini"), at: point(host, "Grok", count: 4, inset: 250))
            #expect(host.saved.aiOrder == [.claude, .codex, .cursor, .gemini], "dragged down it lands after")
            #expect(host.saved.order == MonitorModuleID.defaultOrder, "the module order is not touched")
        }
    }

    @Test func textAFileAndARowOfTheOtherListAreRefusedAndNeverHighlightARow() throws {
        try SettingsOffscreenHost.with { host in
            let before = host.saved
            let target = point(host, "Disk", inset: 250)
            SettingsDragState.shared.begin(.modules, id: "cpu")
            let refused: [(String, NSPasteboard)] = [
                ("text", host.pasteboard(text: "needlbar.settings.module:cpu")),
                ("the id as text", host.pasteboard(text: "cpu")),
                ("a file", host.pasteboard(file: true)),
                ("nothing", host.pasteboard()),
            ]
            for (name, board) in refused {
                #expect(!host.accepts(board, at: target), "\(name)")
                #expect(host.drop(board, at: target) == SettingsOffscreenHost.DropResult(accepted: false, performed: false), "\(name)")
            }
            // A module row dragged over the provider list is refused: it is not a row of that list.
            let providerPoint = point(host, "Codex", count: 4, inset: 250)
            #expect(!host.accepts(host.markerPasteboard(), at: providerPoint), "a module row on the provider list")
            SettingsDragState.shared.begin(.providers, id: "claude")
            #expect(!host.accepts(host.markerPasteboard(), at: target), "a provider row on the module list")
            #expect(host.accepts(host.markerPasteboard(), at: providerPoint), "and on its own list")
            // The marker with no drag of ours going (a stale or foreign one) is refused too.
            SettingsDragState.shared.end()
            #expect(!host.accepts(host.markerPasteboard(), at: target))
            #expect(host.saved == before)
        }
    }

    @Test func aDragStateExpiresAndIsClearedByADrop() {
        let state = SettingsDragState()
        let start = Date(timeIntervalSince1970: 1_000)
        state.begin(.modules, id: "cpu", at: start)
        #expect(state.id(for: .modules, at: start.addingTimeInterval(5)) == "cpu")
        #expect(state.id(for: .providers, at: start.addingTimeInterval(5)) == nil)
        #expect(state.id(for: .modules, at: start.addingTimeInterval(SettingsDragState.lifetime + 1)) == nil)
        state.end()
        #expect(state.id(for: .modules, at: start) == nil)
    }

    @Test func aDragCarriesOnlyAnOwnProcessMarkerOfADeclaredTypeAndNoReadableText() {
        let provider = SettingsDragPayload.itemProvider()
        #expect(provider.registeredTypeIdentifiers == [UTType.propertyList.identifier])
        #expect(!provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier), "no text another app could read")
        #expect(!provider.hasItemConformingToTypeIdentifier(UTType.utf8PlainText.identifier))
        #expect(!provider.hasItemConformingToTypeIdentifier(UTType.url.identifier))
        #expect(!provider.canLoadObject(ofClass: NSString.self))
        #expect(!provider.canLoadObject(ofClass: NSURL.self))
    }

    // MARK: Context menu and VoiceOver

    @Test func theContextMenuItemsMoveTheRowAndTheDimmedOneDoesNot() throws {
        try SettingsOffscreenHost.with { host in
            let menu = try #require(host.contextMenu(at: point(host, "RAM", inset: 250)))
            #expect(menu.items.map(\.title) == ["Move Up", "Move Down"])
            menu.performActionForItem(at: 1)
            host.settle()
            #expect(host.saved.order == [.cpu, .disk, .memory, .network, .battery, .ai])
            let first = try #require(host.contextMenu(at: point(host, "CPU", inset: 250)))
            #expect(first.items.map { $0.isEnabled } == [false, true], "the first row cannot go up")
            let last = try #require(host.contextMenu(at: point(host, "AI", inset: 250)))
            #expect(last.items.map { $0.isEnabled } == [true, false], "the last row cannot go down")
        }
    }

    @Test func aMoveIsAnnouncedToVoiceOverWithTheNewPlaceAndAnEndMoveIsNot() throws {
        let original = SettingsAnnouncement.post
        var said: [String] = []
        SettingsAnnouncement.post = { said.append($0) }
        defer { SettingsAnnouncement.post = original }
        try SettingsOffscreenHost.with { host in
            let menu = try #require(host.contextMenu(at: point(host, "CPU", inset: 250)))
            menu.performActionForItem(at: 1)
            host.settle()
            #expect(said == ["CPU, 2 of 6"])
            let end = try #require(host.contextMenu(at: point(host, "AI", inset: 250)))
            end.performActionForItem(at: 0)
            host.settle()
            #expect(said == ["CPU, 2 of 6", "AI, 5 of 6"])
            // A provider too.
            let provider = try #require(host.contextMenu(at: point(host, "Codex", count: 4, inset: 250)))
            provider.performActionForItem(at: 1)
            host.settle()
            #expect(said.last == "Codex, 3 of 4")
        }
    }

    // MARK: The IP switches and the compact defaults

    /// Presses the switch through its accessibility press, as VoiceOver's "press" does.
    private func press(_ host: SettingsOffscreenHost, _ label: String) throws {
        let control = try #require(host.switchControl(label), "no switch \(label)")
        // The press's own answer is not reliable for a switch; the setting it writes is what is checked.
        _ = control.accessibilityPerformPress()
        host.settle()
    }

    @Test func eachIPSwitchWritesOnlyItsOwnSetting() throws {
        try SettingsOffscreenHost.with { host in
            #expect(!host.saved.localIPEnabled && !host.saved.publicIPEnabled)
            try press(host, "Show local IP addresses")
            #expect(host.saved.localIPEnabled && !host.saved.publicIPEnabled, "the local switch writes the local setting")
            try press(host, "Show public IP address")
            #expect(host.saved.localIPEnabled && host.saved.publicIPEnabled)
            try press(host, "Show local IP addresses")
            #expect(!host.saved.localIPEnabled && host.saved.publicIPEnabled)
        }
    }

    @Test func theCompactDefaultsItemsResetTheSurfaceTheyNameAndNoOther() throws {
        let titles = SettingsCompactDefaultsItem.all.map(\.title)
        #expect(titles == ["For the menu bar", "For the dashboard"])
        let name = "SettingsOrderRowWiring.compact.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let configuration = ModuleConfiguration(defaults: defaults)
        let model = SystemMonitorSettingsModel(configuration: configuration)
        func widenBoth() {
            var all = configuration.systemMonitor
            all.menuBarVisibleModules = Set(MonitorModuleID.allCases)
            all.dashboardVisibleModules = Set(MonitorModuleID.allCases)
            configuration.setSystemMonitor(all)
            model.refresh()
        }
        widenBoth()
        try #require(SettingsCompactDefaultsItem.all.first { $0.title == "For the menu bar" }).apply(to: model)
        #expect(configuration.systemMonitor.menuBarVisibleModules == [.cpu, .memory, .ai])
        #expect(configuration.systemMonitor.dashboardVisibleModules == Set(MonitorModuleID.allCases), "the dashboard is untouched")
        widenBoth()
        try #require(SettingsCompactDefaultsItem.all.first { $0.title == "For the dashboard" }).apply(to: model)
        #expect(configuration.systemMonitor.dashboardVisibleModules == [.cpu, .memory, .ai])
        #expect(configuration.systemMonitor.menuBarVisibleModules == Set(MonitorModuleID.allCases), "the menu bar is untouched")
    }

    // MARK: The preview

    @Test func thePreviewDrawsTheStatusItemAndSaysWhatItShows() throws {
        try SettingsOffscreenHost.with { host in
            let strip = try #require(host.controlFrame("Menu bar preview"))
            let picture = try #require(host.picture(scale: 1))
            // The strip's right end, where the image sits 12 pt from the edge: ink there, and none at its left end.
            let height = CGFloat(picture.pixelsHigh)
            let top = height - strip.maxY
            let rightPart = NSRect(x: strip.maxX - 130, y: top + 4, width: 110, height: 24)
            let leftPart = NSRect(x: strip.minX + 8, y: top + 4, width: 110, height: 24)
            #expect(SettingsRendering.inkShare(picture, in: rightPart) > 0.02, "the status item is drawn in the strip")
            #expect(SettingsRendering.inkShare(picture, in: leftPart) < 0.005, "the left of the strip is bare")
        }
    }

    @Test func theCaptionNamesWhatTheStripShows() throws {
        try SettingsOffscreenHost.with { host in
            let texts = host.staticTexts()
            #expect(texts.contains("Showing CPU, RAM and AI."), "\(texts)")
            var all = host.saved
            all.menuBarVisibleModules = Set(MonitorModuleID.allCases)
            host.configuration.setSystemMonitor(all)
            host.update()
            host.settle(0.6)
            let wider = host.staticTexts()
            #expect(wider.contains { $0.hasPrefix("Showing ") && $0.contains("Not shown:") }, "\(wider)")
        }
    }

    // MARK: The pinned preview and the title

    @Test func thePinnedPreviewSitsBelowTheTitleStripWithAGap() throws {
        try SettingsOffscreenHost.with(height: 560) { host in
            let strip = try #require(host.controlFrame("Menu bar preview"))
            let titleBarBottom = host.window.contentLayoutRect.maxY
            let gap = titleBarBottom - strip.maxY
            #expect(gap >= 12, "the preview starts \(gap) pt below the title bar")
            #expect(gap <= 28, "and not far below it: \(gap)")
        }
    }
}

// The focused row, the tooltip and the review pictures, all offscreen.
@Suite("SettingsOrderRowLook", .serialized, .mainActorHangGuard)
@MainActor
struct SettingsOrderRowLookTests {
    /// WCAG relative luminance of an sRGB colour given as 0...1 components.
    private func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
        func channel(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
    }

    private func ratio(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }

    @Test func theFocusOutlineIsAtLeastThreeToOneOnTheWorstBackdropsInBothAppearances() {
        for increased in [false, true] {
            let opacity = SettingsRowFocusStyle.outlineOpacity(increasedContrast: increased)
            // Black at `opacity` on #F2F2F2 (light) and white at `opacity` on #393939 (dark).
            let light = 242.0 / 255
            let lightOutline = light * (1 - opacity)
            #expect(ratio(luminance(lightOutline, lightOutline, lightOutline), luminance(light, light, light)) >= 3, "light \(increased)")
            let dark = 57.0 / 255
            let darkOutline = dark * (1 - opacity) + opacity
            #expect(ratio(luminance(darkOutline, darkOutline, darkOutline), luminance(dark, dark, dark)) >= 3, "dark \(increased)")
        }
        #expect(SettingsRowFocusStyle.outlineOpacity(increasedContrast: true) > SettingsRowFocusStyle.outlineOpacity(increasedContrast: false))
        #expect(SettingsRowFocusStyle.lineWidth >= 1.5)
    }

    @Test func aFocusedRowIsDrawnWithAnOutlineAndNoOtherRowIs() throws {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            try SettingsOffscreenHost.with(appearance: appearance) { host in
                let plain = try #require(host.picture())
                host.drawFocused(row: "Disk")
                let focused = try #require(host.picture())
                let disk = try #require(host.rowFrame("Disk"))
                let height = CGFloat(focused.pixelsHigh)
                func band(_ row: NSRect) -> NSRect { NSRect(x: row.minX + 6, y: height - row.maxY - 6, width: 440, height: row.height + 12) }
                // The picture differs in the Disk row (outline and fill) and nowhere else in the list.
                func changed(_ rect: NSRect) -> Bool {
                    var different = 0
                    for y in stride(from: Int(rect.minY), to: Int(rect.maxY), by: 1) {
                        for x in stride(from: Int(rect.minX), to: Int(rect.maxX), by: 2) {
                            guard let a = plain.colorAt(x: x, y: y), let b = focused.colorAt(x: x, y: y) else { continue }
                            if abs(a.redComponent - b.redComponent) > 0.03 { different += 1 }
                        }
                    }
                    return different > 40
                }
                #expect(changed(band(disk)), "the focused row is drawn differently (\(appearance.rawValue))")
                for other in ["CPU", "RAM", "Network", "Battery", "AI"] {
                    let frame = try #require(host.rowFrame(other))
                    // Only the part of the other row's band that is clear of the Disk row's own band.
                    let rect = NSRect(x: frame.minX + 6, y: height - frame.maxY + 3, width: 440, height: frame.height - 6)
                    #expect(!changed(rect), "\(other) is not drawn as focused")
                }
            }
        }
    }

    @Test func aRowsTooltipNamesTheWaysToMoveIt() throws {
        let tip = SettingsRowFocusStyle.tooltip
        #expect(tip == "Drag to reorder, or press ⌥⌘↑ or ⌥⌘↓.")
        let name = "SettingsOrderRowLook.tooltip.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let model = SystemMonitorSettingsModel(configuration: ModuleConfiguration(defaults: defaults))
        let form = Form { SettingsModulesSection(model: model) }.settingsFormAppearance().frame(height: 700)
        try AccessibilityHostedView(form, width: 519) { hosted in
            let row = try #require(hosted.frame(role: "AXGroup", label: "RAM") ?? hosted.items.first { $0.label == "RAM" }.map { _ in .zero })
            let rect = hosted.viewRect(forAccessibilityFrame: row)
            // In the empty middle of the row, near its top and bottom edges and in its middle: the same words.
            for dy: CGFloat in [-14, 0, 14] {
                let found = hosted.toolTip(x: rect.minX + 250, y: rect.midY + dy)
                #expect(found == tip, "tooltip at dy \(dy): \(String(describing: found))")
            }
        }
    }
}
