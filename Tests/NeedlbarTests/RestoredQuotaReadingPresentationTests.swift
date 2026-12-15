import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// How the app's own surfaces show a reading restored from the last launch (spec
// 2026-11-30 §5). No view or model changes for it; these tests pin what the spec
// relies on, including the first use of the `.stale` quota status (§6).
@Suite("RestoredQuotaReadingPresentation")
@MainActor
struct RestoredQuotaReadingPresentationTests {
    private let restoredAt = Date(timeIntervalSince1970: 1_800_000_000)
    /// A minute after the reading: a running app would still call it current.
    private var now: Date { restoredAt.addingTimeInterval(60) }

    private func claudeQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: restoredAt.addingTimeInterval(2 * 3_600)),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: restoredAt.addingTimeInterval(3 * 86_400)),
            try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: restoredAt.addingTimeInterval(3 * 86_400)),
        ])
    }

    private func codexQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: restoredAt.addingTimeInterval(2 * 3_600)),
            try QuotaWindow(id: "codex.secondary", title: "Secondary", usedPercent: 30, resetsAt: restoredAt.addingTimeInterval(3 * 86_400)),
        ])
    }

    private func restored(_ provider: ProviderID, _ quota: QuotaSnapshot) async -> ProviderSnapshot {
        let clock = now
        let store = ProviderSnapshotStore(now: { clock })
        await store.restoreQuota(quota, for: provider, lastSuccessfulAt: restoredAt)
        return await store.snapshot(for: provider)
    }

    private func combined(_ snapshot: ProviderSnapshot, at date: Date) -> CombinedUsageSnapshot {
        CombinedUsageSnapshot(system: nil, providers: [snapshot], capturedAt: date, systemAvailability: [:])
    }

    private func freshDefaults() throws -> UserDefaults {
        let suiteName = "RestoredQuotaReadingPresentationTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    @Test func claudeShowsTheRestoredReadingAsLastKnownOnEverySurface() async throws {
        let snapshot = await restored(.claude, try claudeQuota())
        #expect(snapshot.quotaStatus == .stale(lastSuccessfulAt: restoredAt))

        let popover = ProviderPopoverPresentation(snapshot: snapshot, now: now)
        #expect(popover.quotaIsLastKnown)
        #expect(!popover.hasRecentClaudeQuota)
        #expect(popover.headlineQuotaRemaining == nil)
        #expect(popover.lastKnownQuotaRemaining == "64%")
        #expect(popover.quotaFreshness == .stale)
        #expect(!popover.quotaUnavailable)
        #expect(popover.quotaFailureReasonText == nil)
        #expect(popover.quotaSourceText == "Claude usage")
        #expect(popover.quotaObservationLabel == "Last checked")
        #expect(popover.quotaLastCheckedText != nil)
        #expect(popover.claudeFiveHour?.remaining == "64%")
        #expect(popover.claudeFiveHour?.isLastKnown == true)
        #expect(popover.claudeFiveHour?.observedAt == restoredAt)
        #expect(popover.fableIsLastKnown)
        #expect(popover.fableLastCheckedText != nil)

        let settings = SettingsClaudeQuotaPresentation(snapshot: combined(snapshot, at: now), now: now)
        #expect(settings.value == popover)
        #expect(settings.figure.percent == "64%")
        #expect(settings.figure.isLastKnown)
        #expect(settings.figure.sourceText == "Claude usage")
        #expect(settings.figure.lastCheckedText == popover.quotaLastCheckedText)
        #expect(settings.figure.awaitingText == nil)

        let dashboard = SystemDashboardPresentation(snapshot: combined(snapshot, at: now), configuration: .init(), now: now)
        let row = try #require(dashboard.ai.first { $0.provider == .claude })
        #expect(row.quotaIsLastKnown)
        #expect(row.quotaStatus == .stale)
        #expect(row.statusText == "Stale")
        // A last-known quota is said by the dimmed figure and "Last known", not by an orange word.
        #expect(row.mark == nil)
        #expect(row.figure?.isDimmed == true)
        #expect(row.compactQuotaValue == "64%")
        #expect(row.compactQuotaLabel == "Last known")
        #expect(row.quotaLastCheckedText != nil)
        #expect(row.fable?.isLastKnown == true)
        #expect(row.fable?.remaining == "50%")
    }

    // "As it would in an app that never quit" (spec §2): once an in-session reading
    // has aged past its 20 minutes, the restored one looks exactly the same.
    @Test func aRestoredClaudeReadingLooksLikeAnAgedInSessionOne() async throws {
        let aged = restoredAt.addingTimeInterval(21 * 60)
        let restoredSnapshot = await restored(.claude, try claudeQuota())
        let inSession = ProviderSnapshotStore(now: { aged })
        await inSession.applyQuota(try claudeQuota(), for: .claude, at: restoredAt)
        let inSessionSnapshot = await inSession.snapshot(for: .claude)
        #expect(inSessionSnapshot.quotaStatus == .fresh)

        #expect(ProviderPopoverPresentation(snapshot: restoredSnapshot, now: aged)
            == ProviderPopoverPresentation(snapshot: inSessionSnapshot, now: aged))
        let restoredRow = SystemDashboardPresentation(
            snapshot: combined(restoredSnapshot, at: aged), configuration: .init(), now: aged).ai.first { $0.provider == .claude }
        let inSessionRow = SystemDashboardPresentation(
            snapshot: combined(inSessionSnapshot, at: aged), configuration: .init(), now: aged).ai.first { $0.provider == .claude }
        #expect(restoredRow != nil)
        #expect(restoredRow == inSessionRow)
    }

    @Test func codexShowsTheRestoredReadingAsLastKnownWithItsCheckedTime() async throws {
        let snapshot = await restored(.codex, try codexQuota())
        #expect(snapshot.quotaStatus == .stale(lastSuccessfulAt: restoredAt))

        let popover = ProviderPopoverPresentation(snapshot: snapshot, now: now)
        #expect(popover.quotaFreshness == .stale)
        #expect(popover.freshnessSummary == "Usage: Unavailable · Quota: Stale")
        #expect(!popover.quotaIsLastKnown)
        #expect(popover.lastKnownQuotaRemaining == nil)
        #expect(popover.headlineQuotaRemaining == "70%")
        #expect(popover.quotaWindows.map(\.title) == ["Primary", "Secondary"])
        #expect(!popover.requiresProviderSignIn)
        #expect(popover.authenticationAction == nil)

        let dashboard = SystemDashboardPresentation(snapshot: combined(snapshot, at: now), configuration: .init(), now: now)
        let row = try #require(dashboard.ai.first { $0.provider == .codex })
        #expect(row.value == "70%")
        #expect(row.quotaStatus == .stale)
        #expect(row.statusText == "Stale")
        #expect(row.mark == nil)
        #expect(row.figure?.isDimmed == true)
        #expect(row.quotaIsLastKnown)
        #expect(row.caption == "Last known")
        #expect(row.compactQuotaLabel == "Last known")
        #expect(row.quotaLastKnownRemaining == nil)
        #expect(row.quotaLastCheckedText
            == DateFormatter.localizedString(from: restoredAt, dateStyle: .medium, timeStyle: .short))
        #expect(row.quotaAwaitingText == nil)
    }

    private func afterFailure(
        _ provider: ProviderID, _ quota: QuotaSnapshot, status: DataStatus, restore: Bool
    ) async -> ProviderSnapshot {
        let clock = now
        let store = ProviderSnapshotStore(now: { clock })
        if restore {
            await store.restoreQuota(quota, for: provider, lastSuccessfulAt: restoredAt)
        } else {
            await store.applyQuota(quota, for: provider, at: restoredAt)
        }
        await store.markQuotaFailure(for: provider, status: status, claudeFailureReason: nil, at: now)
        return await store.snapshot(for: provider)
    }

    @Test func aCodexSignInLapseWithAKeptValueStillOffersSignIn() async throws {
        for restore in [true, false] {
            let snapshot = await afterFailure(.codex, try codexQuota(), status: .requiresAuthentication, restore: restore)
            #expect(snapshot.quotaStatus == .error(
                message: DataStatus.authenticationRequiredMessage, lastSuccessfulAt: restoredAt))

            let popover = ProviderPopoverPresentation(snapshot: snapshot, now: now)
            #expect(popover.quotaWindows.count == 2)
            #expect(popover.requiresProviderSignIn)
            #expect(popover.authenticationAction == .browserLogin(title: "Sign in with ChatGPT"))
        }
    }

    @Test func aClaudeSignInLapseWithAKeptValueNeverOffersAProviderSignIn() async throws {
        for restore in [true, false] {
            let snapshot = await afterFailure(.claude, try claudeQuota(), status: .requiresAuthentication, restore: restore)
            let popover = ProviderPopoverPresentation(snapshot: snapshot, now: now)
            #expect(!popover.requiresProviderSignIn)
            #expect(popover.authenticationAction != .browserLogin(title: "Sign in with ChatGPT"))
        }
    }

    @Test func anotherCodexErrorWithAKeptValueDoesNotOfferSignIn() async throws {
        let snapshot = await afterFailure(
            .codex, try codexQuota(), status: .error(message: "Refresh failed.", lastSuccessfulAt: nil), restore: true)
        let popover = ProviderPopoverPresentation(snapshot: snapshot, now: now)
        #expect(popover.quotaFreshness == .error)
        #expect(!popover.requiresProviderSignIn)
        #expect(popover.authenticationAction == nil)
    }

    // The live menu bar (spec 2026-11-30 "label last-known quota" §5): a restored
    // percent is dimmed, marked in the plain title and named in the tooltip.
    @Test func theMenuBarDimsTheRestoredPercentAndNamesItLastKnown() async throws {
        let claude = await restored(.claude, try claudeQuota())
        let codex = await restored(.codex, try codexQuota())
        var configuration = SystemMonitorConfiguration()
        configuration.visibleModules = [.ai]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))

        let rendered = MenuBarDashboardRenderer.render(
            snapshot: CombinedUsageSnapshot(system: nil, providers: [claude, codex], capturedAt: now, systemAvailability: [:]),
            configuration: configuration, availableWidth: 240,
            now: now, calendar: calendar, locale: Locale(identifier: "en_GB"))

        #expect(rendered.segments.map(\.label) == ["Claude"])
        #expect(rendered.segments.map(\.primary.text) == ["64%"])
        #expect(rendered.segments.map(\.primary.isDimmed) == [true])
        #expect(rendered.tooltip.contains("Claude 64%, last known, checked 08:00"))
        #expect(rendered.tooltip.contains("Codex 70%, last known, checked 08:00"))
        #expect(rendered.textCandidates.contains { $0.contains("64%?") })
    }
}
