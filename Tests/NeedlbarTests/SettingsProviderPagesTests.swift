import AppKit
import Foundation
import NeedlbarClaudeStatusLineSupport
import NeedlbarCore
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarSettingsStudioReviewSupport

// Section 6.4 of the dashboard redesign spec: every control of a provider page exists exactly
// once. Everything is synthetic: temporary defaults, a temporary Claude Code folder, and a
// sign-in coordinator whose process boundary is inert.
@Suite("SettingsProviderPages", .serialized, .mainActorHangGuard)
@MainActor
struct SettingsProviderPagesTests {
    static let detailWidth: CGFloat = 720

    struct Fixture {
        let settings: SettingsView
        let configuration: ModuleConfiguration
        let defaultsName: String
        let defaults: UserDefaults
        let root: URL
        let claudeSettings: URL
        let manager: ClaudeStatusLineConnectionManager
        let store: StatusLinePrivateStore
        let actions: SettingsActions
        let preferences: QuotaNotificationPreferences
        let notificationService: QuotaNotificationService

        func cleanup() {
            defaults.removePersistentDomain(forName: defaultsName)
            try? FileManager.default.removeItem(at: root)
        }
    }

    static func fixture(
        actions: SettingsActions? = nil,
        snapshot: CombinedUsageSnapshot? = nil,
        snapshotTime: Date = .now,
        openClaudeUsage: @escaping () -> Bool = { true },
        configure: (UserDefaults) -> Void = { _ in }
    ) throws -> Fixture {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("NeedlbarSettingsPages-\(UUID().uuidString)", isDirectory: true)
        let config = root.appendingPathComponent("claude", isDirectory: true)
        try FileManager.default.createDirectory(at: config, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: config.path)
        let helper = root.appendingPathComponent("NeedlbarClaudeStatusLine")
        try Data("synthetic-helper".utf8).write(to: helper)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
        let claudeSettings = config.appendingPathComponent("settings.json")
        try Data(#"{"statusLine":{"type":"command","command":"printf original"}}"#.utf8).write(to: claudeSettings)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: claudeSettings.path)
        let store = try StatusLinePrivateStore(rootURL: root.appendingPathComponent("private"))
        let manager = ClaudeStatusLineConnectionManager(
            configRootURL: config, store: store, helperURL: helper, environment: [:])

        let defaultsName = "SettingsProviderPages.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: defaultsName))
        configure(defaults)
        let configuration = ModuleConfiguration(defaults: defaults)
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        let automatic = ClaudeAutomaticChecksPreferences(defaults: defaults)
        let resolvedActions = actions ?? SettingsActions(claudeCheckNow: {}, claudeAutomaticChecks: automatic)
        let notificationService = QuotaNotificationService(
            store: ProviderSnapshotStore(), preferences: preferences,
            client: SettingsStudioInertNotificationClient())
        let settings = SettingsView(
            configuration: configuration,
            actions: resolvedActions,
            notificationPreferences: preferences,
            notificationService: notificationService,
            openCursorSpending: {},
            openClaudeUsage: openClaudeUsage,
            claudeStatusLineManager: manager,
            claudeQuotaPresentation: snapshot.map { SettingsClaudeQuotaPresentation(snapshot: $0, now: snapshotTime) })
        return Fixture(
            settings: settings, configuration: configuration, defaultsName: defaultsName,
            defaults: defaults, root: root, claudeSettings: claudeSettings, manager: manager, store: store,
            actions: resolvedActions, preferences: preferences, notificationService: notificationService)
    }

    private func count(_ hosted: AccessibilityHostedView, role: String, label: String) -> Int {
        hosted.items.filter { $0.role == role && $0.label == label }.count
    }

    private func count(_ texts: [String], _ text: String) -> Int { texts.filter { $0 == text }.count }

    /// The value of the Value pop-up, found through its title: the pop-up carries no label of its
    /// own, the "Value" text beside it is its title element. Nil unless exactly one pop-up follows
    /// exactly one such title.
    private func valuePopUp(_ hosted: AccessibilityHostedView) -> String? {
        let items = hosted.items
        guard items.filter({ $0.role == "AXPopUpButton" }).count == 1,
              items.filter({ $0.role == "AXStaticText" && $0.value == "Value" }).count == 1,
              let title = items.firstIndex(where: { $0.role == "AXStaticText" && $0.value == "Value" }),
              let popUp = items[(title + 1)...].first(where: { $0.role == "AXPopUpButton" }) else { return nil }
        return popUp.value
    }

    private func headings(_ hosted: AccessibilityHostedView) -> [String] {
        hosted.items.filter { $0.role == "AXHeading" }.map(\.label)
    }

    // MARK: - Claude

    @Test func theClaudePageHasEachControlAndTextOnce() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.claude), height: 1400), width: Self.detailWidth) { hosted in
            #expect(headings(hosted) == ["Display", "Quota", "Automatic checks", "Claude Code status line", "API billing"],
                    "\(headings(hosted))")
            for button in ["Change…", "Check now", "View Claude usage"] {
                #expect(count(hosted, role: "AXButton", label: button) == 1, "\(button) \(hosted.buttons)")
            }
            for switchTitle in ["Check Claude quota automatically", "Show Claude quota from Claude Code", "Show API billing link"] {
                #expect(count(hosted, role: "AXCheckBox", label: switchTitle) == 1, "\(switchTitle) \(hosted.items)")
            }
            #expect(valuePopUp(hosted) == "Remaining", "the Value pop-up: \(hosted.items)")
            let texts = hosted.staticTexts
            for text in [
                "Value", "Shown in", "Menu bar and dashboard", "Quota", "Fable weekly", "Status", "Disconnected",
                "Quota comes from Claude Code's /usage report, run on this Mac. Sign-in stays with Claude Code.",
                ClaudeAutomaticChecksCopy.settingsCaption,
                "Updates arrive when an active Claude Code session emits status-line data. The first value may take time to appear.",
                "Your existing status-line command is kept in a private local copy, including after disconnect, so delayed invocations can finish.",
                "Claude API · https://platform.claude.com/settings/billing",
            ] {
                #expect(count(texts, text) == 1, "\(text) in \(texts)")
            }
            #expect(!hosted.buttons.contains("Reconnect") && !hosted.buttons.contains("Disconnect bridge"))
        }
    }

    @Test func theValuePopUpOffersTheFourValuesAndShownInFollowsTheSurfaces() throws {
        #expect(AIProviderDisplayMetric.settingsOrder.map(\.title) == ["Remaining", "Usage", "Cost", "Connection"])
        #expect(Set(AIProviderDisplayMetric.settingsOrder) == Set(AIProviderDisplayMetric.allCases))
        #expect(ProviderShownInText.text(menuBar: true, dashboard: true) == "Menu bar and dashboard")
        #expect(ProviderShownInText.text(menuBar: true, dashboard: false) == "Menu bar")
        #expect(ProviderShownInText.text(menuBar: false, dashboard: true) == "Dashboard")
        #expect(ProviderShownInText.text(menuBar: false, dashboard: false) == "Hidden")

        let base = "needlbar.systemMonitor.ai.codex"
        let fixture = try Self.fixture(configure: {
            $0.set(false, forKey: "\(base).menuBar.visible")
        })
        defer { fixture.cleanup() }
        #expect(fixture.settings.shownInText(.codex) == "Dashboard")
        #expect(fixture.settings.shownInText(.claude) == "Menu bar and dashboard")
    }

    @Test func quotaValuesReadAsThePercentLastKnownOrUnavailable() {
        #expect(SettingsView.quotaValueText(percent: "72%", isLastKnown: false) == "72%")
        #expect(SettingsView.quotaValueText(percent: "72%", isLastKnown: true) == "72% · Last known")
        #expect(SettingsView.quotaValueText(percent: nil, isLastKnown: false) == "Unavailable")
    }

    @Test func automaticChecksGroupShowsItsCaptionOnlyWhenTheActionsCarryAPreference() throws {
        let fixture = try Self.fixture(actions: SettingsActions(claudeCheckNow: {}))
        defer { fixture.cleanup() }
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.claude), height: 1400), width: Self.detailWidth) { hosted in
            #expect(!headings(hosted).contains("Automatic checks"))
            #expect(count(hosted, role: "AXCheckBox", label: "Check Claude quota automatically") == 0)
            #expect(!hosted.staticTexts.contains(ClaudeAutomaticChecksCopy.settingsCaption))
        }
    }

    @Test func aChangedClaudeCodeConfigurationOffersReconnectAndDisconnectOnce() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        _ = try fixture.manager.connect(expectedRevision: fixture.manager.inspect().revision)
        try Data(#"{"statusLine":{"type":"command","command":"printf user-change"}}"#.utf8)
            .write(to: fixture.claudeSettings)
        #expect(fixture.manager.recover() == .configurationChanged)
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.claude), height: 1400), width: Self.detailWidth) { hosted in
            #expect(count(hosted, role: "AXButton", label: "Reconnect") == 1, "\(hosted.buttons)")
            #expect(count(hosted, role: "AXButton", label: "Disconnect bridge") == 1, "\(hosted.buttons)")
            #expect(hosted.staticTexts.contains("Configuration changed"), "\(hosted.staticTexts)")
        }
    }

    @Test func theBridgeErrorLineDrawsOnceAndOnlyWhenThereIsAnError() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        let message = ConnectionError.unsafeSettingsFile.errorDescription ?? ""
        #expect(!message.isEmpty)
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.claude), height: 1400), width: Self.detailWidth) { hosted in
            #expect(!hosted.items.contains { $0.value == message || $0.label == message })
        }
        let failing = SettingsView(
            configuration: fixture.configuration, actions: fixture.actions,
            notificationPreferences: fixture.preferences, notificationService: fixture.notificationService,
            claudeStatusLineManager: fixture.manager, navigation: SettingsNavigation(),
            claudeStatusLineError: message)
        try AccessibilityHostedView(failing.hostedPage(.provider(.claude), height: 1400), width: Self.detailWidth) { hosted in
            #expect(hosted.items.filter { $0.value == message || $0.label == message }.count == 1, "\(hosted.items)")
        }
    }

    @Test func aFailedOpenOfClaudeUsageShowsOneStatusLineAndNoOtherControlMoves() throws {
        let fixture = try Self.fixture(openClaudeUsage: { false })
        defer { fixture.cleanup() }
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.claude), height: 1400), width: Self.detailWidth) { hosted in
            #expect(!hosted.items.contains { $0.label.contains("Couldn't open Claude usage") })
            try hosted.press("View Claude usage")
            #expect(hosted.items.filter { $0.label.contains("Couldn't open Claude usage") || $0.value.contains("Couldn't open Claude usage") }.count == 1,
                    "\(hosted.items)")
        }
    }

    @Test func theBridgeShowsEachOfItsFiveStatesAndOffersTheButtonsOnlyWhenTheConfigurationChanged() throws {
        func page(_ fixture: Fixture, _ check: (AccessibilityHostedView) throws -> Void) throws {
            try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.claude), height: 1400), width: Self.detailWidth, body: check)
        }
        func status(_ hosted: AccessibilityHostedView) -> String? {
            let texts = hosted.staticTexts
            guard let index = texts.firstIndex(of: "Status"), index + 1 < texts.count else { return nil }
            return texts[index + 1]
        }
        func isSwitchOn(_ hosted: AccessibilityHostedView) -> String? {
            hosted.items.first { $0.role == "AXCheckBox" && $0.label == "Show Claude quota from Claude Code" }?.value
        }

        // Disconnected: the switch is off.
        let disconnected = try Self.fixture()
        defer { disconnected.cleanup() }
        try page(disconnected) { hosted in
            #expect(status(hosted) == "Disconnected", "\(hosted.staticTexts)")
            #expect(isSwitchOn(hosted) == "0", "\(hosted.items)")
            #expect(!hosted.buttons.contains("Reconnect"))
        }

        // Waiting for the first value: connected, nothing received.
        let waiting = try Self.fixture()
        defer { waiting.cleanup() }
        _ = try waiting.manager.connect(expectedRevision: waiting.manager.inspect().revision)
        try page(waiting) { hosted in
            #expect(status(hosted) == "Waiting for Claude Code data", "\(hosted.staticTexts)")
            #expect(isSwitchOn(hosted) == "1", "\(hosted.items)")
            #expect(!hosted.buttons.contains("Reconnect") && !hosted.buttons.contains("Disconnect bridge"))
        }

        // Connected: a value arrived.
        let connected = try Self.fixture()
        defer { connected.cleanup() }
        _ = try connected.manager.connect(expectedRevision: connected.manager.inspect().revision)
        let generation = try #require(try connected.store.activeGeneration())
        let receivedAt = Date()
        _ = try connected.store.publish(StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: generation,
            fiveHour: .init(usedPercent: 28, resetsAt: receivedAt.addingTimeInterval(3600), receivedAt: receivedAt),
            sevenDay: nil))
        try page(connected) { hosted in
            let expected = "Reported by Claude Code · \(receivedAt.formatted(date: .abbreviated, time: .shortened))"
            #expect(status(hosted) == expected, "\(hosted.staticTexts)")
            #expect(isSwitchOn(hosted) == "1", "\(hosted.items)")
        }

        // Changed: the user edited the settings after connecting.
        let changed = try Self.fixture()
        defer { changed.cleanup() }
        _ = try changed.manager.connect(expectedRevision: changed.manager.inspect().revision)
        try Data(#"{"statusLine":{"type":"command","command":"printf user-change"}}"#.utf8).write(to: changed.claudeSettings)
        try page(changed) { hosted in
            #expect(status(hosted) == "Configuration changed", "\(hosted.staticTexts)")
            #expect(count(hosted, role: "AXButton", label: "Reconnect") == 1)
            #expect(count(hosted, role: "AXButton", label: "Disconnect bridge") == 1)
        }

        // Unsupported: a status line the bridge cannot wrap.
        let unsupported = try Self.fixture()
        defer { unsupported.cleanup() }
        try Data(#"{"statusLine":"not-an-object"}"#.utf8).write(to: unsupported.claudeSettings)
        try page(unsupported) { hosted in
            #expect(status(hosted) == "This Claude Code configuration is not supported", "\(hosted.staticTexts)")
            #expect(isSwitchOn(hosted) == "0", "\(hosted.items)")
            #expect(!hosted.buttons.contains("Reconnect"))
        }
    }

    @Test func theQuotaRowsShowSourceLastCheckedAndTheReasonLinesWithTheirDetail() throws {
        let now = Date()
        let last = now.addingTimeInterval(-6000)
        let windows = try [("claude.session", 28.0), ("claude.weekly", 19.0), (QuotaWindow.claudeFableWeeklyID, 46.0)].map {
            try QuotaWindow(id: $0.0, title: $0.0, usedPercent: $0.1, resetsAt: now.addingTimeInterval(3 * 3600))
        }
        func snapshot(_ provider: ProviderSnapshot) -> CombinedUsageSnapshot {
            CombinedUsageSnapshot(system: nil, providers: [provider], capturedAt: now, systemAvailability: [:])
        }
        let checkedText = DateFormatter.localizedString(from: last, dateStyle: .medium, timeStyle: .short)

        // A last-known reading and a failed check: every row, one reason line, no detail for this reason.
        let lastKnown = try Self.fixture(snapshot: snapshot(ProviderSnapshot(
            provider: .claude, usage: nil, quota: QuotaSnapshot(windows: windows), usageStatus: .unavailable,
            quotaStatus: .error(message: "x", lastSuccessfulAt: last), updatedAt: now,
            claudeQuotaFailureReason: .couldNotUpdateQuota, quotaLastSuccessfulAt: last)), snapshotTime: now)
        defer { lastKnown.cleanup() }
        try AccessibilityHostedView(lastKnown.settings.hostedPage(.provider(.claude), height: 1400), width: Self.detailWidth) { hosted in
            let texts = hosted.staticTexts
            func value(_ label: String) -> String? {
                texts.firstIndex(of: label).flatMap { $0 + 1 < texts.count ? texts[$0 + 1] : nil }
            }
            #expect(value("Quota") == "72% · Last known", "\(texts)")
            #expect(value("Source") == "Claude usage", "\(texts)")
            #expect(value("Last checked") == checkedText, "\(texts)")
            #expect(value("Fable weekly") == "54% · Last known", "\(texts)")
            #expect(value("Fable last checked") == checkedText, "\(texts)")
            #expect(count(hosted.items.map(\.label) + hosted.items.map(\.value), "Could not update quota") == 1, "\(hosted.items)")
        }

        // A failed check with no reading: the reason line and its detail line, once each.
        let failed = try Self.fixture(snapshot: snapshot(ProviderSnapshot(
            provider: .claude, usage: nil, quota: nil, usageStatus: .unavailable,
            quotaStatus: .error(message: "x", lastSuccessfulAt: nil), updatedAt: now,
            claudeQuotaFailureReason: .claudeCodeCheckFailed)), snapshotTime: now)
        defer { failed.cleanup() }
        try AccessibilityHostedView(failed.settings.hostedPage(.provider(.claude), height: 1400), width: Self.detailWidth) { hosted in
            let words = hosted.items.map(\.label) + hosted.items.map(\.value)
            #expect(count(words, "Could not check Claude Code") == 1, "\(hosted.items)")
            #expect(count(words, "If this continues, run claude in Terminal to check its sign-in.") == 1, "\(hosted.items)")
            #expect(hosted.staticTexts.contains("Unavailable"))
            #expect(!hosted.staticTexts.contains("Source"), "no reading, no source: \(hosted.staticTexts)")
        }
    }

    // MARK: - Codex, Grok, Gemini

    @Test func theCodexPageHasEachControlOnceAndFollowsASignInThroughAFailure() async throws {
        let actions = settingsStudioReviewActions(delay: .milliseconds(150))
        let fixture = try Self.fixture(actions: actions)
        defer { fixture.cleanup() }
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.codex), height: 900), width: Self.detailWidth) { hosted in
            #expect(headings(hosted) == ["Display", "Connection", "API billing"], "\(headings(hosted))")
            #expect(valuePopUp(hosted) == "Remaining", "\(hosted.items)")
            for button in ["Change…", "Sign in with ChatGPT"] {
                #expect(count(hosted, role: "AXButton", label: button) == 1, "\(button) \(hosted.buttons)")
            }
            #expect(count(hosted, role: "AXCheckBox", label: "Show API billing link") == 1)
            #expect(hosted.staticTexts.contains(ProviderLoginCopy.statusLine(for: .idle)))
            #expect(hosted.isButtonEnabled("Sign in with ChatGPT") == true)
        }
        actions.connect(.codex)
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.codex), height: 900), width: Self.detailWidth) { hosted in
            #expect(hosted.isButtonEnabled("Sign in with ChatGPT") == false, "disabled while a sign-in runs")
            #expect(hosted.staticTexts.contains(ProviderLoginCopy.statusLine(for: .launching)), "\(hosted.staticTexts)")
        }
        try await Self.waitFor { actions.loginState(for: .codex) == .connected }
        actions.connect(.codex)
        try await Self.waitFor { actions.loginState(for: .codex) == .failed(.providerRejected) }
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.codex), height: 900), width: Self.detailWidth) { hosted in
            #expect(hosted.isButtonEnabled("Sign in with ChatGPT") == true)
            let failure = ProviderLoginCopy.statusLine(for: .failed(.providerRejected))
            #expect(hosted.items.filter { $0.label == failure || $0.value == failure }.count == 1, "\(hosted.items)")
        }
    }

    @Test func theGrokPageHasItsSentenceAndOneButton() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.cursor), height: 900), width: Self.detailWidth) { hosted in
            #expect(headings(hosted) == ["Display", "Connection"], "\(headings(hosted))")
            #expect(valuePopUp(hosted) != nil, "\(hosted.items)")
            #expect(count(hosted, role: "AXButton", label: "Open Grok Spending") == 1)
            #expect(count(hosted, role: "AXButton", label: "Change…") == 1)
            #expect(count(hosted.staticTexts, "Grok Build, formerly Cursor. Usage comes from an existing local Cursor cache. Quota is available in Grok Spending.") == 1)
            #expect(count(hosted, role: "AXCheckBox", label: "Show API billing link") == 0)
        }
    }

    @Test func theGeminiPageHasItsSentenceAndOnlyTheChangeButton() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        try AccessibilityHostedView(fixture.settings.hostedPage(.provider(.gemini), height: 900), width: Self.detailWidth) { hosted in
            #expect(headings(hosted) == ["Display", "Connection"], "\(headings(hosted))")
            #expect(valuePopUp(hosted) != nil, "\(hosted.items)")
            #expect(hosted.buttons == ["Change…"], "\(hosted.buttons)")
            #expect(count(hosted.staticTexts, "Usage from Antigravity, including other models it runs. Remaining quota is not available.") == 1)
        }
    }

    // MARK: - Notifications and Data & Privacy

    @Test func theNotificationsPageHasOneSwitchAndTheStatusSentence() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        try AccessibilityHostedView(fixture.settings.hostedPage(.notifications), width: Self.detailWidth) { hosted in
            #expect(count(hosted, role: "AXCheckBox", label: "Quota threshold alerts") == 1)
            #expect(count(hosted.staticTexts, "Off. Enable to request permission.") == 1, "\(hosted.staticTexts)")
            #expect(hosted.buttons.isEmpty, "there is no Open Notifications button any more: \(hosted.buttons)")
            #expect(!hosted.staticTexts.contains("System threshold alerts are not available yet."))
        }
    }

    @Test func theDataPageHasOneButtonAndItsCaption() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        try AccessibilityHostedView(fixture.settings.hostedPage(.data), width: Self.detailWidth) { hosted in
            #expect(hosted.buttons == ["Export snapshot…"], "\(hosted.buttons)")
            #expect(count(hosted.staticTexts, "IP addresses and credentials are not included in snapshot exports.") == 1)
        }
    }

    // MARK: - The pages that stay

    @Test func noPageStillCarriesAnAlertsTabOrItsNotice() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        for page in SettingsStudioPage.sidebarPages {
            try AccessibilityHostedView(fixture.settings.hostedPage(page, height: 1400), width: Self.detailWidth) { hosted in
                #expect(!hosted.staticTexts.contains("System threshold alerts are not available yet."), "\(page)")
                #expect(!hosted.staticTexts.contains("Quota reminders use the global Notifications setting."), "\(page)")
                #expect(!hosted.buttons.contains("Open Notifications"), "\(page)")
                #expect(!hosted.items.contains { $0.label == "Alerts" || $0.value == "Alerts" }, "\(page)")
            }
        }
    }

    static func waitFor(_ condition: () -> Bool) async throws {
        for _ in 0..<400 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        try #require(condition())
    }
}
