import Foundation
import NeedlbarClaudeStatusLineSupport
import Testing
@testable import NeedlbarCore

// `QuotaLastReadingPersister` (spec 2026-11-30 §3, "Writes"). The writer is a fake:
// nothing here touches a file.
@Suite("QuotaLastReadingPersister", .timeLimit(.minutes(1)))
struct QuotaLastReadingPersisterTests {
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { checkedAt.addingTimeInterval(3_600) }

    private func makePersister() -> (QuotaLastReadingPersister, RecordingLastReadingWriter) {
        let writer = RecordingLastReadingWriter()
        let file = QuotaLastReadingFileStore(
            url: URL(fileURLWithPath: "/nonexistent-needlbar-directory/quota-last-readings-v1.json"), writer: writer)
        return (QuotaLastReadingPersister(file: file), writer)
    }

    private func claudeQuota(sessionUsed: Double = 36) throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: sessionUsed, resetsAt: checkedAt.addingTimeInterval(7_200)),
            try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: nil),
        ])
    }

    private func codexQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: nil),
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

    private func saved(_ bytes: Data?) -> [ProviderID: QuotaLastReading] {
        bytes.map { QuotaLastReadingCodec.decode($0, now: now) } ?? [:]
    }

    @Test func aSuccessfulQuotaUpdateIsWrittenAndAnUnchangedStateIsNotWrittenAgain() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })
        await store.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)

        await persister.persist(await store.snapshots())
        await persister.persist(await store.snapshots())

        #expect(writer.attempts == 1)
        let first: [ProviderID: QuotaLastReading] = [
            .claude: QuotaLastReading(quota: try claudeQuota(), lastSuccessfulAt: checkedAt),
        ]
        #expect(saved(writer.committed.last) == first)

        let changed = try claudeQuota(sessionUsed: 40)
        await store.applyQuota(changed, for: .claude, at: now)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 2)
        #expect(saved(writer.committed.last)[.claude] == QuotaLastReading(quota: changed, lastSuccessfulAt: now))
    }

    @Test func aFailureAUsageUpdateAndAStatusLineUpdateWriteNothing() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })
        await store.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 1)

        await store.markQuotaFailure(
            for: .claude, status: .requiresAuthentication, claudeFailureReason: .planUsageUnavailable, at: now)
        await persister.persist(await store.snapshots())
        await store.markQuotaFailure(for: .codex, status: .error(message: "offline", lastSuccessfulAt: nil), at: now)
        await persister.persist(await store.snapshots())
        await store.applyUsage(usage(total: 99), for: .claude, at: now)
        await persister.persist(await store.snapshots())
        await store.applyClaudeStatusLineQuota(StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: UUID(),
            fiveHour: .init(usedPercent: 85, resetsAt: nil, receivedAt: now), sevenDay: nil))
        await persister.persist(await store.snapshots())

        #expect(writer.attempts == 1)
    }

    @Test func aStoreWithNoReadingWritesNothing() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })

        await persister.persist(await store.snapshots())
        await store.markQuotaFailure(for: .claude, status: .requiresAuthentication, at: now)
        await store.applyUsage(usage(total: 99), for: .codex, at: now)
        await persister.persist(await store.snapshots())

        #expect(writer.attempts == 0, "an empty file never replaces a saved one")
    }

    @Test func aRestoredReadingStaysInTheFileWhenAnotherProviderSucceeds() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })
        await store.restoreQuota(try claudeQuota(), for: .claude, lastSuccessfulAt: checkedAt)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 1, "the first update after launch may rewrite the same content")

        await store.applyQuota(try codexQuota(), for: .codex, at: now)
        await persister.persist(await store.snapshots())

        #expect(writer.attempts == 2)
        let both: [ProviderID: QuotaLastReading] = [
            .claude: QuotaLastReading(quota: try claudeQuota(), lastSuccessfulAt: checkedAt),
            .codex: QuotaLastReading(quota: try codexQuota(), lastSuccessfulAt: now),
        ]
        #expect(saved(writer.committed.last) == both)
    }

    @Test func aRestoredCodexReadingStaysInTheFileAfterItsFailureAndAClaudeSuccess() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })
        await store.restoreQuota(try claudeQuota(), for: .claude, lastSuccessfulAt: checkedAt)
        await store.restoreQuota(try codexQuota(), for: .codex, lastSuccessfulAt: checkedAt)
        await persister.persist(await store.snapshots())

        await store.markQuotaFailure(
            for: .codex, status: .error(message: "offline", lastSuccessfulAt: nil), at: now)
        await persister.persist(await store.snapshots())
        let fresh = try claudeQuota(sessionUsed: 40)
        await store.applyQuota(fresh, for: .claude, at: now)
        await persister.persist(await store.snapshots())

        let expected: [ProviderID: QuotaLastReading] = [
            .claude: QuotaLastReading(quota: fresh, lastSuccessfulAt: now),
            .codex: QuotaLastReading(quota: try codexQuota(), lastSuccessfulAt: checkedAt),
        ]
        #expect(saved(writer.committed.last) == expected)
    }

    @Test func aWriteErrorIsIgnoredAndTheNextUpdateTriesAgain() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })
        await store.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)

        writer.setFailing(true)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 1)
        #expect(writer.committed.isEmpty)

        writer.setFailing(false)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 2)
        let quota = try claudeQuota()
        #expect(saved(writer.committed.last)[.claude]?.quota == quota)
    }

    @Test func observingTheStoreWritesEachNewReadingUntilStopped() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })

        await persister.start(observing: store)
        await persister.start(observing: store)
        await store.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)
        await writer.changes.wait { writer.committed.count == 1 }
        await store.applyQuota(try codexQuota(), for: .codex, at: checkedAt)
        await writer.changes.wait { writer.committed.count == 2 }
        #expect(Set(saved(writer.committed.last).keys) == [.claude, .codex])

        // `stop()` returns only after the observation has ended, so nothing is left
        // to see this reading.
        await persister.stop()
        await store.applyQuota(try claudeQuota(sessionUsed: 40), for: .claude, at: now)
        #expect(writer.attempts == 2)
    }
}

private final class RecordingLastReadingWriter: SnapshotFileWriter, @unchecked Sendable {
    private let lock = NSLock()
    private var failing = false
    private var attemptCount = 0
    private var writes: [Data] = []
    let changes = ConditionWaiters()

    var attempts: Int { lock.withLock { attemptCount } }
    var committed: [Data] { lock.withLock { writes } }
    func setFailing(_ value: Bool) { lock.withLock { failing = value } }

    func writeAtomically(_ bytes: Data, to destination: URL) throws -> AtomicWriteResult {
        let failed = lock.withLock { () -> Bool in
            attemptCount += 1
            guard !failing else { return true }
            writes.append(bytes)
            return false
        }
        changes.signal()
        if failed { throw SnapshotFileWriteError.writeFailed }
        return .committed
    }
}
