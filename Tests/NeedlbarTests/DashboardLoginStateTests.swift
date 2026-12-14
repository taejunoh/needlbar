import Foundation
import NeedlbarCore
import SwiftUI
import Testing
@testable import NeedlbarApp

// The dashboard's Codex row reads the same sign-in state as Settings. Everything
// is synthetic: no login process runs and nothing is launched.
@Suite("DashboardLoginState", .serialized, .timeLimit(.minutes(1)))
@MainActor
struct DashboardLoginStateTests {
    static let now = ClaudeCheckNowActionTests.now

    // MARK: - Model

    @Test func launchingAndAwaitingBrowserShowAContinueTitleAndDisableTheRow() throws {
        for state in [ProviderLoginState.launching, .awaitingBrowser] {
            let row = try #require(Self.codexRow([.codex: state]))
            #expect(row.loginProgressTitle == "Continue in browser…", "\(state)")
            #expect(row.loginFailureText == nil)
        }
    }

    @Test func refreshingQuotaShowsVerifyingAndDisablesTheRow() throws {
        let row = try #require(Self.codexRow([.codex: .refreshingQuota]))
        #expect(row.loginProgressTitle == "Verifying…")
        #expect(row.loginFailureText == nil)
    }

    @Test func aFailureShowsItsCopyAndKeepsTheButtonEnabled() throws {
        let row = try #require(Self.codexRow([.codex: .failed(.timedOut)]))
        #expect(row.loginProgressTitle == nil, "a nil progress title means the button stays enabled")
        #expect(row.loginFailureText == "Login timed out.")
        #expect(row.action == .browserLogin(title: "Sign in with ChatGPT"))
    }

    @Test func aCancelledSignInShowsNothing() throws {
        let row = try #require(Self.codexRow([.codex: .failed(.cancelled)]))
        #expect(row.loginProgressTitle == nil)
        #expect(row.loginFailureText == nil)
    }

    @Test func idleAndConnectedShowNothing() throws {
        for state in [ProviderLoginState.idle, .connected] {
            let row = try #require(Self.codexRow([.codex: state]))
            #expect(row.loginProgressTitle == nil, "\(state)")
            #expect(row.loginFailureText == nil, "\(state)")
        }
        #expect(try #require(Self.codexRow([:])).loginProgressTitle == nil)
    }

    @Test func theStateAppliesOnlyToARowWhoseActionIsASignIn() throws {
        // Codex with a fresh quota has no sign-in action, so a stale state stays hidden.
        let signedIn = SystemDashboardPresentation(
            snapshot: Self.snapshot(codexQuota: .fresh), configuration: Self.configuration(),
            loginStates: [.codex: .awaitingBrowser, .claude: .awaitingBrowser], now: Self.now)
        let codex = try #require(signedIn.ai.first { $0.provider == .codex })
        #expect(codex.action == nil)
        #expect(codex.loginProgressTitle == nil)
        let claude = try #require(signedIn.ai.first { $0.provider == .claude })
        #expect(claude.loginProgressTitle == nil, "Claude's action opens its usage page")
        #expect(claude.loginFailureText == nil)
    }

    @Test func theModelKeepsTheStatesAcrossUpdatesAndReprojection() throws {
        let snapshot = Self.snapshot(codexQuota: .requiresAuthentication)
        let configuration = Self.configuration()
        func title(_ model: SystemDashboardModel) -> String? {
            model.presentation.ai.first { $0.provider == .codex }?.loginProgressTitle
        }
        let model = SystemDashboardModel(
            snapshot: snapshot, configuration: configuration, loginStates: [.codex: .awaitingBrowser])
        #expect(title(model) == "Continue in browser…")
        model.reproject(at: Self.now.addingTimeInterval(1))
        #expect(title(model) == "Continue in browser…", "the one-second tick must not drop it")
        model.update(
            snapshot: snapshot, configuration: configuration, claudeAutomaticChecksOff: false, claudeCheckInFlight: false,
            loginStates: [.codex: .refreshingQuota])
        model.reproject(at: Self.now.addingTimeInterval(2))
        #expect(title(model) == "Verifying…")
        model.update(snapshot: snapshot, configuration: configuration, claudeAutomaticChecksOff: false, claudeCheckInFlight: false, loginStates: [:])
        #expect(title(model) == nil)
    }

    // MARK: - Shared copy

    @Test func settingsAndTheDashboardShareOneCopyTable() {
        #expect(ProviderLoginCopy.statusLine(for: .idle) == "Sign in opens the provider's browser flow.")
        #expect(ProviderLoginCopy.statusLine(for: .launching) == "Starting sign-in…")
        #expect(ProviderLoginCopy.statusLine(for: .awaitingBrowser) == "Continue sign-in in your browser.")
        #expect(ProviderLoginCopy.statusLine(for: .refreshingQuota) == "Verifying quota…")
        #expect(ProviderLoginCopy.statusLine(for: .connected) == "Connected.")
        let failures: [(ProviderLoginFailure, String)] = [
            (.cliNotInstalled, "CLI not found."), (.launchFailed, "Login could not start."),
            (.cancelled, "Login cancelled."), (.timedOut, "Login timed out."),
            (.providerRejected, "Login incomplete."), (.unsupportedProvider, "Login incomplete."),
            (.verificationFailed, "Could not verify the connection."),
        ]
        for (failure, copy) in failures {
            #expect(ProviderLoginCopy.statusLine(for: .failed(failure)) == copy)
            if failure != .cancelled {
                #expect(ProviderLoginCopy.dashboardFailureLine(for: .failed(failure)) == copy)
            }
        }
        #expect(ProviderLoginCopy.dashboardFailureLine(for: .failed(.cancelled)) == nil)
    }

    // MARK: - View

    @Test func theRowShowsContinueInBrowserDisabledWhileAwaitingTheBrowser() throws {
        try Self.hostedCodexRow([.codex: .awaitingBrowser]) { hosted in
            #expect(hosted.buttons.contains("Continue in browser…"), "\(hosted.buttons)")
            #expect(!hosted.buttons.contains("Sign in with ChatGPT"))
            #expect(hosted.isButtonEnabled("Continue in browser…") == false)
        }
    }

    @Test func theRowShowsContinueInBrowserDisabledWhileLaunching() throws {
        try Self.hostedCodexRow([.codex: .launching]) { hosted in
            #expect(hosted.buttons.contains("Continue in browser…"), "\(hosted.buttons)")
            #expect(!hosted.buttons.contains("Sign in with ChatGPT"))
            #expect(hosted.isButtonEnabled("Continue in browser…") == false)
        }
    }

    @Test func theRowShowsVerifyingDisabledWhileRefreshingTheQuota() throws {
        try Self.hostedCodexRow([.codex: .refreshingQuota]) { hosted in
            #expect(hosted.buttons.contains("Verifying…"), "\(hosted.buttons)")
            #expect(hosted.isButtonEnabled("Verifying…") == false)
        }
    }

    @Test func theRowShowsTheFailureUnderTheCaptionAndKeepsTheButtonEnabled() throws {
        try Self.hostedCodexRow([.codex: .failed(.timedOut)]) { hosted in
            #expect(Self.shows("Login timed out.", in: hosted), "\(hosted.items)")
            #expect(hosted.isButtonEnabled("Sign in with ChatGPT") == true, "\(hosted.buttons)")
        }
    }

    @Test func theRowShowsNoFailureAfterACancelledSignIn() throws {
        try Self.hostedCodexRow([.codex: .failed(.cancelled)]) { hosted in
            #expect(!Self.shows("Login cancelled.", in: hosted), "\(hosted.items)")
            #expect(hosted.isButtonEnabled("Sign in with ChatGPT") == true)
        }
    }

    // MARK: - Fixtures

    static func shows(_ text: String, in hosted: AccessibilityHostedView) -> Bool {
        hosted.items.contains { $0.label.contains(text) || $0.value.contains(text) }
    }

    static func configuration() -> SystemMonitorConfiguration {
        ClaudeCheckNowActionTests.dashboardConfiguration()
    }

    static func snapshot(codexQuota: DataStatus) -> CombinedUsageSnapshot {
        CombinedUsageSnapshot(system: nil, providers: [
            ProviderSnapshot(
                provider: .claude, usage: nil, quota: nil, usageStatus: .unavailable,
                quotaStatus: .unavailable, updatedAt: now),
            ProviderSnapshot(
                provider: .codex, usage: nil, quota: nil, usageStatus: .unavailable,
                quotaStatus: codexQuota, updatedAt: now),
            ProviderSnapshot(
                provider: .cursor, usage: nil, quota: nil, usageStatus: .unavailable,
                quotaStatus: .unavailable, updatedAt: now),
        ], capturedAt: now, systemAvailability: [:])
    }

    static func codexRow(_ states: [ProviderID: ProviderLoginState]) -> SystemDashboardPresentation.AIProvider? {
        SystemDashboardPresentation(
            snapshot: snapshot(codexQuota: .requiresAuthentication), configuration: configuration(),
            loginStates: states, now: now
        ).ai.first { $0.provider == .codex }
    }

    private static func hostedCodexRow(
        _ states: [ProviderID: ProviderLoginState], body: (AccessibilityHostedView) throws -> Void
    ) throws {
        let layout = SystemDashboardPopoverLayout(height: 900)
        let model = SystemDashboardModel(
            snapshot: snapshot(codexQuota: .requiresAuthentication), configuration: configuration(),
            loginStates: states)
        try AccessibilityHostedView(SystemDashboardPopoverView(model: model, layout: layout), body: body)
    }
}
