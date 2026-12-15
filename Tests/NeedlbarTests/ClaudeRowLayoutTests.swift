import AppKit
import Foundation
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// The compact Claude row as it is drawn (spec 2026-12-01 "calmer Claude row" §4
// to §6 and §9). The real SwiftUI view is hosted and read through its
// accessibility tree. The open dashboard projects at the wall clock, so every
// fixture is built against it. Everything is synthetic: nothing here runs
// `claude` or opens a page. The closures count calls and stop there.
@Suite(.serialized, .mainActorHangGuard)
@MainActor
struct ClaudeRowLayoutTests {
    typealias Fixtures = ClaudeRowPlacementTests
    typealias Row = SystemDashboardPresentation.AIProvider

    static let checkNow = "Check now"
    static let turnOn = "Turn on"
    static let usageLink = "View Claude usage"
    static let checkBalance = "Check balance in Claude API"
    static let retry = "Retry opening Claude API billing page"
    static let usageFailure = "Couldn't open Claude usage. Try again."
    static let billingFailure = "Couldn't open billing page. Try again."

    // MARK: - Where the controls are

    @Test func aCurrentRowShowsNoControlsWhileDetailsAreClosed() throws {
        try Self.hosted(try Fixtures.claude(now: Date()), expanded: false, apiBillingLink: true) { hosted, _, row in
            #expect(!row.checkNowOnRow)
            for title in [Self.checkNow, Self.turnOn, Self.usageLink, Self.checkBalance] {
                #expect(!hosted.buttons.contains(title), "\(title) \(hosted.buttons)")
            }
            #expect(!hosted.staticTexts.contains("Claude API"), "\(hosted.staticTexts)")
            #expect(Self.index(hosted) { $0.role == "AXDisclosureTriangle" && $0.label == "Quota details" } != nil)
        }
    }

    @Test func openDetailsHoldCheckNowTheUsageLinkAndTheAPILink() throws {
        try Self.hosted(try Fixtures.claude(now: Date()), expanded: true, apiBillingLink: true) { hosted, counts, _ in
            for title in [Self.checkNow, Self.usageLink, Self.checkBalance] {
                #expect(hosted.buttons.filter { $0 == title }.count == 1, "\(title) \(hosted.buttons)")
            }
            // The text lines first, then the controls in the order of spec §5.
            let lastChecked = try #require(Self.index(hosted) { $0.value.hasPrefix("Last checked ") })
            let check = try #require(Self.index(hosted) { $0.label == Self.checkNow })
            let usage = try #require(Self.index(hosted) { $0.label == Self.usageLink })
            let balance = try #require(Self.index(hosted) { $0.label == Self.checkBalance })
            #expect(lastChecked < check)
            #expect(check < usage)
            #expect(usage < balance)

            try hosted.press(Self.checkNow)
            #expect(counts.checks == 1)
            #expect(counts.usage == 0)
            try hosted.press(Self.usageLink)
            #expect(counts.usage == 1)
            try hosted.press(Self.checkBalance)
            #expect(counts.billing == 1)
            #expect(counts.checks == 1, "each control reaches its own closure only")
            #expect(counts.turnOns == 0)
            #expect(counts.others == 0)
        }
    }

    @Test func theQuotaDetailsDisclosureIsWiderThanItsTriangle() throws {
        try Self.hosted(try Fixtures.claude(now: Date()), expanded: false, apiBillingLink: true) { hosted, _, _ in
            let frame = try #require(hosted.frame(role: "AXDisclosureTriangle", label: "Quota details"))
            // The label is the target, not only the triangle (about 8 pt wide).
            #expect(frame.width >= 70, "the disclosure is \(frame.width) pt wide")
        }
    }

    @Test func settingTheQuotaDetailsToItsCurrentValueReportsNoChange() {
        let layout = SystemDashboardPopoverLayout(height: 900)
        #expect(layout.setQuotaDetailsExpanded(true))
        #expect(layout.quotaDetailsExpanded)
        #expect(!layout.setQuotaDetailsExpanded(true))
        #expect(layout.quotaDetailsExpanded)
        #expect(layout.setQuotaDetailsExpanded(false))
        #expect(!layout.quotaDetailsExpanded)
    }

    @Test func onlyTheDisclosureCarriesTheQuotaDetailsHint() throws {
        try Self.hosted(try Fixtures.claude(now: Date()), expanded: true, apiBillingLink: true) { hosted, _, _ in
            // Other rows carry their own help (a tooltip), so look for this hint.
            let helped = hosted.items.filter { $0.help.contains("when quota was checked") }
            #expect(helped.count == 1, "\(helped.map { "\($0.role)|\($0.label)|\($0.help)" })")
            #expect(helped.first?.role == "AXDisclosureTriangle", "\(helped)")
            #expect(helped.first?.label == "Quota details", "\(helped)")
            for title in [Self.checkNow, Self.usageLink, Self.checkBalance] {
                let item = try #require(Self.index(hosted) { $0.label == title }.map { hosted.items[$0] })
                #expect(item.help.isEmpty, "\(title) carries help: \(item.help)")
            }
        }
    }

    @Test func everyStateShowsExactlyOneCheckNowAndOneUsageLink() async throws {
        for state in try Self.states(now: Date()) {
            for checksOff in [false, true] {
                try Self.hosted(state.claude, checksOff: checksOff, expanded: true) { hosted, _, _ in
                    #expect(hosted.buttons.filter { $0 == Self.checkNow }.count == 1,
                            "\(state.name) off=\(checksOff) \(hosted.buttons)")
                    #expect(hosted.buttons.filter { $0 == Self.usageLink }.count == 1,
                            "\(state.name) off=\(checksOff) \(hosted.buttons)")
                }
                // Hosting holds the main actor; let tests in other suites take a turn.
                await Task.yield()
            }
        }
    }

    @Test func checkNowIsOnTheRowExactlyWhenTheModelSaysSo() async throws {
        for state in try Self.states(now: Date()) {
            for checksOff in [false, true] {
                try Self.hosted(state.claude, checksOff: checksOff, expanded: false) { hosted, _, row in
                    let name = "\(state.name) off=\(checksOff) \(hosted.buttons)"
                    #expect(hosted.buttons.contains(Self.checkNow) == row.checkNowOnRow, "\(name)")
                    #expect(hosted.buttons.contains(Self.turnOn) == checksOff, "\(name)")
                    #expect(hosted.staticTexts.contains("Automatic checks are off.") == checksOff, "\(name)")
                    // The headline keeps its usage button exactly as before.
                    #expect(hosted.buttons.contains(Self.usageLink) == !row.claudeUsageLinkInDetails, "\(name)")
                }
                await Task.yield()
            }
        }
    }

    @Test func aRowThatNeedsACheckStillRunsItFromTheRow() throws {
        let now = Date()
        let failed = try Fixtures.claude(
            age: 3_600, status: .error(message: "failed", lastSuccessfulAt: now.addingTimeInterval(-3_600)),
            reason: .couldNotUpdateQuota, now: now)
        try Self.hosted(failed, expanded: false) { hosted, counts, _ in
            try hosted.press(Self.checkNow)
            #expect(counts.checks == 1)
            #expect(counts.usage == 0)
            #expect(counts.others == 0)
        }
    }

    // MARK: - Failed opens

    @Test func aFailedUsageOpenShowsItsMessageUnderTheLinkThatFailed() throws {
        let now = Date()
        // The link is inside the details: so is the message.
        try Self.hosted(
            try Fixtures.claude(now: now), expanded: true, apiBillingLink: true, linksOpen: false
        ) { hosted, counts, _ in
            #expect(!hosted.staticTexts.contains(Self.usageFailure))
            try hosted.press(Self.usageLink)
            #expect(counts.usage == 1)
            #expect(hosted.staticTexts.filter { $0 == Self.usageFailure }.count == 1, "\(hosted.staticTexts)")
            let link = try #require(Self.index(hosted) { $0.label == Self.usageLink })
            let message = try #require(Self.index(hosted) { $0.value == Self.usageFailure })
            let api = try #require(Self.index(hosted) { $0.value == "Claude API" })
            #expect(link < message)
            #expect(message < api)
        }
        // The link is on the action line: the message stays on the row, under that line and so
        // before the details.
        try Self.hosted(try Fixtures.claude(age: 3_600, now: now), expanded: true, linksOpen: false) { hosted, _, _ in
            try hosted.press(Self.usageLink)
            #expect(hosted.staticTexts.filter { $0 == Self.usageFailure }.count == 1, "\(hosted.staticTexts)")
            let message = try #require(Self.index(hosted) { $0.value == Self.usageFailure })
            let link = try #require(Self.index(hosted) { $0.label == Self.usageLink })
            let lastChecked = try #require(Self.index(hosted) { $0.value.hasPrefix("Last checked ") })
            #expect(link < message)
            #expect(message < lastChecked)
        }
    }

    @Test func aFailedBillingOpenShowsItsMessageAndRetryInsideDetails() throws {
        try Self.hosted(
            try Fixtures.claude(now: Date()), expanded: true, apiBillingLink: true, linksOpen: false
        ) { hosted, counts, _ in
            try hosted.press(Self.checkBalance)
            #expect(counts.billing == 1)
            #expect(hosted.staticTexts.filter { $0 == Self.billingFailure }.count == 1, "\(hosted.staticTexts)")
            #expect(hosted.buttons.filter { $0 == Self.retry }.count == 1, "\(hosted.buttons)")
            let disclosure = try #require(Self.index(hosted) { $0.role == "AXDisclosureTriangle" })
            let balance = try #require(Self.index(hosted) { $0.label == Self.checkBalance })
            let message = try #require(Self.index(hosted) { $0.value == Self.billingFailure })
            let retry = try #require(Self.index(hosted) { $0.label == Self.retry })
            #expect(disclosure < balance)
            #expect(balance < message)
            #expect(message < retry)
            try hosted.press(Self.retry)
            #expect(counts.billing == 2)
            #expect(counts.checks == 0)
            #expect(counts.usage == 0)
        }
    }

    // MARK: - Height

    @Test func failuresInsideDetailsChangeTheOpenHeightAndNotTheClosedOne() throws {
        let now = Date()
        var billingFailed = DashboardAPIBillingLinkState()
        billingFailed.recordOpenResult(false, for: .claude)
        var usageFailed = DashboardClaudeUsageLinkState()
        usageFailed.recordOpenResult(false)

        let current = Self.model(try Fixtures.claude(now: now), apiBillingLink: true)
        let closed = try Self.height(current, expanded: false)
        let open = try Self.height(current, expanded: true)
        #expect(open > closed)
        #expect(try Self.height(current, expanded: false, billing: billingFailed) == closed)
        #expect(try Self.height(current, expanded: false, usage: usageFailed) == closed)
        #expect(try Self.height(current, expanded: true, billing: billingFailed) > open)
        #expect(try Self.height(current, expanded: true, usage: usageFailed) > open)

        // While the headline holds the usage link its failure is on the row.
        let aged = Self.model(try Fixtures.claude(age: 3_600, now: now), apiBillingLink: true)
        let agedClosed = try Self.height(aged, expanded: false)
        #expect(try Self.height(aged, expanded: false, usage: usageFailed) > agedClosed)
        #expect(try Self.height(aged, expanded: false, billing: billingFailed) == agedClosed)
    }

    @Test func aRowThatNeedsACheckIsTallerThanOneThatDoesNot() throws {
        let now = Date()
        let aged = try Self.height(Self.model(try Fixtures.claude(age: 3_600, now: now)), expanded: false)
        let failed = try Self.height(Self.model(try Fixtures.claude(
            age: 3_600, status: .error(message: "failed", lastSuccessfulAt: now.addingTimeInterval(-3_600)),
            reason: .claudeCodeCheckFailed, now: now)), expanded: false)
        let off = try Self.height(
            Self.model(try Fixtures.claude(age: 3_600, now: now), checksOff: true), expanded: false)
        #expect(failed > aged, "Check now takes a line, and the reason another")
        #expect(off > aged, "the checks-off caption takes one beside Check now")
        #expect(failed > off, "a failure takes the reason and its recovery line on top of the Check now row")
    }

    // MARK: - Fable

    @Test func fableSharesTheCaptionLineAndIsSpokenWithItsState() throws {
        let now = Date()
        let cases: [(String, ProviderSnapshot, String)] = [
            ("current", try Fixtures.claude(now: now), "8% remaining"),
            ("aged", try Fixtures.claude(age: 3_600, now: now), "8% remaining, last known"),
            ("no Fable value", try Fixtures.claude(fable: false, now: now), "unavailable"),
        ]
        for (name, snapshot, spoken) in cases {
            try Self.hosted(snapshot, expanded: false) { hosted, _, row in
                #expect(row.fable?.placement == .captionLine, "\(name)")
                let fable = hosted.items.filter { $0.label == "Fable" }
                #expect(fable.map(\.value) == [spoken], "\(name) \(hosted.items)")
                #expect(fable.first?.role == "AXStaticText", "\(name)")
                // No line of its own: that form is a plain "Fable" text.
                #expect(!hosted.staticTexts.contains("Fable"), "\(name) \(hosted.staticTexts)")
                // It sits on the caption line, after the row's summary and above the disclosure.
                let caption = try #require(Self.index(hosted) { $0.label == "Claude" })
                let shared = try #require(Self.index(hosted) { $0.label == "Fable" })
                let disclosure = try #require(Self.index(hosted) { $0.role == "AXDisclosureTriangle" })
                #expect(caption < shared, "\(name)")
                #expect(shared < disclosure, "\(name)")
            }
        }
    }

    @Test func fableKeepsALineOfItsOwnWhenItsStateDiffersAndSitsAboveTheControls() throws {
        let now = Date()
        let beside = try Fixtures.claude(age: 3_600, statusLine: Fixtures.recentStatusLine(now: now), now: now)
        try Self.hosted(beside, checksOff: true, expanded: false) { hosted, _, row in
            #expect(row.fable?.placement == .ownLine)
            #expect(!hosted.items.contains { $0.label == "Fable" }, "\(hosted.items)")
            #expect(hosted.staticTexts.filter { $0 == "Fable" }.count == 1, "\(hosted.staticTexts)")
            #expect(hosted.staticTexts.contains("Last known · Stale"), "\(hosted.staticTexts)")
            // Values come before controls.
            let fable = try #require(Self.index(hosted) { $0.value == "Fable" })
            let caption = try #require(Self.index(hosted) { $0.value == "Automatic checks are off." })
            let check = try #require(Self.index(hosted) { $0.label == Self.checkNow })
            #expect(fable < caption)
            #expect(caption < check)
        }
    }

    @Test func fableDropsToItsOwnLineWhenTheCaptionLeavesNoRoom() throws {
        let now = Date()
        let long = try Fixtures.claude(
            age: 3_600, status: .requiresAuthentication, usageStatus: .stale(lastSuccessfulAt: now), now: now)
        let row = try #require(Self.model(long).presentation.ai.first { $0.provider == .claude })
        // The two abnormal streams are one mark after the name, not text on the caption line.
        #expect(row.statusText == "Usage stale · Quota sign-in required")
        #expect(row.mark == .status("Usage stale · Quota sign-in required"))
        #expect(row.fable?.placement == .captionLine, "the model still asks for the caption line")
        let line = QuotaCaptionLine(provider: row)
        let status = try #require(row.fable?.compactStatusText)
        // Room for both: Fable shares the caption line.
        try AccessibilityHostedView(line, width: 288) { hosted in
            #expect(hosted.items.contains { $0.label == "Fable" }, "\(hosted.items)")
        }
        // Room for neither form of the caption beside it: Fable has a line of its own, under the caption.
        try AccessibilityHostedView(line, width: 150) { hosted in
            #expect(!hosted.items.contains { $0.label == "Fable" }, "\(hosted.items)")
            #expect(hosted.staticTexts.filter { $0 == "Fable" }.count == 1, "\(hosted.staticTexts)")
            // Its state is the caption's, so the dropped line repeats none of it.
            #expect(!hosted.staticTexts.contains(status), "\(hosted.staticTexts)")
            #expect(!hosted.staticTexts.contains { $0.contains("Authentication required") }, "\(hosted.staticTexts)")
        }
        // The measuring host makes the same choice, so the panel is sized for it.
        func height(_ width: CGFloat) -> CGFloat {
            NSHostingView(rootView: line.frame(width: width, alignment: .leading)).fittingSize.height
        }
        #expect(height(150) > height(288))
    }

    @Test func theLongestCaptionAndFableShareOneLineAt288() throws {
        let now = Date()
        // "Session · resets in 12h · checked 19m ago": the longest caption a current reading builds.
        let snapshot = ProviderSnapshot(
            provider: .claude, usage: nil,
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 28, resetsAt: now.addingTimeInterval(12.5 * 3_600)),
                try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 19, resetsAt: now.addingTimeInterval(4 * 86_400)),
                try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 46, resetsAt: now.addingTimeInterval(3 * 86_400)),
            ]),
            usageStatus: .fresh, quotaStatus: .fresh, updatedAt: now.addingTimeInterval(-19 * 60),
            quotaLastSuccessfulAt: now.addingTimeInterval(-19 * 60))
        let row = try #require(Self.model(snapshot).presentation.ai.first { $0.provider == .claude })
        #expect(row.rowCaption.hasPrefix("Session · resets in 12h · checked "), "\(row.rowCaption)")
        try AccessibilityHostedView(QuotaCaptionLine(provider: row), width: 288) { hosted in
            #expect(hosted.items.contains { $0.label == "Fable" }, "\(hosted.items)")
            #expect(hosted.items.contains { $0.label == "Fable" && $0.role == "AXStaticText" })
        }
    }

    @Test func theStatusBesideAFailureCaptionIsSetApartFromTheReason() throws {
        let now = Date()
        let snapshot = try Fixtures.claude(
            reason: .claudeCodeNotInstalled, fable: false, hasQuota: false,
            usageStatus: .stale(lastSuccessfulAt: now), now: now)
        try Self.hosted(snapshot, expanded: false) { hosted, _, row in
            let reason = try #require(row.compactQuotaLabelTone == nil ? nil : row.compactQuotaLabel)
            let status = try #require(row.statusText)
            #expect(!row.statusShowsSymbolBesideCaption, "the caption's symbol leads its line")
            // The status is the mark after the name; the reason is the caption on the line below.
            #expect(row.mark == .status(status))
            #expect(row.rowCaption == reason)
            // VoiceOver hears the reason, then the status, as one summary: not twice, and not run together.
            let summary = try #require(hosted.items.first { $0.label == "Claude" }, "\(hosted.items)")
            #expect(summary.value == "\(reason), \(status)", "\(summary.value)")
            #expect(reason != status)
            #expect(!hosted.staticTexts.contains("·"), "the separator is decoration: \(hosted.staticTexts)")
        }
    }

    @Test func sharingTheCaptionLineKeepsTheRowTheSameHeightAsItAges() throws {
        let now = Date()
        let current = try Self.height(Self.model(try Fixtures.claude(now: now)), expanded: false)
        let aged = try Self.height(Self.model(try Fixtures.claude(age: 3_600, now: now)), expanded: false)
        let noFable = try Self.height(Self.model(try Fixtures.claude(fable: false, now: now)), expanded: false)
        let beside = try Self.height(Self.model(try Fixtures.claude(
            age: 3_600, statusLine: Fixtures.recentStatusLine(now: now), now: now)), expanded: false)
        #expect(aged == current, "no line comes or goes when a reading turns last known")
        #expect(noFable == current)
        #expect(beside > current, "a Fable line of its own costs one line")
    }

    // MARK: - Another metric

    @Test func theRowForAnotherMetricKeepsItsControlsAndHasNoDisclosure() throws {
        try Self.hosted(
            try Fixtures.claude(now: Date()), expanded: false, metric: .usage, apiBillingLink: true
        ) { hosted, counts, row in
            #expect(!row.showsCompactClaudeQuota)
            #expect(!row.checkNowOnRow, "the model says details, and this row has none")
            #expect(hosted.buttons.filter { $0 == Self.checkNow }.count == 1, "\(hosted.buttons)")
            #expect(hosted.buttons.filter { $0 == Self.checkBalance }.count == 1, "\(hosted.buttons)")
            #expect(hosted.staticTexts.contains("Claude API"))
            #expect(Self.index(hosted) { $0.role == "AXDisclosureTriangle" } == nil)
            try hosted.press(Self.checkNow)
            #expect(counts.checks == 1)
        }
    }
}

// MARK: - Fixtures

extension ClaudeRowLayoutTests {
    @MainActor
    final class Counts {
        var checks = 0
        var usage = 0
        var billing = 0
        var turnOns = 0
        var others = 0
    }

    /// The states the row can be in, built against `now`.
    static func states(now: Date) throws -> [(name: String, claude: ProviderSnapshot?)] {
        let failed = DataStatus.error(message: "failed", lastSuccessfulAt: now.addingTimeInterval(-3_600))
        var states: [(name: String, claude: ProviderSnapshot?)] = [
            ("current", try Fixtures.claude(now: now)),
            ("aged", try Fixtures.claude(age: 3_600, now: now)),
            ("status line", try Fixtures.claude(
                age: 3_600, statusLine: Fixtures.recentStatusLine(now: now), now: now)),
            ("no reading", try Fixtures.claude(hasQuota: false, now: now)),
            ("no snapshot", nil),
        ]
        // Two reasons stand for all of them here; the model test covers every one.
        for reason in [ClaudeQuotaFailureReason.couldNotUpdateQuota, .planUsageUnavailable] {
            states.append(("\(reason)", try Fixtures.claude(age: 3_600, status: failed, reason: reason, now: now)))
        }
        return states
    }

    static func model(
        _ claude: ProviderSnapshot?,
        checksOff: Bool = false,
        metric: AIProviderDisplayMetric = .remaining,
        apiBillingLink: Bool = false
    ) -> SystemDashboardModel {
        SystemDashboardModel(
            snapshot: Fixtures.combined(claude, now: Date()),
            configuration: Fixtures.configuration(metric: metric, apiBillingLink: apiBillingLink),
            claudeAutomaticChecksOff: checksOff)
    }

    static func hosted(
        _ claude: ProviderSnapshot?,
        checksOff: Bool = false,
        expanded: Bool,
        metric: AIProviderDisplayMetric = .remaining,
        apiBillingLink: Bool = false,
        linksOpen: Bool = true,
        body: (AccessibilityHostedView, Counts, Row) throws -> Void
    ) throws {
        let counts = Counts()
        let layout = SystemDashboardPopoverLayout(height: 900)
        layout.quotaDetailsExpanded = expanded
        let model = Self.model(claude, checksOff: checksOff, metric: metric, apiBillingLink: apiBillingLink)
        let row = try #require(model.presentation.ai.first { $0.provider == .claude })
        let view = SystemDashboardPopoverView(
            model: model,
            layout: layout,
            onShowSettings: { counts.others += 1 },
            onShowAnalytics: { counts.others += 1 },
            onProviderAction: { _ in counts.others += 1 },
            onAPIBillingAction: { _ in counts.billing += 1; return linksOpen },
            onClaudeUsageAction: { counts.usage += 1; return linksOpen },
            onClaudeCheckNow: { counts.checks += 1 },
            onClaudeAutomaticChecksTurnOn: { counts.turnOns += 1 })
        try AccessibilityHostedView(view, body: { try body($0, counts, row) })
    }

    static func height(
        _ model: SystemDashboardModel,
        expanded: Bool,
        billing: DashboardAPIBillingLinkState = .init(),
        usage: DashboardClaudeUsageLinkState = .init()
    ) throws -> CGFloat {
        let layout = SystemDashboardPopoverLayout(height: SystemDashboardPanelSizing.fallbackHeight)
        layout.quotaDetailsExpanded = expanded
        return try #require(SystemDashboardPopoverMeasurement.naturalHeight(
            for: model, layout: layout, billingState: billing, claudeUsageState: usage))
    }

    static func index(
        _ hosted: AccessibilityHostedView, where matches: (AccessibilityHostedView.Item) -> Bool
    ) -> Int? {
        hosted.items.firstIndex(where: matches)
    }
}
