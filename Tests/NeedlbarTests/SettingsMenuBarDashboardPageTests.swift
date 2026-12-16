import AppKit
import Foundation
import NeedlbarCore
import SwiftUI
import Testing
@testable import NeedlbarApp

// Section 6.3 and 8.5 of the dashboard redesign spec: the Menu Bar & Dashboard page. The model
// moves, the preview caption, the two order lists with their keyboard, context menu and
// VoiceOver paths, and the rules the page must keep (stored keys, visibility per surface, the
// shared order, compact defaults, the IP switches, the install line).
@Suite("SettingsMenuBarDashboardPage", .serialized, .mainActorHangGuard)
@MainActor
struct SettingsMenuBarDashboardPageTests {
    @MainActor private struct Defaults {
        let name = "SettingsMenuBarDashboardPage.\(UUID().uuidString)"
        let defaults: UserDefaults
        let configuration: ModuleConfiguration
        let model: SystemMonitorSettingsModel

        init() throws {
            defaults = try #require(UserDefaults(suiteName: name))
            configuration = ModuleConfiguration(defaults: defaults)
            model = SystemMonitorSettingsModel(configuration: configuration)
        }

        func cleanup() { defaults.removePersistentDomain(forName: name) }
        var saved: SystemMonitorConfiguration { configuration.systemMonitor }
    }

    // MARK: The model's moves

    @Test func aModuleMovesOneStepUpAndDown() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        let start = fixture.saved.order
        #expect(start == [.cpu, .memory, .disk, .network, .battery, .ai])
        fixture.model.moveModule(.disk, by: -1)
        #expect(fixture.saved.order == [.cpu, .disk, .memory, .network, .battery, .ai])
        fixture.model.moveModule(.disk, by: 1)
        #expect(fixture.saved.order == start)
        fixture.model.moveModule(.cpu, by: 1)
        #expect(fixture.saved.order == [.memory, .cpu, .disk, .network, .battery, .ai])
        #expect(fixture.model.orderedModules == fixture.saved.order, "the model and the saved order agree")
    }

    @Test func aModuleDoesNotMovePastEitherEnd() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        let start = fixture.saved.order
        fixture.model.moveModule(start[0], by: -1)
        #expect(fixture.saved.order == start, "the first row cannot go up")
        fixture.model.moveModule(start[start.count - 1], by: 1)
        #expect(fixture.saved.order == start, "the last row cannot go down")
        fixture.model.moveModule(.disk, by: 0)
        #expect(fixture.saved.order == start, "no step is no move")
    }

    @Test func aProviderMovesOneStepAndStopsAtTheEnds() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        let start = fixture.saved.aiOrder
        #expect(start == [.claude, .codex, .cursor, .gemini])
        fixture.model.moveAIProvider(.cursor, by: -1)
        #expect(fixture.saved.aiOrder == [.claude, .cursor, .codex, .gemini])
        fixture.model.moveAIProvider(.cursor, by: 1)
        #expect(fixture.saved.aiOrder == start)
        fixture.model.moveAIProvider(.claude, by: -1)
        #expect(fixture.saved.aiOrder == start, "the first provider cannot go up")
        fixture.model.moveAIProvider(.gemini, by: 1)
        #expect(fixture.saved.aiOrder == start, "the last provider cannot go down")
    }

    @Test func aMoveChangesOnlyTheOrderItMoves() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        var initial = fixture.saved
        initial.menuBarVisibleModules = [.cpu, .ai]
        initial.dashboardVisibleModules = [.memory, .ai]
        initial.ai[.claude]?.menuBarVisible = false
        initial.ai[.codex]?.metric = .usage
        initial.localIPEnabled = true
        fixture.configuration.setSystemMonitor(initial)
        fixture.model.refresh()
        fixture.model.moveModule(.memory, by: -1)
        var expected = initial
        expected.order = [.memory, .cpu, .disk, .network, .battery, .ai]
        #expect(fixture.saved == expected, "visibility, providers and the IP switches are untouched")
        fixture.model.moveAIProvider(.codex, by: 1)
        expected.aiOrder = [.claude, .cursor, .codex, .gemini]
        #expect(fixture.saved == expected, "a provider move leaves the module order alone")
    }

    @Test func theDashboardStillDrawsAIFirstWhateverTheSavedOrder() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        let empty = CombinedUsageSnapshot(system: nil, providers: [], capturedAt: .distantPast, systemAvailability: [:])
        fixture.model.moveModule(.ai, by: -1)
        fixture.model.moveModule(.ai, by: -1)
        fixture.model.moveModule(.ai, by: -1)
        fixture.model.moveModule(.ai, by: -1)
        fixture.model.moveModule(.ai, by: -1)
        #expect(fixture.saved.order.first == .ai)
        fixture.model.moveModule(.cpu, by: 1)
        let dashboard = SystemDashboardPresentation(snapshot: empty, configuration: fixture.saved)
        #expect(dashboard.moduleIDs.first == .ai)
        #expect(Array(dashboard.moduleIDs.dropFirst()) == fixture.saved.order.filter { $0 != .ai }.filter {
            fixture.saved.dashboardVisibleModules.contains($0)
        })
        let caption = SettingsModulesSection.caption
        #expect(caption.contains("On the dashboard AI is always first, and this order applies to the modules under it."))
    }

    // MARK: The preview caption

    @Test func theCaptionNamesWhatIsShownAndWhatIsLeftOut() {
        #expect(MenuBarPreviewCaption.text(shown: [.cpu, .memory, .ai], configured: [.cpu, .memory, .ai])
            == "Showing CPU, RAM and AI.", "nothing left out: one sentence")
        #expect(MenuBarPreviewCaption.text(
            shown: [.cpu, .memory, .ai], configured: [.cpu, .memory, .disk, .network, .battery, .ai])
            == "Showing CPU, RAM and AI. Not shown: Disk, Network, Battery.", "three left out")
        #expect(MenuBarPreviewCaption.text(shown: [.cpu], configured: [.cpu]) == "Showing CPU.")
        #expect(MenuBarPreviewCaption.text(shown: [.cpu, .ai], configured: [.cpu, .ai]) == "Showing CPU and AI.")
        #expect(MenuBarPreviewCaption.text(shown: [], configured: []) == "Showing the Needlbar icon.", "the icon fallback")
        #expect(MenuBarPreviewCaption.text(shown: [], configured: [.network]) == "Showing the Needlbar icon. Not shown: Network.")
    }

    @Test func theCaptionFollowsTheMenuBarsOwnRendererAtTwoFortyAndEveryChange() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        let preview = SettingsPreviewModel()
        let empty = CombinedUsageSnapshot(system: nil, providers: [], capturedAt: .distantPast, systemAvailability: [:])
        func caption(_ configuration: SystemMonitorConfiguration) -> String {
            preview.update(snapshot: empty, configuration: configuration)
            return SettingsPreviewView.caption(for: preview.result, scale: 2)
        }
        var configuration = fixture.saved
        configuration.menuBarVisibleModules = [.cpu, .memory, .ai]
        let compact = caption(configuration)
        #expect(compact == "Showing CPU, RAM and AI.")
        configuration.menuBarVisibleModules = Set(MonitorModuleID.allCases)
        let all = caption(configuration)
        #expect(all.hasPrefix("Showing "), "\(all)")
        #expect(all.contains("Not shown:"), "\(all): the menu bar shows up to three modules")
        #expect(preview.result.configuredModuleIDs.count == 6)
        // What the caption says is what the strip draws: the two-line image's own modules.
        let layout = SettingsPreviewView.layout(for: preview.result, scale: 2)
        let drawn = try #require(layout).moduleIDs
        #expect(drawn.count <= 3 && !drawn.isEmpty)
        let leftOut = preview.result.configuredModuleIDs.filter { !drawn.contains($0) }
        #expect(all == MenuBarPreviewCaption.text(shown: drawn, configured: preview.result.configuredModuleIDs))
        #expect(all.hasSuffix("Not shown: \(leftOut.map(\.listTitle).joined(separator: ", "))."), "\(all)")
        configuration.menuBarVisibleModules = []
        let icon = caption(configuration)
        #expect(icon == "Showing the Needlbar icon.")
        #expect(preview.result.usesIconFallback)
    }

    // MARK: The lists

    /// Hosts the three groups the way the page draws them and gives the form room to build every row.
    private func hosted<Result>(
        _ model: SystemMonitorSettingsModel, width: CGFloat = 519, _ body: (AccessibilityHostedView) throws -> Result
    ) throws -> Result {
        var result: Result?
        let form = Form {
            SettingsModulesSection(model: model)
            SettingsProvidersSection(model: model)
            SettingsNetworkSection(model: model)
        }
        .settingsFormAppearance()
        .frame(height: 1400)
        try AccessibilityHostedView(form, width: width) { result = try body($0) }
        return try #require(result)
    }

    @Test func theModuleListShowsSixRowsInTheSavedOrderWithPositions() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        var order = fixture.saved
        order.order = [.network, .ai, .cpu, .battery, .memory, .disk]
        fixture.configuration.setSystemMonitor(order)
        fixture.model.refresh()
        try hosted(fixture.model) { hosted in
            let rows = hosted.items.filter { $0.value.hasSuffix(" of 6") }
            #expect(rows.map(\.label) == ["Network", "AI", "CPU", "Battery", "RAM", "Disk"], "\(hosted.items)")
            #expect(rows.map(\.value) == (1...6).map { "\($0) of 6" })
            let providers = hosted.items.filter { $0.value.hasSuffix(" of 4") }
            #expect(providers.map(\.label) == ["Claude", "Codex", "Grok", "Gemini"])
        }
    }

    @Test func everyRowHasTheTwoVoiceOverActionsAndFullyLabelledCheckboxes() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        try hosted(fixture.model) { hosted in
            for name in ["CPU", "RAM", "Disk", "Network", "Battery", "AI", "Claude", "Codex", "Grok", "Gemini"] {
                #expect(hosted.customActionNames(label: name).sorted() == ["Move Down", "Move Up"], "\(name)")
                for surface in ["in the menu bar", "in the dashboard"] {
                    let label = "Show \(name) \(surface)"
                    let boxes = hosted.items.filter { $0.role == "AXCheckBox" && $0.label == label }
                    #expect(boxes.count == 1, "\(label): \(hosted.items)")
                }
            }
            // Twenty list checkboxes and the two IP switches, which are check boxes to VoiceOver.
            #expect(hosted.items.filter { $0.role == "AXCheckBox" }.count == 22)
        }
    }

    @Test func theVoiceOverActionsMoveARowOneStepThroughTheSameModelMove() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        try hosted(fixture.model) { hosted in
            #expect(hosted.performCustomAction("Move Down", label: "CPU"))
            #expect(fixture.saved.order == [.memory, .cpu, .disk, .network, .battery, .ai])
            #expect(hosted.performCustomAction("Move Up", label: "Battery"))
            #expect(fixture.saved.order == [.memory, .cpu, .disk, .battery, .network, .ai])
            #expect(hosted.performCustomAction("Move Down", label: "Claude"))
            #expect(fixture.saved.aiOrder == [.codex, .claude, .cursor, .gemini])
            #expect(hosted.performCustomAction("Move Up", label: "Gemini"))
            #expect(fixture.saved.aiOrder == [.codex, .claude, .gemini, .cursor])
            // The moved row has its new place as its value.
            let positions = hosted.items.filter { $0.label == "CPU" }.map(\.value)
            #expect(positions.contains("2 of 6"), "\(positions)")
        }
    }

    @Test func theVoiceOverActionsDoNothingAtEitherEndOfEitherList() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        let modules = fixture.saved.order, providers = fixture.saved.aiOrder
        try hosted(fixture.model) { hosted in
            hosted.performCustomAction("Move Up", label: "CPU")
            hosted.performCustomAction("Move Down", label: "AI")
            hosted.performCustomAction("Move Up", label: "Claude")
            hosted.performCustomAction("Move Down", label: "Gemini")
            #expect(fixture.saved.order == modules)
            #expect(fixture.saved.aiOrder == providers)
        }
    }

    @Test func theContextMenuOffersMoveUpAndMoveDownAndDimsTheOneThatWouldDoNothing() {
        let middle = SettingsOrderRow<EmptyView>.menuItems(position: 2, count: 6)
        let first = SettingsOrderRow<EmptyView>.menuItems(position: 0, count: 6)
        let last = SettingsOrderRow<EmptyView>.menuItems(position: 5, count: 6)
        let only = SettingsOrderRow<EmptyView>.menuItems(position: 0, count: 1)
        #expect(middle.map(\.direction.title) == ["Move Up", "Move Down"])
        #expect(middle.map(\.isEnabled) == [true, true], "a middle row can go both ways")
        #expect(first.map(\.isEnabled) == [false, true])
        #expect(last.map(\.isEnabled) == [true, false])
        #expect(only.map(\.isEnabled) == [false, false])
        // The menu's two items, the keyboard and the VoiceOver actions all use the same two
        // directions, and `SettingsModulesSection` and `SettingsProvidersSection` turn a direction
        // into one model move: the VoiceOver test above drives that move through the real rows.
        #expect(middle.map(\.direction) == [.up, .down])
    }

    @Test func aRowDroppedOnAnotherLandsAfterItWhenDraggedDownAndBeforeItWhenDraggedUp() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        // CPU (row 0) dropped on Disk (row 2) lands after Disk; Battery (row 4) dropped on RAM (row 1) lands before it.
        let down = try #require(SettingsDragPayload.move(from: 0, onto: 2))
        fixture.model.moveModules(from: down.offsets, to: down.destination)
        #expect(fixture.saved.order == [.memory, .disk, .cpu, .network, .battery, .ai])
        let up = try #require(SettingsDragPayload.move(from: 4, onto: 0))
        fixture.model.moveModules(from: up.offsets, to: up.destination)
        #expect(fixture.saved.order == [.battery, .memory, .disk, .cpu, .network, .ai])
        let next = try #require(SettingsDragPayload.move(from: 0, onto: 1))
        fixture.model.moveModules(from: next.offsets, to: next.destination)
        #expect(fixture.saved.order == [.memory, .battery, .disk, .cpu, .network, .ai], "a neighbour swaps")
        #expect(SettingsDragPayload.move(from: 3, onto: 3) == nil, "a row dropped on itself is not a move")
        let provider = try #require(SettingsDragPayload.move(from: 3, onto: 0))
        fixture.model.moveAIProviders(from: provider.offsets, to: provider.destination)
        #expect(fixture.saved.aiOrder == [.gemini, .claude, .codex, .cursor])
    }

    @Test func aDropAcceptsOnlyARowOfItsOwnList() {
        #expect(SettingsDragPayload.module(from: SettingsDragPayload.text(for: .disk)) == .disk)
        #expect(SettingsDragPayload.provider(from: SettingsDragPayload.text(for: .cursor)) == .cursor)
        #expect(SettingsDragPayload.module(from: SettingsDragPayload.text(for: ProviderID.claude)) == nil)
        #expect(SettingsDragPayload.provider(from: SettingsDragPayload.text(for: MonitorModuleID.cpu)) == nil)
        #expect(SettingsDragPayload.module(from: "cpu") == nil, "plain text dragged in from elsewhere")
        #expect(SettingsDragPayload.module(from: "needlbar.settings.module:nope") == nil)
        #expect(SettingsDragPayload.provider(from: "") == nil)
    }

    @Test func bothListsAcceptADropAndEachRowCanBeDragged() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        try hosted(fixture.model) { hosted in
            #expect(!hosted.registeredDragTypes().isEmpty, "a view that accepts a dropped row is registered for text")
        }
    }

    @Test func optionCommandArrowsAreTheKeyboardMovesAndNothingElseIs() {
        #expect(SettingsRowKeys.direction(for: .upArrow, modifiers: [.option, .command]) == .up)
        #expect(SettingsRowKeys.direction(for: .downArrow, modifiers: [.option, .command]) == .down)
        // The arrow keys also carry the numeric-pad flag.
        #expect(SettingsRowKeys.direction(for: .upArrow, modifiers: [.option, .command, .numericPad]) == .up)
        #expect(SettingsRowKeys.direction(for: .upArrow, modifiers: []) == nil)
        #expect(SettingsRowKeys.direction(for: .upArrow, modifiers: .command) == nil)
        #expect(SettingsRowKeys.direction(for: .upArrow, modifiers: .option) == nil)
        #expect(SettingsRowKeys.direction(for: .upArrow, modifiers: [.option, .command, .shift]) == nil)
        #expect(SettingsRowKeys.direction(for: .leftArrow, modifiers: [.option, .command]) == nil)
        #expect(SettingsRowKeys.direction(for: "k", modifiers: [.option, .command]) == nil)
    }

    @Test func theKeyboardCallsTheRowsOneMoveAndLeavesOtherKeysAlone() {
        var calls: [SettingsMoveDirection] = []
        let up = SettingsRowKeys.handle(.upArrow, modifiers: [.option, .command]) { calls.append($0) }
        let down = SettingsRowKeys.handle(.downArrow, modifiers: [.option, .command]) { calls.append($0) }
        let plain = SettingsRowKeys.handle(.downArrow, modifiers: []) { calls.append($0) }
        #expect(up == .handled && down == .handled)
        #expect(plain == .ignored)
        #expect(calls == [.up, .down])
        #expect(SettingsMoveDirection.up.offset == -1 && SettingsMoveDirection.down.offset == 1)
        #expect(SettingsMoveDirection.up.title == "Move Up" && SettingsMoveDirection.down.title == "Move Down")
    }

    @Test func aMoveIsAnnouncedWithTheNewPlace() {
        #expect(SettingsListPosition.announcement(name: "CPU", index: 1, count: 6) == "CPU, 2 of 6")
        #expect(SettingsListPosition.announcement(name: "Gemini", index: 3, count: 4) == "Gemini, 4 of 4")
    }

    @Test func aRowIsAbout32PointsHighNotTheFiftyTwoOfAPaddedRow() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        try hosted(fixture.model) { hosted in
            let frames = ["CPU", "RAM", "Disk", "Network"].compactMap { hosted.frame(role: "AXGroup", label: $0) }
            #expect(frames.count == 4)
            // Rows follow each other: the pitch is the row height and its separator.
            let tops = frames.map { hosted.viewRect(forAccessibilityFrame: $0).minY }.sorted()
            let pitches = zip(tops.dropFirst(), tops).map { $0 - $1 }
            for pitch in pitches {
                #expect(pitch >= 32 && pitch <= 40, "row pitch \(pitch): the form's minimum row is 36, a padded one 53")
            }
        }
    }

    // MARK: Rules that must survive

    @Test func eachCheckboxChangesOnlyItsOwnSurface() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        try hosted(fixture.model) { hosted in
            let before = fixture.saved
            try hosted.press(role: "AXCheckBox", label: "Show Disk in the dashboard")
            var expected = before
            expected.dashboardVisibleModules.insert(.disk)
            #expect(fixture.saved == expected, "the dashboard box leaves the menu bar alone")
            try hosted.press(role: "AXCheckBox", label: "Show CPU in the menu bar")
            expected.menuBarVisibleModules.remove(.cpu)
            #expect(fixture.saved == expected)
            try hosted.press(role: "AXCheckBox", label: "Show Gemini in the menu bar")
            expected.ai[.gemini]?.menuBarVisible = true
            #expect(fixture.saved == expected, "a provider box changes one provider on one surface")
            #expect(fixture.saved.order == before.order && fixture.saved.aiOrder == before.aiOrder)
        }
    }

    @Test func compactDefaultsApplyToOneSurfaceAtATime() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        var all = fixture.saved
        all.menuBarVisibleModules = Set(MonitorModuleID.allCases)
        all.dashboardVisibleModules = Set(MonitorModuleID.allCases)
        fixture.configuration.setSystemMonitor(all)
        fixture.model.refresh()
        fixture.model.useCompactDefaults(surface: .menuBar)
        #expect(fixture.saved.menuBarVisibleModules == [.cpu, .memory, .ai])
        #expect(fixture.saved.dashboardVisibleModules == Set(MonitorModuleID.allCases))
        fixture.model.useCompactDefaults(surface: .dashboard)
        #expect(fixture.saved.dashboardVisibleModules == [.cpu, .memory, .ai])
    }

    @Test func theNetworkGroupHasTheTwoIPSwitchesEachOnItsOwn() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        func state(_ hosted: AccessibilityHostedView, _ title: String) -> String? {
            hosted.items.first { $0.role == "AXCheckBox" && $0.label == title }?.value
        }
        try hosted(fixture.model) { hosted in
            for title in ["Show local IP addresses", "Show public IP address"] {
                #expect(hosted.items.filter { $0.role == "AXCheckBox" && $0.label == title }.count == 1, "\(title)")
            }
            #expect(!fixture.saved.localIPEnabled && !fixture.saved.publicIPEnabled)
            #expect(state(hosted, "Show local IP addresses") == "0" && state(hosted, "Show public IP address") == "0")
            fixture.model.setPublicIPEnabled(true)
            hosted.settle()
            #expect(state(hosted, "Show local IP addresses") == "0" && state(hosted, "Show public IP address") == "1")
            #expect(!fixture.saved.localIPEnabled && fixture.saved.publicIPEnabled)
            fixture.model.setLocalIPEnabled(true)
            hosted.settle()
            #expect(state(hosted, "Show local IP addresses") == "1" && state(hosted, "Show public IP address") == "1")
            fixture.model.setPublicIPEnabled(false)
            hosted.settle()
            #expect(state(hosted, "Show local IP addresses") == "1" && state(hosted, "Show public IP address") == "0")
            #expect(fixture.saved.localIPEnabled && !fixture.saved.publicIPEnabled)
            let network = SettingsNetworkSection.caption
            #expect(hosted.staticTexts.contains(network), "\(hosted.staticTexts)")
        }
    }

    @Test func theCaptionsAreTheSpecsAndSaidOnce() throws {
        let fixture = try Defaults()
        defer { fixture.cleanup() }
        try hosted(fixture.model) { hosted in
            let texts = hosted.staticTexts
            let captions = [SettingsModulesSection.caption, SettingsProvidersSection.caption, SettingsNetworkSection.caption]
            for caption in captions {
                #expect(texts.filter { $0 == caption }.count == 1, "\(caption)")
            }
        }
        let providers = SettingsProvidersSection.caption, modules = SettingsModulesSection.caption
        #expect(providers == "Drag to reorder. The order is the same in the menu bar and on the dashboard.")
        #expect(modules.hasPrefix("Drag to reorder. The menu bar shows up to three modules; AI keeps its place while a provider is shown, and the rest are counted as +N."))
    }

    @Test func theInstallLineShowsOnlyOutsideApplications() throws {
        let fixture = try SettingsProviderPagesTests.fixture()
        defer { fixture.cleanup() }
        var revealed = 0
        var settings = fixture.settings
        settings.revealInstalledBundle = { revealed += 1 }
        for (location, shows, reveal) in [
            (InstallLocation.installed, false, false),
            (.notAppBundle, false, false),
            (.elsewhere(installedCopyExists: false), true, true),
            (.translocated, true, false),
        ] {
            settings.installLocation = location
            try AccessibilityHostedView(settings.hostedPage(.layout), width: SettingsWindowMetrics.contentWidth) { hosted in
                let line = InstallLocationSettingsLine(location: .elsewhere(installedCopyExists: false))!.text
                #expect(hosted.staticTexts.contains(line) == shows, "\(location): \(hosted.staticTexts)")
                #expect(hosted.buttons.contains(InstallLocationSettingsLine.revealTitle) == reveal, "\(location)")
                if reveal {
                    try hosted.press(InstallLocationSettingsLine.revealTitle)
                }
            }
        }
        #expect(revealed == 1)
    }

    @Test func thePageHoldsThePreviewAndTheThreeGroupsAndNoOldControl() throws {
        let fixture = try SettingsProviderPagesTests.fixture()
        defer { fixture.cleanup() }
        try AccessibilityHostedView(fixture.settings.hostedPage(.layout, height: 1400), width: SettingsWindowMetrics.contentWidth) { hosted in
            let labels = hosted.items.map(\.label)
            #expect(labels.contains("Menu bar preview"), "\(labels)")
            // The pull-down is named by its title, which the tree does not carry as a label.
            #expect(hosted.items.filter { $0.role == "AXMenuButton" }.count == 1, "\(hosted.items)")
            // The old controls are gone: the surface picker, the up and down buttons, the card.
            #expect(!labels.contains("Settings surface"))
            #expect(!labels.contains { $0.hasPrefix("Move ") && $0.hasSuffix(" up") })
            #expect(!labels.contains { $0.hasPrefix("Move ") && $0.hasSuffix(" down") })
            #expect(!hosted.staticTexts.contains("Use compact defaults for this surface"))
            #expect(!hosted.staticTexts.contains("AI provider order"))
        }
    }
}
