import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// The launch wiring for the saved last quota readings (spec 2026-11-30 §4). Each
// test uses its own temporary file; none touches Application Support.
@Suite("QuotaLastReadingPersistence", .timeLimit(.minutes(1)))
struct QuotaLastReadingPersistenceTests {
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { checkedAt.addingTimeInterval(3_600) }

    private func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("needlbar-last-reading-launch-tests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func persistence(at url: URL) throws -> QuotaLastReadingPersistence {
        try #require(QuotaLastReadingPersistence.make(
            for: .production,
            file: { QuotaLastReadingFileStore(url: url, writer: POSIXSnapshotFileWriter()) }
        ))
    }

    private func claudeQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: checkedAt.addingTimeInterval(7_200)),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: nil),
            try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: nil),
        ])
    }

    private func codexQuota(title: String) throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "codex.primary", title: title, usedPercent: 10, resetsAt: nil),
        ])
    }

    @Test func aProductionLaunchRestoresWhatTheLastLaunchSaved() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(QuotaLastReadingFileStore.fileName)

        // The last launch: readings arrive and are saved.
        let earlier = try persistence(at: url)
        let earlierStore = ProviderSnapshotStore(now: { self.checkedAt })
        await earlierStore.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)
        await earlierStore.applyQuota(try codexQuota(title: "Provider text"), for: .codex, at: checkedAt)
        await earlier.persister.persist(await earlierStore.snapshots())

        // This launch: a new store and the same file.
        let store = ProviderSnapshotStore(now: { self.now })
        try await persistence(at: url).restore(into: store, now: now)

        let claude = await store.snapshot(for: .claude)
        let expectedClaude = try claudeQuota()
        #expect(claude.quota == expectedClaude)
        #expect(claude.quotaStatus == .stale(lastSuccessfulAt: checkedAt))
        #expect(claude.quotaLastSuccessfulAt == checkedAt)
        let codex = await store.snapshot(for: .codex)
        let expectedCodex = try codexQuota(title: "Primary")
        #expect(codex.quota == expectedCodex, "the title comes from the table, not from the provider")
        #expect(codex.quotaStatus == .stale(lastSuccessfulAt: checkedAt))
        let cursor = await store.snapshot(for: .cursor)
        #expect(cursor.quota == nil)
        #expect(cursor.quotaStatus == .unavailable)
    }

    @Test func restoreLeavesTheStoreEmptyWhenNothingUsableWasSaved() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(QuotaLastReadingFileStore.fileName)
        let store = ProviderSnapshotStore(now: { self.now })

        // No file.
        try await persistence(at: url).restore(into: store, now: now)
        #expect(await store.snapshot(for: .claude).quotaStatus == .unavailable)

        // A broken file.
        try Data("{broken".utf8).write(to: url)
        try await persistence(at: url).restore(into: store, now: now)
        #expect(await store.snapshot(for: .claude).quotaStatus == .unavailable)

        // A reading from after the current clock time.
        let saved = try persistence(at: url)
        let savedStore = ProviderSnapshotStore(now: { self.now })
        await savedStore.applyQuota(try claudeQuota(), for: .claude, at: now)
        await saved.persister.persist(await savedStore.snapshots())
        try await persistence(at: url).restore(into: store, now: checkedAt)
        let claude = await store.snapshot(for: .claude)
        #expect(claude.quota == nil)
        #expect(claude.quotaStatus == .unavailable)
    }

    @Test func restoreNeverReplacesAReadingFromThisLaunch() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(QuotaLastReadingFileStore.fileName)
        let saved = try persistence(at: url)
        let savedStore = ProviderSnapshotStore(now: { self.checkedAt })
        await savedStore.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)
        await saved.persister.persist(await savedStore.snapshots())

        let store = ProviderSnapshotStore(now: { self.now })
        let live = QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 90, resetsAt: nil),
        ])
        await store.applyQuota(live, for: .claude, at: now)
        try await persistence(at: url).restore(into: store, now: now)

        let claude = await store.snapshot(for: .claude)
        #expect(claude.quota == live)
        #expect(claude.quotaStatus == .fresh)
    }
}
