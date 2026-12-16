import Foundation
import NeedlbarCore
import SwiftUI
import Testing
@testable import NeedlbarApp

// The "Checking…" state of Check now, derived from the quota attempt events.
// Everything is synthetic: events are built by hand and nothing here runs
// `claude`, touches credentials, or starts a refresh.
@Suite("ClaudeCheckInFlight", .serialized, .mainActorHangGuard)
@MainActor
struct ClaudeCheckInFlightTests {
    static let now = ClaudeCheckNowActionTests.now

    // MARK: - The action

    @Test func theActionCarriesTheFlagAndKeepsItsTitle() {
        #expect(!ClaudeCheckNowAction.checkNow.isInFlight)
        let busy = ClaudeCheckNowAction.checkNow(isInFlight: true)
        #expect(busy.isInFlight)
        #expect(busy.title == "Check now")
        #expect(busy.inFlightTitle == "Checking…")
        #expect(busy != .checkNow)
        #expect(ClaudeCheckNowAction.checkNow(isInFlight: false) == .checkNow)
    }

    // MARK: - Model

    @Test func thePresentationMarksOnlyTheClaudeActionInFlight() throws {
        let snapshot = ClaudeCheckNowActionTests.combined(try ClaudeCheckNowActionTests.claude(reason: nil, statusLine: nil))
        let configuration = ClaudeCheckNowActionTests.dashboardConfiguration()
        let idle = SystemDashboardPresentation(snapshot: snapshot, configuration: configuration, now: Self.now)
        #expect(idle.ai.first { $0.provider == .claude }?.checkNowAction?.isInFlight == false)
        let busy = SystemDashboardPresentation(
            snapshot: snapshot, configuration: configuration, claudeCheckInFlight: true, now: Self.now)
        #expect(busy.ai.first { $0.provider == .claude }?.checkNowAction == .checkNow(isInFlight: true))
        #expect(busy.ai.filter { $0.checkNowAction != nil }.map(\.provider) == [.claude])
    }

    @Test func theModelKeepsTheFlagAcrossUpdatesAndReprojection() throws {
        let snapshot = ClaudeCheckNowActionTests.combined(try ClaudeCheckNowActionTests.claude(reason: nil, statusLine: nil))
        let configuration = ClaudeCheckNowActionTests.dashboardConfiguration()
        func flag(_ model: SystemDashboardModel) -> Bool? {
            model.presentation.ai.first { $0.provider == .claude }?.checkNowAction?.isInFlight
        }
        let model = SystemDashboardModel(snapshot: snapshot, configuration: configuration, claudeCheckInFlight: true)
        #expect(flag(model) == true)
        model.reproject(at: Self.now.addingTimeInterval(1))
        #expect(flag(model) == true, "the one-second tick must not drop it")
        model.update(
            snapshot: snapshot, configuration: configuration, claudeAutomaticChecksOff: false, claudeCheckInFlight: true, loginStates: [:])
        model.reproject(at: Self.now.addingTimeInterval(2))
        #expect(flag(model) == true)
        model.update(snapshot: snapshot, configuration: configuration, claudeAutomaticChecksOff: false, claudeCheckInFlight: false, loginStates: [:])
        model.reproject(at: Self.now.addingTimeInterval(3))
        #expect(flag(model) == false)
    }

    // MARK: - SettingsActions

    @Test func actionsFollowTheAttemptEventsAndIgnoreAStaleOne() {
        let actions = SettingsActions()
        let a = UUID(), b = UUID()
        #expect(!actions.claudeCheckInFlight)
        actions.recordClaudeCheckEvent(Self.event(a, .started))
        #expect(actions.claudeCheckInFlight)
        actions.recordClaudeCheckEvent(Self.event(b, .started))
        actions.recordClaudeCheckEvent(Self.event(a, .completed))
        #expect(actions.claudeCheckInFlight, "a stale completion does not clear the newer attempt")
        actions.recordClaudeCheckEvent(Self.event(b, .invalidated))
        #expect(!actions.claudeCheckInFlight)
    }

    @Test func actionsConsumeTheEventStreamInOrderOnTheMainActor() async {
        let (stream, continuation) = AsyncStream<QuotaAttemptEvent>.makeStream()
        let actions = SettingsActions(claudeCheckEvents: stream)
        let id = UUID()
        continuation.yield(Self.event(id, .started))
        #expect(await Self.eventually { actions.claudeCheckInFlight })
        continuation.yield(Self.event(id, .completed))
        #expect(await Self.eventually { !actions.claudeCheckInFlight })
        continuation.finish()
    }

    @Test func theFullInitAlsoTakesTheStream() async {
        let (stream, continuation) = AsyncStream<QuotaAttemptEvent>.makeStream()
        let actions = SettingsActions(
            loginCoordinator: ProviderLoginCoordinator(refreshQuota: { _ in false }),
            snapshotExportController: SnapshotExportController(
                captureSource: ProviderSnapshotStore(), savePanelPresenter: NoSavePanel(),
                coreExportAction: DefaultCoreExportAction(), captureClock: Date.init),
            claudeCheckEvents: stream)
        continuation.yield(Self.event(UUID(), .started))
        #expect(await Self.eventually { actions.claudeCheckInFlight })
        continuation.finish()
    }

    @Test func anOffMainBurstOfEventsArrivesInOrderWithoutLosingAFlip() async {
        let (stream, continuation) = AsyncStream<QuotaAttemptEvent>.makeStream()
        let actions = SettingsActions(claudeCheckEvents: stream)
        var values: [Bool] = []
        let sink = actions.$claudeCheckInFlight.sink { values.append($0) }
        defer { sink.cancel() }
        let pairs = 200
        var events: [QuotaAttemptEvent] = []
        for _ in 0 ..< pairs {
            let id = UUID()
            events.append(Self.event(id, .started))
            events.append(Self.event(id, .completed))
        }
        events.append(Self.event(UUID(), .started))
        let burst = events
        let producer = Task.detached {
            for event in burst { continuation.yield(event) }
            continuation.finish()
        }
        await producer.value
        #expect(await Self.eventually { values.count == 2 * pairs + 2 })
        // The initial false, then a true and a false per pair, then the last true.
        let expected = (0 ..< 2 * pairs + 2).map { $0 % 2 == 1 }
        #expect(values == expected)
        #expect(values.last == true)
        #expect(actions.claudeCheckInFlight)
    }

    @Test func theActionsAreFreedAtOnceAndLateEventsAreHarmless() async {
        let (stream, continuation) = AsyncStream<QuotaAttemptEvent>.makeStream()
        var actions: SettingsActions? = SettingsActions(claudeCheckEvents: stream)
        weak var weakActions = actions
        #expect(weakActions != nil)
        actions = nil
        #expect(weakActions == nil, "the consumer task must not keep the actions alive")
        continuation.yield(Self.event(UUID(), .started))
        continuation.finish()
        try? await Task.sleep(for: .milliseconds(50))
        #expect(weakActions == nil)
    }

    @Test func aClickDoesNotSetTheFlagItself() {
        let actions = SettingsActions(claudeCheckNow: {})
        actions.checkClaudeNow()
        #expect(!actions.claudeCheckInFlight, "only an event sets it, so a refused request cannot stick")
    }

    // MARK: - Dashboard view

    @Test func theDashboardShowsCheckingAndDisablesTheButtonWhileInFlight() throws {
        for metric in [AIProviderDisplayMetric.remaining, .usage] {
            try Self.hostedDashboard(inFlight: true, metric: metric) { hosted, counts in
                #expect(hosted.buttons.contains("Checking…"), "\(metric) \(hosted.buttons)")
                #expect(!hosted.buttons.contains("Check now"), "\(metric) \(hosted.buttons)")
                #expect(hosted.isButtonEnabled("Checking…") == false)
                #expect(counts.checks == 0)
            }
            try Self.hostedDashboard(inFlight: false, metric: metric) { hosted, _ in
                #expect(hosted.buttons.contains("Check now"), "\(metric) \(hosted.buttons)")
                #expect(!hosted.buttons.contains("Checking…"))
                #expect(hosted.isButtonEnabled("Check now") == true)
            }
        }
    }

    @Test func settingsShowsCheckingAndDisablesTheButtonWhileInFlight() throws {
        let snapshot = try ClaudeCheckNowActionTests.claude(reason: nil, statusLine: nil)
        let actions = SettingsActions(claudeCheckNow: {})
        actions.recordClaudeCheckEvent(Self.event(UUID(), .started))
        try Self.hostedSettingsRow(snapshot, actions: actions) { hosted in
            #expect(hosted.buttons.contains("Checking…"), "\(hosted.buttons)")
            #expect(!hosted.buttons.contains("Check now"))
            #expect(hosted.isButtonEnabled("Checking…") == false)
        }
        let idle = SettingsActions(claudeCheckNow: {})
        try Self.hostedSettingsRow(snapshot, actions: idle) { hosted in
            #expect(hosted.buttons.contains("Check now"), "\(hosted.buttons)")
            #expect(hosted.isButtonEnabled("Check now") == true)
        }
    }

    // MARK: - Fixtures

    static func event(_ id: UUID, _ phase: QuotaAttemptPhase) -> QuotaAttemptEvent {
        QuotaAttemptEvent(
            id: id, generation: 1, trigger: .manual, phase: phase, startedAt: now,
            completedAt: nil, outcome: nil, directLastSuccessfulAt: nil, failureAttemptAt: nil,
            fiveHourSource: .unavailable, sevenDaySource: .unavailable, fableSource: .unavailable,
            fiveHourReceiptAt: nil, sevenDayReceiptAt: nil)
    }

    static func eventually(_ condition: @MainActor () -> Bool) async -> Bool {
        for _ in 0 ..< 200 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }

    private final class Counts { var checks = 0 }

    private static func hostedDashboard(
        inFlight: Bool, metric: AIProviderDisplayMetric,
        body: (AccessibilityHostedView, Counts) throws -> Void
    ) throws {
        let counts = Counts()
        let layout = SystemDashboardPopoverLayout(height: 900)
        layout.quotaDetailsExpanded = true
        let model = SystemDashboardModel(
            snapshot: ClaudeCheckNowActionTests.combined(
                try ClaudeCheckNowActionTests.claude(reason: .couldNotUpdateQuota, statusLine: nil)),
            configuration: ClaudeCheckNowActionTests.dashboardConfiguration(metric: metric),
            claudeCheckInFlight: inFlight)
        let view = SystemDashboardPopoverView(
            model: model, layout: layout, onClaudeCheckNow: { counts.checks += 1 })
        try AccessibilityHostedView(view, body: { try body($0, counts) })
    }

    private static func hostedSettingsRow(
        _ snapshot: ProviderSnapshot, actions: SettingsActions,
        body: (AccessibilityHostedView) throws -> Void
    ) throws {
        let name = "ClaudeCheckInFlight.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        let row = SettingsView(
            configuration: ModuleConfiguration(defaults: defaults),
            actions: actions,
            notificationPreferences: preferences,
            notificationService: QuotaNotificationService(store: ProviderSnapshotStore(), preferences: preferences),
            openCursorSpending: {},
            openClaudeUsage: { true },
            claudeQuotaPresentation: SettingsClaudeQuotaPresentation(
                snapshot: ClaudeCheckNowActionTests.combined(snapshot), now: now)
        ).hostedClaudeQuotaForm()
        try AccessibilityHostedView(row, width: 520, body: body)
    }
}

@MainActor
private final class NoSavePanel: SavePanelPresenter {
    func selectDestination(defaultFilename _: String) -> URL? { nil }
}
