import AppKit
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

/// The footer's keys, sent to the hosted dashboard as real ⌘-key events: ⌘, opens
/// Settings and ⌘Q quits, and neither key does the other's job.
@Suite(.serialized, .mainActorHangGuard)
@MainActor
struct DashboardFooterShortcutTests {
    private final class Counts {
        var settings = 0
        var analytics = 0
        var quits = 0
    }

    private func hosted(_ body: (AccessibilityHostedView, Counts) throws -> Void) throws {
        let counts = Counts()
        let model = SystemDashboardModel(
            snapshot: ClaudeCheckNowActionTests.combined(
                try ClaudeCheckNowActionTests.claude(reason: nil, statusLine: nil)),
            configuration: ClaudeCheckNowActionTests.dashboardConfiguration())
        let view = SystemDashboardPopoverView(
            model: model,
            layout: SystemDashboardPopoverLayout(height: 900),
            onShowSettings: { counts.settings += 1 },
            onShowAnalytics: { counts.analytics += 1 },
            onQuitRequested: { counts.quits += 1 },
            onProviderAction: { _ in },
            onAPIBillingAction: { _ in false },
            onClaudeUsageAction: { true },
            onClaudeCheckNow: {})
        try AccessibilityHostedView(view, body: { try body($0, counts) })
    }

    @Test func commandCommaOpensSettingsAndNothingElse() throws {
        try hosted { hosted, counts in
            #expect(hosted.pressKeyEquivalent(","))
            #expect(counts.settings == 1)
            #expect(counts.quits == 0)
            #expect(counts.analytics == 0)
        }
    }

    @Test func commandQAsksToQuitAndNothingElse() throws {
        try hosted { hosted, counts in
            #expect(hosted.pressKeyEquivalent("q"))
            #expect(counts.quits == 1)
            #expect(counts.settings == 0)
            #expect(counts.analytics == 0)
        }
    }

    @Test func theFooterButtonsKeepTheirTitles() throws {
        try hosted { hosted, _ in
            #expect(hosted.buttons.contains("Settings…"))
            #expect(hosted.buttons.contains("Analytics…"))
            #expect(hosted.buttons.contains("Quit Needlbar"))
        }
    }

    @Test func eachFooterButtonIsAtLeast24PointsHigh() throws {
        try hosted { hosted, _ in
            for title in ["Settings…", "Analytics…", "Quit Needlbar"] {
                let frame = try #require(hosted.frame(role: "AXButton", label: title), "\(title)")
                #expect(frame.height >= 24, "\(title) is \(frame.height) pt high")
            }
        }
    }
}
