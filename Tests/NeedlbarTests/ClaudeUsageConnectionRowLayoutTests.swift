import AppKit
import Foundation
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// The Claude page's Quota group inside the grouped form: its rows hold, and Check now keeps
// one width in both of its states. Everything is synthetic.
@Suite("ClaudeUsageConnectionRowLayout", .serialized, .mainActorHangGuard)
@MainActor
struct ClaudeUsageConnectionRowLayoutTests {
    private static let now = Date(timeIntervalSince1970: 1_790_755_200)
    /// The detail pane of the 720 point window: 720 less the 200 point sidebar and its divider.
    private static let detailWidth: CGFloat = 519

    @Test func checkNowKeepsOneWidthWhileItChecks() throws {
        let idle = try Self.checkNowWidth(inFlight: false)
        let checking = try Self.checkNowWidth(inFlight: true)
        #expect(abs(idle - checking) < 0.5, "Check now \(idle) pt, Checking… \(checking) pt")
    }

    @Test func theQuotaGroupDrawsInBothAppearancesInEveryState() throws {
        let cases: [(String, ProviderSnapshot)] = [
            ("last known", try Self.lastKnownSnapshot()),
            ("fresh", try Self.freshSnapshot()),
            ("unavailable", Self.unavailableSnapshot()),
        ]
        for (name, snapshot) in cases {
            let (settings, defaultsName, defaults) = try Self.settings(snapshot: snapshot)
            defer { defaults.removePersistentDomain(forName: defaultsName) }
            for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                let bitmap = try SettingsRendering.bitmap(
                    settings.hostedClaudeQuotaForm(height: 520),
                    size: NSSize(width: Self.detailWidth, height: 520), appearance: appearance)
                #expect(SettingsRendering.hasInk(bitmap), "\(name) \(appearance.rawValue)")
            }
        }
    }

    @Test func aLongLastKnownReasonWrapsWholeInTheDetailWidth() throws {
        let (settings, defaultsName, defaults) = try Self.settings(snapshot: Self.lastKnownSnapshot())
        defer { defaults.removePersistentDomain(forName: defaultsName) }
        try AccessibilityHostedView(settings.hostedClaudeQuotaForm(), width: Self.detailWidth) { hosted in
            let texts = hosted.staticTexts
            #expect(texts.contains("Could not update quota"), "\(texts)")
            #expect(texts.contains("Fable weekly"), "\(texts)")
            #expect(texts.contains("47% · Last known"), "\(texts)")
        }
    }

    // MARK: - Fixtures

    private static func checkNowWidth(inFlight: Bool) throws -> CGFloat {
        let (settings, defaultsName, defaults) = try Self.settings(
            snapshot: Self.freshSnapshot(), inFlight: inFlight)
        defer { defaults.removePersistentDomain(forName: defaultsName) }
        var width: CGFloat = 0
        let title = inFlight ? "Checking…" : "Check now"
        try AccessibilityHostedView(settings.hostedClaudeQuotaForm(), width: Self.detailWidth) { hosted in
            width = try #require(hosted.frame(role: "AXButton", label: title), "\(hosted.buttons)").width
        }
        return width
    }

    private static func settings(
        snapshot: ProviderSnapshot, inFlight: Bool = false
    ) throws -> (SettingsView, String, UserDefaults) {
        let defaultsName = "ClaudeConnectionCardLayout.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: defaultsName))
        let configuration = ModuleConfiguration(defaults: defaults)
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        let presentation = SettingsClaudeQuotaPresentation(snapshot: CombinedUsageSnapshot(
            system: nil, providers: [snapshot], capturedAt: now, systemAvailability: [:]
        ), now: now)
        let actions = SettingsActions(claudeCheckNow: {})
        if inFlight {
            actions.recordClaudeCheckEvent(ClaudeCheckInFlightTests.event(UUID(), .started))
        }
        let view = SettingsView(
            configuration: configuration,
            actions: actions,
            notificationPreferences: preferences,
            notificationService: QuotaNotificationService(store: ProviderSnapshotStore(), preferences: preferences),
            openCursorSpending: {},
            claudeQuotaPresentation: presentation
        )
        return (view, defaultsName, defaults)
    }

    private static func windows() throws -> [QuotaWindow] {
        try [
            QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68, resetsAt: now.addingTimeInterval(3_600)),
            QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 53, resetsAt: now.addingTimeInterval(604_800)),
            QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 53, resetsAt: now.addingTimeInterval(604_800)),
        ]
    }

    private static func lastKnownSnapshot() throws -> ProviderSnapshot {
        let lastSuccess = now.addingTimeInterval(-86_400)
        return ProviderSnapshot(
            provider: .claude, usage: nil, quota: QuotaSnapshot(windows: try windows()),
            usageStatus: .unavailable,
            quotaStatus: .error(message: "fixture only", lastSuccessfulAt: lastSuccess),
            updatedAt: now, claudeQuotaFailureReason: .couldNotUpdateQuota, quotaLastSuccessfulAt: lastSuccess)
    }

    private static func freshSnapshot() throws -> ProviderSnapshot {
        ProviderSnapshot(
            provider: .claude, usage: nil, quota: QuotaSnapshot(windows: try windows()),
            usageStatus: .unavailable, quotaStatus: .fresh, updatedAt: now, quotaLastSuccessfulAt: now)
    }

    private static func unavailableSnapshot() -> ProviderSnapshot {
        ProviderSnapshot(
            provider: .claude, usage: nil, quota: nil, usageStatus: .unavailable,
            quotaStatus: .error(message: "fixture only", lastSuccessfulAt: nil), updatedAt: now,
            claudeQuotaFailureReason: .couldNotUpdateQuota)
    }
}
