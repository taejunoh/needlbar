import AppKit
import Foundation
import NeedlbarCore
import NeedlbarClaudeStatusLineSupport
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarSettingsStudioReviewSupport

// Every page of the Settings window, drawn offscreen in both appearances. The window is
// 720 wide and 440 to 560 high in these checks; none of it touches the screen.
@Suite("SettingsWindowLayout", .serialized, .mainActorHangGuard)
@MainActor
struct SettingsWindowLayoutTests {
    private static let detailWidth: CGFloat = 519

    @Test func theSidebarListsEveryPageOnce() {
        let pages = SettingsStudioPage.sidebarPages
        #expect(Set(pages).count == pages.count)
        #expect(pages.first == .layout)
        let expected: Set<SettingsStudioPage> = Set(
            [.layout, .notifications, .data]
                + MonitorModuleID.allCases.filter { $0 != .ai }.map(SettingsStudioPage.module)
                + ProviderID.allCases.map(SettingsStudioPage.provider))
        #expect(Set(pages) == expected)
        #expect(SettingsStudioPage.sidebarSections.compactMap(\.title) == ["System", "AI providers"])
        #expect(ProviderID.allCases.map(\.displayName) == ["Claude", "Codex", "Grok", "Gemini"])
    }

    /// One text each page must show, whichever state it is in. A blank page has none of them.
    static func knownText(for page: SettingsStudioPage, tab: SettingsStudioTab) -> String {
        switch page {
        case .layout: "Use compact defaults for this surface"
        case .module(.cpu): "CPU information"
        case .module(.memory): "RAM information"
        case .module(.disk): "Disk information"
        case .module(.network): "Network information"
        case .module: tab == .menuBar ? "Show in menu bar" : "Show in dashboard"
        case .provider: "Shown in"
        case .notifications: "Quota threshold alerts"
        case .data: "Export snapshot…"
        }
    }

    /// The page area of the window: right of the sidebar and its divider, the whole height.
    private static func pageArea(height: CGFloat) -> NSRect {
        NSRect(x: SettingsWindowMetrics.sidebarWidth + 2, y: 0,
               width: SettingsWindowMetrics.contentWidth - SettingsWindowMetrics.sidebarWidth - 2, height: height)
    }

    @Test func settingsStateMatrixDrawsEveryPageInBothAppearancesAndWindowHeights() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        let states = Self.states
        for height in [SettingsWindowMetrics.defaultHeight, SettingsWindowMetrics.minimumHeight] {
            for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                for (page, tab, label) in states {
                    let content = fixture.settings.settingsWindowContent(page: .constant(page), tab: .constant(tab))
                    let bitmap = try SettingsRendering.bitmap(
                        content, size: NSSize(width: SettingsWindowMetrics.contentWidth, height: height),
                        appearance: appearance)
                    // The page area only: the sidebar is in the picture and is never blank.
                    let share = SettingsRendering.inkShare(bitmap, in: Self.pageArea(height: height))
                    #expect(share > 0.001, "\(label) \(Int(height)) \(appearance.rawValue): ink \(share)")
                }
            }
        }
        // The known text of each page, in each state, in the accessibility tree of the same view.
        for (page, tab, label) in states {
            let content = fixture.settings.settingsWindowContent(page: .constant(page), tab: .constant(tab))
                .frame(width: SettingsWindowMetrics.contentWidth, height: 900)
            let expected = Self.knownText(for: page, tab: tab)
            try AccessibilityHostedView(content, width: SettingsWindowMetrics.contentWidth) { hosted in
                #expect(hosted.items.contains { $0.label == expected || $0.value == expected },
                        "\(label) shows \"\(expected)\": \(hosted.items)")
            }
        }
        #expect(states.count == 18)
    }

    @Test func layoutAndModulePagesDrawWithMissingAndLongData() throws {
        let normal = try Self.fixture()
        defer { normal.cleanup() }
        let missing = try Self.fixture(snapshot: nil)
        defer { missing.cleanup() }
        let long = try Self.fixture(snapshot: Self.longSnapshot())
        defer { long.cleanup() }
        let width = SettingsWindowMetrics.contentWidth - SettingsWindowMetrics.sidebarWidth - 1
        func bottom(_ fixture: Fixture, _ page: SettingsStudioPage) throws -> CGFloat {
            var result: CGFloat = 0
            let content = fixture.settings.settingsDetailContent(page: page, tab: .constant(.dashboard)).frame(height: 3000)
            try AccessibilityHostedView(content, width: width) { result = $0.contentBottom() }
            return result
        }
        for module in [MonitorModuleID.cpu, .memory, .disk, .network] {
            let page = SettingsStudioPage.module(module)
            let expected = Self.knownText(for: page, tab: .dashboard)
            for fixture in [normal, missing, long] {
                let content = fixture.settings.settingsDetailContent(page: page, tab: .constant(.dashboard))
                    .frame(height: 3000)
                try AccessibilityHostedView(content, width: width) { hosted in
                    #expect(hosted.items.contains { $0.label == expected || $0.value == expected }, "\(module) \(hosted.items)")
                }
                for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                    let bitmap = try SettingsRendering.bitmap(
                        fixture.settings.settingsDetailContent(page: page, tab: .constant(.dashboard)),
                        size: NSSize(width: width, height: 800), appearance: appearance)
                    #expect(SettingsRendering.inkShare(bitmap, in: NSRect(x: 0, y: 0, width: width, height: 800)) > 0.0005,
                            "\(module) \(appearance.rawValue)")
                }
            }
            // Long names wrap, so a page with long data is taller than the same page with ordinary data.
            if module != .memory {
                let ordinary = try bottom(normal, page), tall = try bottom(long, page)
                #expect(tall > ordinary, "\(module): long \(tall) vs ordinary \(ordinary)")
                #expect(tall > 350, "\(module): \(tall)")
            }
        }
        // The layout page holds both order lists: tall, whatever the data.
        let layoutBottom = try bottom(normal, .layout)
        #expect(layoutBottom > 560, "layout page: \(layoutBottom)")
    }

    @Test func exportFeedbackShowsForSyntheticSuccessAndFailure() async throws {
        let actions = settingsStudioReviewActions(delay: .zero)
        let fixture = try Self.fixture(actions: actions)
        defer { fixture.cleanup() }

        try AccessibilityHostedView(fixture.settings.hostedPage(.data), width: 720) { hosted in
            #expect(!hosted.staticTexts.contains("Exported"))
            #expect(!hosted.staticTexts.contains("Could not export snapshot."))
        }
        actions.exportSnapshot()
        try await Self.waitForExportState(.exported, actions: actions)
        try AccessibilityHostedView(fixture.settings.hostedPage(.data), width: 720) { hosted in
            #expect(hosted.staticTexts.contains("Exported"), "\(hosted.staticTexts)")
        }
        actions.exportSnapshot()
        try await Self.waitForExportState(.failed, actions: actions)
        try AccessibilityHostedView(fixture.settings.hostedPage(.data), width: 720) { hosted in
            #expect(hosted.staticTexts.contains("Could not export snapshot."), "\(hosted.staticTexts)")
            #expect(!hosted.staticTexts.contains("Exported"))
        }
    }

    private static var states: [(SettingsStudioPage, SettingsStudioTab, String)] {
        var result: [(SettingsStudioPage, SettingsStudioTab, String)] = []
        for page in SettingsStudioPage.sidebarPages {
            if page.tabs.isEmpty {
                result.append((page, .menuBar, page.title))
            } else {
                for tab in page.tabs { result.append((page, tab, "\(page.title) · \(tab.rawValue)")) }
            }
        }
        return result
    }

    private struct Fixture {
        let settings: SettingsView
        let defaultsName: String
        let defaults: UserDefaults
        let root: URL

        func cleanup() {
            defaults.removePersistentDomain(forName: defaultsName)
            try? FileManager.default.removeItem(at: root)
        }
    }

    private static func fixture(
        snapshot: CombinedUsageSnapshot? = SettingsStudioReviewFixtures.freshNetworkSnapshot(),
        actions: SettingsActions = SettingsActions()
    ) throws -> Fixture {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("NeedlbarSettingsSpacingFixture-\(UUID().uuidString)", isDirectory: true)
        let defaultsName = "SettingsCardSpacingLayout.\(UUID().uuidString)"
        var defaultsForCleanup: UserDefaults?
        var ownershipTransferred = false
        defer {
            if !ownershipTransferred {
                if let defaultsForCleanup {
                    defaultsForCleanup.removePersistentDomain(forName: defaultsName)
                }
                try? FileManager.default.removeItem(at: root)
            }
        }
        let configRootURL = root.appendingPathComponent("claude", isDirectory: true)
        try FileManager.default.createDirectory(at: configRootURL, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: configRootURL.path)

        let defaults = try #require(UserDefaults(suiteName: defaultsName))
        defaultsForCleanup = defaults
        defaults.set(true, forKey: "needlbar.systemMonitor.localIP")
        defaults.set(true, forKey: "needlbar.systemMonitor.publicIP")
        let configuration = ModuleConfiguration(defaults: defaults)
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        let statusLineStore = try StatusLinePrivateStore(rootURL: root.appendingPathComponent("private", isDirectory: true))
        let settings = SettingsView(
            configuration: configuration,
            actions: actions,
            notificationPreferences: preferences,
            notificationService: QuotaNotificationService(
                store: ProviderSnapshotStore(), preferences: preferences,
                client: SettingsStudioInertNotificationClient()
            ),
            openCursorSpending: {},
            openClaudeUsage: { false },
            claudeStatusLineManager: ClaudeStatusLineConnectionManager(
                configRootURL: configRootURL,
                store: statusLineStore,
                helperURL: root.appendingPathComponent("NeedlbarClaudeStatusLine"),
                environment: [:]
            ),
            claudeQuotaPresentation: SettingsClaudeQuotaPresentation(snapshot: try Self.claudeSnapshot()),
            cpuInformationPresentation: SettingsCPUInformationPresentation(snapshot: snapshot),
            ramInformationPresentation: SettingsRAMInformationPresentation(snapshot: snapshot),
            diskInformationPresentation: SettingsDiskInformationPresentation(snapshot: snapshot),
            networkInformationPresentation: SettingsNetworkInformationPresentation(snapshot: snapshot)
        )
        ownershipTransferred = true
        return Fixture(settings: settings, defaultsName: defaultsName, defaults: defaults, root: root)
    }

    private static func claudeSnapshot() throws -> CombinedUsageSnapshot {
        let now = Date(timeIntervalSince1970: 1_790_755_200)
        let lastSuccess = now.addingTimeInterval(-86_400)
        let windows = try [
            QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68,
                        resetsAt: now.addingTimeInterval(3_600)),
            QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 53,
                        resetsAt: now.addingTimeInterval(604_800)),
            QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 42,
                        resetsAt: now.addingTimeInterval(604_800)),
        ]
        let provider = ProviderSnapshot(
            provider: .claude, usage: nil, quota: QuotaSnapshot(windows: windows),
            usageStatus: .unavailable,
            quotaStatus: .error(message: "Fixture only", lastSuccessfulAt: lastSuccess),
            updatedAt: now, claudeQuotaFailureReason: .couldNotUpdateQuota,
            quotaLastSuccessfulAt: lastSuccess
        )
        return CombinedUsageSnapshot(system: nil, providers: [provider], capturedAt: now, systemAvailability: [:])
    }

    private static func longSnapshot() -> CombinedUsageSnapshot {
        let base = SettingsStudioReviewFixtures.freshNetworkSnapshot()
        let system = base.system!
        let capturedAt = system.capturedAt
        let cpu = SystemMetricsSnapshot.CPU(
            totalUsage: system.cpu.totalUsage,
            perCoreUsage: system.cpu.perCoreUsage,
            hardware: CPUHardwareInfo(
                name: String(repeating: "Apple M5 Pro Max · ", count: 4),
                physicalCoreCount: 15,
                logicalCoreCount: 15,
                coreGroups: [CPUHardwareInfo.CoreGroup(
                    name: String(repeating: "Performance cluster ", count: 5), physicalCoreCount: 15
                )!]
            )
        )
        let disk = SystemMetricsSnapshot.DiskVolume(
            name: String(repeating: "Macintosh HD System Volume ", count: 8),
            usedBytes: 824_633_720_832,
            freeBytes: 274_877_906_944,
            readBytesPerSecond: 12_582_912,
            writeBytesPerSecond: 3_145_728,
            totalBytes: 1_099_511_627_776
        )
        let network = SystemMetricsSnapshot.Network(
            uploadBytesPerSecond: 131_072,
            downloadBytesPerSecond: 1_048_576,
            localIPAddresses: ["192.0.2.10", "2001:db8::10"],
            publicIPAddress: "198.51.100.10",
            interfaceNames: (1...16).map { "virtual-interface-name-\($0)-long" }
        )
        let longSystem = SystemMetricsSnapshot(
            capturedAt: capturedAt, cpu: cpu, memory: system.memory, disks: [disk], network: network,
            battery: system.battery, availability: system.availability
        )
        return CombinedUsageSnapshot(
            system: longSystem, providers: base.providers, capturedAt: base.capturedAt,
            systemAvailability: base.systemAvailability
        )
    }

    @MainActor
    private static func waitForExportState(
        _ expected: SnapshotExportState,
        actions: SettingsActions
    ) async throws {
        for _ in 0..<200 {
            if actions.exportState == expected { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        try #require(actions.exportState == expected)
    }
}
