import Foundation
import NeedlbarClaudeStatusLineSupport
import NeedlbarWidgetSupport
import Testing
@testable import NeedlbarCore

// What each reader in the core module makes of a reading restored from the last
// launch (spec 2026-11-30 §5). None of these readers changes; the tests pin the
// behaviour the spec relies on. Everything is synthetic.
@Suite("RestoredQuotaReadingConsumers", .timeLimit(.minutes(1)))
struct RestoredQuotaReadingConsumerTests {
    /// 2027-01-15T08:00:00Z.
    private let restoredAt = Date(timeIntervalSince1970: 1_800_000_000)
    /// A minute after the reading: a running app would still call it current.
    private var now: Date { restoredAt.addingTimeInterval(60) }
    private var sessionReset: Date { restoredAt.addingTimeInterval(2 * 3_600) }
    private var weeklyReset: Date { restoredAt.addingTimeInterval(3 * 86_400) }

    private func claudeQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: sessionReset),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: weeklyReset),
            try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: weeklyReset),
        ])
    }

    private func codexQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: sessionReset),
            try QuotaWindow(id: "codex.secondary", title: "Secondary", usedPercent: 30, resetsAt: weeklyReset),
        ])
    }

    private func restoredStore(now: Date) async throws -> ProviderSnapshotStore {
        let store = ProviderSnapshotStore(now: { now })
        await store.restoreQuota(try claudeQuota(), for: .claude, lastSuccessfulAt: restoredAt)
        await store.restoreQuota(try codexQuota(), for: .codex, lastSuccessfulAt: restoredAt)
        return store
    }

    private func statusLine(fiveHourUsed: Double, receivedAt: Date) -> StatusLineQuotaRecord {
        StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: UUID(),
            fiveHour: .init(usedPercent: fiveHourUsed, resetsAt: sessionReset, receivedAt: receivedAt),
            sevenDay: nil)
    }

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    // MARK: - Claude selection and the status line

    @Test func aRestoredReadingIsLastKnownEvenAMinuteAfterItWasTaken() async throws {
        let store = try await restoredStore(now: now)
        let selected = ClaudeQuotaPresentationSelector.select(snapshot: await store.snapshot(for: .claude), now: now)

        #expect(selected.fiveHour == DisplayedClaudeWindow(
            remainingPercent: 64, source: .direct, observedAt: restoredAt, resetsAt: sessionReset, isLastKnown: true))
        #expect(selected.sevenDay?.isLastKnown == true)
        #expect(selected.sevenDay?.observedAt == restoredAt)
        #expect(selected.fable?.isLastKnown == true)
        #expect(selected.fable?.remainingPercent == 50)
    }

    @Test func aNewerStatusLineReadingWinsAndAnOlderOneLoses() async throws {
        let newer = try await restoredStore(now: now)
        await newer.applyClaudeStatusLineQuota(statusLine(fiveHourUsed: 85, receivedAt: restoredAt.addingTimeInterval(30)))
        var selected = ClaudeQuotaPresentationSelector.select(snapshot: await newer.snapshot(for: .claude), now: now)
        #expect(selected.fiveHour?.source == .claudeCodeStatusLine)
        #expect(selected.fiveHour?.remainingPercent == 15)
        #expect(selected.fiveHour?.isLastKnown == false)
        #expect(selected.sevenDay?.source == .direct, "the status line had no weekly value")
        #expect(selected.fable?.source == .direct, "Fable comes only from the usage report")
        #expect(selected.fable?.isLastKnown == true)

        let older = try await restoredStore(now: now)
        await older.applyClaudeStatusLineQuota(statusLine(fiveHourUsed: 85, receivedAt: restoredAt.addingTimeInterval(-600)))
        selected = ClaudeQuotaPresentationSelector.select(snapshot: await older.snapshot(for: .claude), now: now)
        #expect(selected.fiveHour?.source == .direct, "the restored reading keeps its true time")
        #expect(selected.fiveHour?.remainingPercent == 64)
        #expect(selected.fiveHour?.observedAt == restoredAt)
    }

    // MARK: - The quota figure (spec 2026-11-30 "label last-known quota" §3)

    @Test func theFigureIsTheRestoredPercentMarkedLastKnown() async throws {
        let store = try await restoredStore(now: now)
        let claude = ProviderQuotaFigureSelector.select(snapshot: await store.snapshot(for: .claude), now: now)
        #expect(claude.reading?.windowID == "claude.session")
        #expect(claude.reading?.remainingPercent == 64)
        #expect(claude.reading?.freshness == .lastKnown)
        #expect(claude.reading?.checkedAt == restoredAt)
        #expect(!claude.awaitsFreshReading)

        let codex = ProviderQuotaFigureSelector.select(snapshot: await store.snapshot(for: .codex), now: now)
        #expect(codex.reading?.windowID == "codex.secondary")
        #expect(codex.reading?.remainingPercent == 70)
        #expect(codex.reading?.freshness == .lastKnown)
        #expect(codex.reading?.checkedAt == restoredAt)

        // Once the session reset has passed, the restored session percent is gone.
        let later = sessionReset.addingTimeInterval(1)
        let afterReset = ProviderQuotaFigureSelector.select(snapshot: await store.snapshot(for: .claude), now: later)
        #expect(afterReset.reading?.windowID == "claude.weekly")
        #expect(afterReset.reading?.remainingPercent == 80)
        #expect(afterReset.supersededByReset.map(\.windowID) == ["claude.session"])
    }

    // MARK: - Snapshot export

    @Test func theExportMarksTheRestoredReadingStaleWithItsOriginalTime() async throws {
        let store = try await restoredStore(now: now)
        let bytes = try SnapshotExporter().encode(await store.captureForExport(exportedAt: now))
        let document = try #require(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        let providers = try #require(document["providers"] as? [[String: Any]])
        let claude = try #require(providers.first { $0["provider"] as? String == "claude" })
        let quota = try #require(claude["quota"] as? [String: Any])
        let status = try #require(quota["status"] as? [String: Any])

        #expect(status["state"] as? String == "stale")
        #expect(status["lastSuccessfulAt"] as? String == "2027-01-15T08:00:00.000Z")
        #expect(status["errorCode"] is NSNull)
        #expect(quota["data"] is [String: Any])
        #expect(claude["updatedAt"] as? String == "2027-01-15T08:00:00.000Z")
        let cursor = try #require(providers.first { $0["provider"] as? String == "cursor" })
        #expect(cursor["updatedAt"] is NSNull)
    }

    // MARK: - Widget

    @Test func theWidgetShowsLastCheckedAndThenAwaitsAFreshReadingAfterTheReset() async throws {
        let store = try await restoredStore(now: now)
        let projection = try WidgetProjectionMapper(now: now).map(await store.captureForWidget(exportedAt: now))
        let claude = projection.quotaRows[0]
        let headline = WidgetQuotaHeadline(id: .claudeSession, remainingPercent: 64, resetsAt: sessionReset)

        #expect(claude.stream == .stale)
        #expect(claude.lastSuccessfulAt == restoredAt)
        #expect(claude.headline == headline)
        #expect(claude.fable == WidgetFableReading(remainingPercent: 50, resetsAt: weeklyReset))
        #expect(claude.staleReason == nil)
        #expect(projection.quotaRows[1].stream == .stale)
        #expect(projection.quotaRows[1].headline?.id == .codexSecondary)
        #expect(projection.quotaRows[1].headline?.remainingPercent == 70)

        #expect(WidgetPresentation.quotaStatus(claude, now: now) == .stale(headline, lastCheckedAt: restoredAt))
        let column = WidgetPresentation.quotaColumn(
            for: .claude, in: projection, now: now, calendar: utcCalendar, locale: Locale(identifier: "en_US_POSIX"))
        #expect(column.figure == "64%")
        #expect(column.detail.hasPrefix("Last checked "))
        #expect(column.fable?.text == "Fable 50%")

        let afterReset = sessionReset.addingTimeInterval(1)
        #expect(WidgetPresentation.quotaStatus(claude, now: afterReset) == .awaitingFreshReading(headline))
        let later = WidgetPresentation.quotaColumn(
            for: .claude, in: projection, now: afterReset, calendar: utcCalendar, locale: Locale(identifier: "en_US_POSIX"))
        #expect(later.detail == "Awaiting fresh reading")
        #expect(later.isDimmed)
    }

    // The amendment to the 2026-11-20 spec §10: once a reading has been stored, a
    // signed-out check after a relaunch gives the widget its reason.
    @Test func aSignedOutCheckAfterARelaunchGivesTheWidgetItsSignInCaption() async throws {
        let store = try await restoredStore(now: now)
        await store.markQuotaFailure(
            for: .claude, status: .requiresAuthentication, claudeFailureReason: .planUsageUnavailable, at: now)
        let projection = try WidgetProjectionMapper(now: now).map(await store.captureForWidget(exportedAt: now))

        #expect(projection.quotaRows[0].stream == .stale)
        #expect(projection.quotaRows[0].lastSuccessfulAt == restoredAt)
        #expect(projection.quotaRows[0].headline?.id == .claudeSession)
        #expect(projection.quotaRows[0].staleReason == .planUsageUnavailable)
        #expect(projection.quotaRows[1].staleReason == nil)
        let column = WidgetPresentation.quotaColumn(
            for: .claude, in: projection, now: now, calendar: utcCalendar, locale: Locale(identifier: "en_US_POSIX"))
        #expect(column.detail.hasPrefix("Sign in to Claude Code · "))
        #expect(column.compactDetail == "Sign in to Claude Code")
        #expect(column.figure == "64%")
    }

    @Test func thePublishersFirstWriteAfterARestoreIsNotBlank() async throws {
        let store = try await restoredStore(now: now)
        let writer = RecordingProjectionWriter()
        let publisher = WidgetProjectionPublisher(
            writer: writer,
            reloader: CountingProjectionReloader(),
            destination: URL(fileURLWithPath: "/nonexistent-needlbar-directory/NeedlbarWidgetProjection.json"),
            now: { self.now })

        await publisher.start(observing: store)
        await writer.changes.wait { !writer.committed.isEmpty }
        await publisher.stop()

        let first = try WidgetProjection.decode(try #require(writer.committed.first), referenceDate: now)
        #expect(first.quotaRows.map(\.stream) == [.stale, .stale])
        #expect(first.quotaRows[0].headline?.remainingPercent == 64)
        #expect(first.quotaRows[0].lastSuccessfulAt == restoredAt)
        #expect(first.quotaRows[0].fable?.remainingPercent == 50)
        #expect(first.quotaRows[1].headline?.id == .codexSecondary)
    }

    // MARK: - Claude schedule

    /// The reset times the coordinator hands the schedule, taken the way
    /// `RefreshCoordinator.evaluateClaudeUsageProbeTriggers` takes them.
    private func resetTimes(_ store: ProviderSnapshotStore, now: Date) async -> [Date] {
        let selection = ClaudeQuotaPresentationSelector.select(snapshot: await store.snapshot(for: .claude), now: now)
        return [selection.fiveHour, selection.sevenDay, selection.fable].compactMap { $0?.resetsAt }
    }

    @Test func withAutomaticRunsOffARestoredResetNeverStartsARun() async throws {
        let afterEveryReset = weeklyReset.addingTimeInterval(60)
        let store = try await restoredStore(now: afterEveryReset)
        let resets = await resetTimes(store, now: afterEveryReset)
        #expect(resets == [sessionReset, weeklyReset, weeklyReset], "a restored reset does reach the schedule")

        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: false)
        #expect(schedule.request(.startup, now: afterEveryReset, inFlight: false) == .none)
        #expect(schedule.dueTrigger(resetTimes: resets, now: afterEveryReset, inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: resets, now: afterEveryReset.addingTimeInterval(86_400), inFlight: false) == nil)
    }

    @Test func withAutomaticRunsOnTheStartupRunCoversAResetThatAlreadyPassed() async throws {
        let launch = weeklyReset.addingTimeInterval(60)
        let store = try await restoredStore(now: launch)
        let resets = await resetTimes(store, now: launch)

        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        #expect(schedule.request(.startup, now: launch, inFlight: false) == .start)
        schedule.recordStart(at: launch)
        // Past the five-minute floor, with the reading still the restored one.
        let later = launch.addingTimeInterval(6 * 60)
        #expect(schedule.dueTrigger(resetTimes: resets, now: later, inFlight: false) == nil, "no extra run")
    }

    @Test func withAutomaticRunsOnARestoredResetStillAheadStartsOneResetRunWhenItPasses() async throws {
        let store = try await restoredStore(now: now)
        let resets = await resetTimes(store, now: now)

        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        #expect(schedule.request(.startup, now: now, inFlight: false) == .start)
        schedule.recordStart(at: now)
        // The startup run did not replace the reading, so its resets still stand.
        #expect(schedule.dueTrigger(resetTimes: resets, now: now.addingTimeInterval(6 * 60), inFlight: false) == nil)
        let afterSessionReset = sessionReset.addingTimeInterval(1)
        #expect(schedule.dueTrigger(resetTimes: resets, now: afterSessionReset, inFlight: false) == .windowReset)
        schedule.recordStart(at: afterSessionReset)
        #expect(
            schedule.dueTrigger(resetTimes: resets, now: afterSessionReset.addingTimeInterval(6 * 60), inFlight: false) == nil,
            "one run per reset")
    }
}

private final class RecordingProjectionWriter: WidgetProjectionWriting, @unchecked Sendable {
    private let lock = NSLock()
    private var writes: [Data] = []
    let changes = ConditionWaiters()

    var committed: [Data] { lock.withLock { writes } }

    func write(_ bytes: Data, to destination: URL) throws -> AtomicWriteResult {
        lock.withLock { writes.append(bytes) }
        changes.signal()
        return .committed
    }
}

private actor CountingProjectionReloader: WidgetTimelineReloading {
    private(set) var reloadCount = 0
    func reloadOverview() { reloadCount += 1 }
}
