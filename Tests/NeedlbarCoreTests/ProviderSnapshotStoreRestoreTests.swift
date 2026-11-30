import Foundation
import Testing
@testable import NeedlbarCore

// `ProviderSnapshotStore.restoreQuota` (spec 2026-11-30 §4): a reading kept from an
// earlier launch comes back as last known and never replaces a live one.
@Suite("ProviderSnapshotStoreRestore", .timeLimit(.minutes(1)))
struct ProviderSnapshotStoreRestoreTests {
    private let restoredAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { restoredAt.addingTimeInterval(3_600) }

    private func quota(sessionUsed: Double) throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: sessionUsed, resetsAt: restoredAt.addingTimeInterval(7_200)),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: nil),
        ])
    }

    private func usage(total: UInt64) -> UsageSnapshot {
        let period = UsagePeriod(
            inputTokens: total, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
            totalTokens: total, estimatedCostUSD: Decimal(string: "1.00")!)
        return UsageSnapshot(
            inputTokens: total, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
            totalTokens: total, estimatedCostUSD: Decimal(string: "1.00")!,
            today: period, last7Days: period, last30Days: period)
    }

    @Test func aRestoredReadingKeepsItsTimeAndReadsAsStale() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)

        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        let claude = await store.snapshot(for: .claude)
        #expect(claude.quota == restored)
        #expect(claude.quotaLastSuccessfulAt == restoredAt)
        #expect(claude.quotaStatus == .stale(lastSuccessfulAt: restoredAt))
        #expect(claude.updatedAt == restoredAt)
        #expect(claude.claudeQuotaFailureReason == nil)
        #expect(claude.usage == nil)
        #expect(claude.usageStatus == .unavailable)
        let codex = await store.snapshot(for: .codex)
        #expect(codex.quota == nil)
        #expect(codex.quotaStatus == .unavailable)
    }

    @Test func theExportAndWidgetCapturesCarryTheRestoredReadingAsStale() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)
        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        let exported = try #require(await store.captureForExport(exportedAt: now).providers.first { $0.provider == .claude })
        #expect(exported.quota == restored)
        #expect(exported.quotaStatus == .stale(lastSuccessfulAt: restoredAt))
        #expect(exported.quotaLastSuccessfulAt == restoredAt)
        #expect(exported.everUpdated)
        #expect(exported.updatedAt == restoredAt, "not null beside a value")
        let widget = try #require(await store.captureForWidget(exportedAt: now).providers.first { $0.provider == .claude })
        #expect(widget.quota == restored)
        #expect(widget.quotaStatus == .stale(lastSuccessfulAt: restoredAt))
        #expect(widget.quotaLastSuccessfulAt == restoredAt)
        #expect(widget.claudeQuotaFailureReason == nil)
    }

    @Test func restoringMovesNoAlertRevisionAndSendsNoAlertSignal() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let signals = await store.quotaAlertChangeSignals()
        let received = SignalFlag()
        let listener = Task {
            for await _ in signals {
                received.set()
                return
            }
        }

        await store.restoreQuota(try quota(sessionUsed: 36), for: .claude, lastSuccessfulAt: restoredAt)
        // A signal would already be in the stream when the call returns; the yields
        // only give the listener time to take it. The revision below is the firm check.
        await settle(watchingFor: { received.isSet })
        #expect(!received.isSet, "a restore is not an alert change")
        let sample = await store.currentQuotaAlertSample(for: .claude)
        #expect(sample.revision == 0)
        #expect(sample.status == .stale(lastSuccessfulAt: restoredAt))
        #expect(sample.lastSuccessfulAt == restoredAt)

        // The listener was live all along: the first real reading reaches it.
        await store.applyQuota(try quota(sessionUsed: 40), for: .claude, at: now)
        await listener.value
        #expect(received.isSet)
        #expect(await store.currentQuotaAlertSample(for: .claude).revision == 1)
    }

    @Test func restoringPublishesAnUpdateToObservers() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)
        let updates = await store.updates()
        var iterator = updates.makeAsyncIterator()
        let initial = await iterator.next()
        #expect(initial?.first { $0.provider == .claude }?.quota == nil)

        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        let next = await iterator.next()
        #expect(next?.first { $0.provider == .claude }?.quota == restored)
    }

    @Test func restoreDoesNothingOnceTheQuotaStreamIsTouched() async throws {
        let live = try quota(sessionUsed: 40)
        let saved = try quota(sessionUsed: 36)

        let afterSuccess = ProviderSnapshotStore(now: { self.now })
        await afterSuccess.applyQuota(live, for: .claude, at: now)
        await afterSuccess.restoreQuota(saved, for: .claude, lastSuccessfulAt: restoredAt)
        var snapshot = await afterSuccess.snapshot(for: .claude)
        #expect(snapshot.quota == live)
        #expect(snapshot.quotaStatus == .fresh)
        #expect(snapshot.quotaLastSuccessfulAt == now)

        let afterFailure = ProviderSnapshotStore(now: { self.now })
        await afterFailure.markQuotaFailure(for: .claude, status: .requiresAuthentication, at: now)
        await afterFailure.restoreQuota(saved, for: .claude, lastSuccessfulAt: restoredAt)
        snapshot = await afterFailure.snapshot(for: .claude)
        #expect(snapshot.quota == nil)
        #expect(snapshot.quotaStatus == .requiresAuthentication)
        #expect(snapshot.quotaLastSuccessfulAt == nil)

        let afterRestore = ProviderSnapshotStore(now: { self.now })
        await afterRestore.restoreQuota(saved, for: .claude, lastSuccessfulAt: restoredAt)
        await afterRestore.restoreQuota(live, for: .claude, lastSuccessfulAt: now)
        snapshot = await afterRestore.snapshot(for: .claude)
        #expect(snapshot.quota == saved)
        #expect(snapshot.quotaLastSuccessfulAt == restoredAt)
    }

    @Test func usageAloneDoesNotBlockARestoreAndUpdatedAtDoesNotGoBack() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)
        await store.applyUsage(usage(total: 99), for: .claude, at: now)

        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        let snapshot = await store.snapshot(for: .claude)
        #expect(snapshot.quota == restored)
        #expect(snapshot.quotaStatus == .stale(lastSuccessfulAt: restoredAt))
        #expect(snapshot.usage == usage(total: 99))
        #expect(snapshot.usageStatus == .fresh)
        #expect(snapshot.updatedAt == now)
    }

    @Test func aFailureAfterRestoreKeepsTheValueAndTimeAsInSession() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)
        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        await store.markQuotaFailure(
            for: .claude, status: .requiresAuthentication, claudeFailureReason: .planUsageUnavailable, at: now)

        let snapshot = await store.snapshot(for: .claude)
        #expect(snapshot.quota == restored)
        #expect(snapshot.quotaLastSuccessfulAt == restoredAt)
        #expect(snapshot.quotaStatus == .error(message: "Authentication is required.", lastSuccessfulAt: restoredAt))
        #expect(snapshot.claudeQuotaFailureReason == .planUsageUnavailable)
        #expect(await store.currentQuotaAlertSample(for: .claude).revision == 0)
    }

    @Test func aSuccessAfterRestoreReplacesEverything() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let live = try quota(sessionUsed: 40)
        await store.restoreQuota(try quota(sessionUsed: 36), for: .claude, lastSuccessfulAt: restoredAt)

        await store.applyQuota(live, for: .claude, at: now)

        let snapshot = await store.snapshot(for: .claude)
        #expect(snapshot.quota == live)
        #expect(snapshot.quotaStatus == .fresh)
        #expect(snapshot.quotaLastSuccessfulAt == now)
        #expect(snapshot.updatedAt == now)
        #expect(await store.currentQuotaAlertSample(for: .claude).revision == 1)
    }
}

private final class SignalFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
}
