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

    @Test func settingsStateMatrixRendersInBothAppearancesAndWindowHeights() throws {
        let fixture = try Self.fixture()
        defer { fixture.cleanup() }
        let states = Self.states
        for height in [SettingsWindowMetrics.defaultHeight, SettingsWindowMetrics.minimumHeight] {
            for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                for (page, tab, label) in states {
                    let bitmap = try SettingsRendering.bitmap(
                        fixture.settings.settingsWindowContent(page: .constant(page), tab: .constant(tab)),
                        size: NSSize(width: SettingsWindowMetrics.contentWidth, height: height),
                        appearance: appearance)
                    #expect(SettingsRendering.hasInk(bitmap), "\(label) \(Int(height)) \(appearance.rawValue)")
                }
            }
        }
        #expect(states.count == 18)
    }

    @Test func layoutAndModulePagesDrawWithMissingAndLongData() throws {
        let missing = try Self.fixture(snapshot: nil)
        defer { missing.cleanup() }
        let long = try Self.fixture(snapshot: Self.longSnapshot())
        defer { long.cleanup() }
        for fixture in [missing, long] {
            for module in [MonitorModuleID.cpu, .memory, .disk, .network] {
                for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                    let bitmap = try SettingsRendering.bitmap(
                        fixture.settings.settingsDetailContent(page: .module(module), tab: .constant(.dashboard)),
                        size: NSSize(width: Self.detailWidth, height: 800), appearance: appearance)
                    #expect(SettingsRendering.hasInk(bitmap), "\(module) \(appearance.rawValue)")
                }
            }
        }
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
