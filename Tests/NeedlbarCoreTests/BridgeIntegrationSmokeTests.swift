import Foundation
import Testing
@testable import NeedlbarCore

@Test func fixtureBridgeABISnapshotsMergeAllProvidersAndPreservePartialFailure() async throws {
    let fixtureHome = try makeFixtureHome()
    defer { try? FileManager.default.removeItem(at: fixtureHome) }

    let fixtureSession = fixtureHome.path.withCString { needlbar_test_install_fixture_runtime($0) }
    #expect(fixtureSession != 0)
    guard fixtureSession != 0 else { return }
    defer { #expect(needlbar_test_clear_fixture_runtime(fixtureSession)) }

    let bridge = RustBridge()
    let usage = try RustUsageRepository(bridge: bridge).refresh()
    let quota = try RustQuotaRepository(bridge: bridge).refresh()
    #expect(quota.snapshots[.claude] == nil)
    #expect(quota.errors[.claude] == nil)
    #expect(quota.snapshots[.codex] != nil)
    let report = try RustQuotaRepository(bridge: bridge).refresh(intent: .claudeUsageReport(runID: 1))
    #expect(report.snapshots[.claude] != nil)
    let now = try #require(BridgeDecoder.date("2026-08-14T12:00:00Z"))
    let store = ProviderSnapshotStore(now: { now })

    for (provider, snapshot) in usage.snapshots {
        await store.applyUsage(snapshot, for: provider, at: now)
    }
    for (provider, snapshot) in quota.snapshots {
        await store.applyQuota(snapshot, for: provider, at: now)
    }
    for (provider, error) in usage.errors {
        await store.markUsageFailure(
            for: provider,
            status: .error(message: error.message, lastSuccessfulAt: nil),
            at: now
        )
    }

    let snapshots = await store.snapshots()
    // The fixture home has no Antigravity folder, which is not an error.
    #expect(snapshots.filter { $0.usage != nil }.map(\.provider) == [.claude, .codex, .cursor])
    #expect(usage.errors[.gemini] == nil)
    #expect(HeadlineQuotaSelector.mostConstrained(snapshots)?.id == "codex.primary")

    let codex = try #require(snapshots.first(where: { $0.provider == .codex }))
    #expect(codex.usage?.totalTokens == 1_300)
    #expect(codex.usageStatus == .error(message: "Usage data is unavailable.", lastSuccessfulAt: now))
    #expect(codex.quota?.windows.first?.remainingPercent == 50)

    let claude = try #require(snapshots.first(where: { $0.provider == .claude }))
    let cursor = try #require(snapshots.first(where: { $0.provider == .cursor }))
    #expect(claude.usage?.totalTokens == 1_750)
    #expect(cursor.usage?.totalTokens ?? 0 > 0)
    #expect(cursor.quota == nil)
    #expect(cursor.quotaStatus == .unavailable)
}

@_silgen_name("needlbar_test_install_fixture_runtime")
private func needlbar_test_install_fixture_runtime(_ fixtureHome: UnsafePointer<CChar>) -> UInt64

@_silgen_name("needlbar_test_clear_fixture_runtime")
private func needlbar_test_clear_fixture_runtime(_ session: UInt64) -> Bool

private func makeFixtureHome() throws -> URL {
    let home = FileManager.default.temporaryDirectory
        .appendingPathComponent("needlbar-task14-fixtures-\(UUID().uuidString)", isDirectory: true)
    let fixtures = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Fixtures/usage", isDirectory: true)
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    try copyTree(from: fixtures.appendingPathComponent("claude"), to: home)
    try copyTree(from: fixtures.appendingPathComponent("codex"), to: home)
    let cache = home.appendingPathComponent(".config/tokscale/cursor-cache/usage.csv")
    try FileManager.default.createDirectory(at: cache.deletingLastPathComponent(), withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: fixtures.appendingPathComponent("cursor/usage.csv"), to: cache)
    return home
}

private func copyTree(from source: URL, to destination: URL) throws {
    let contents = try FileManager.default.contentsOfDirectory(
        at: source,
        includingPropertiesForKeys: [.isDirectoryKey]
    )
    for item in contents {
        let target = destination.appendingPathComponent(item.lastPathComponent)
        if try item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true {
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            try copyTree(from: item, to: target)
        } else {
            try FileManager.default.copyItem(at: item, to: target)
        }
    }
}
