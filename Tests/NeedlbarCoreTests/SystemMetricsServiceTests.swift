import Foundation
import Testing

@testable import NeedlbarCore

@Test func serviceDoesNotCallPublicIPWhenTheToggleIsOff() async {
  let publicIP = FakePublicIPProvider(result: .success("203.0.113.8"))
  let collector = FakeSystemCollector(snapshot: fixtureSnapshot())
  let service = SystemMetricsService(
    collector: collector,
    publicIPProvider: publicIP,
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: false)
  await service.tickForTesting()

  #expect(await publicIP.calls == 0)
  #expect(await collector.calls == 1)
  #expect(await service.currentSnapshot()?.network.interfaceNames == ["en0", "utun3"])
}

@Test func publicIPToggleUpdatesAStartedServiceWithoutRestartingTheLoop() async throws {
  let publicIP = FakePublicIPProvider(result: .success("203.0.113.8"))
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: false)
  await service.setPublicIPEnabled(true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  let snapshot = try #require(await service.currentSnapshot())

  #expect(snapshot.network.publicIPAddress == "203.0.113.8")
  #expect(snapshot.network.interfaceNames == ["en0", "utun3"])
  #expect(await publicIP.calls == 1)
}

@Test func failedPublicIPLookupPreservesReportedInterfaceNames() async throws {
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: FakePublicIPProvider(result: .failure(TestFailure.publicIP)),
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  let snapshot = try #require(await service.currentSnapshot())

  #expect(snapshot.network.publicIPAddress == nil)
  #expect(snapshot.network.interfaceNames == ["en0", "utun3"])
}

@Test func publicIPUsesFiveMinuteCacheAndDoesNotAmplifyTheOneSecondTick() async {
  let clock = TestClock(start: Date(timeIntervalSince1970: 10_000))
  let publicIP = FakePublicIPProvider(result: .success("203.0.113.8"))
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: clock
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  clock.advance(by: 299)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  #expect(await publicIP.calls == 1)

  clock.advance(by: 1)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  #expect(await publicIP.calls == 2)
}

@Test func collectorFailureRetainsLastSnapshotAsStaleAndDoesNotStopService() async throws {
  let start = Date(timeIntervalSince1970: 10_000)
  let collector = FakeSystemCollector(
    snapshot: fixtureSnapshot(), then: .failure(TestFailure.collector))
  let clock = TestClock(start: start)
  let service = SystemMetricsService(
    collector: collector,
    publicIPProvider: FakePublicIPProvider(result: .success("203.0.113.8")),
    clock: clock
  )

  await service.start(publicIPEnabled: false)
  await service.tickForTesting()
  let fresh = try #require(await service.currentSnapshot())
  clock.advance(by: 60)
  await service.tickForTesting()
  let stale = try #require(await service.currentSnapshot())

  #expect(stale.cpu.totalUsage == fresh.cpu.totalUsage)
  #expect(stale.memory.totalBytes == 32_000)
  #expect(stale.memory.compressedBytes == 4_096)
  #expect(stale.memory.wiredBytes == 8_192)
  #expect(stale.disks.first?.usedBytes == 8_000)
  #expect(stale.disks.first?.freeBytes == 2_000)
  #expect(stale.disks.first?.totalBytes == 10_000)
  #expect(stale.disks.first?.readBytesPerSecond == 10)
  #expect(stale.disks.first?.writeBytesPerSecond == 5)
  #expect(stale.capturedAt == start.addingTimeInterval(60))
  #expect(stale.availability[.disk] == .stale(lastSuccessfulAt: start))
  #expect(stale.availability[.disk] != .stale(lastSuccessfulAt: stale.capturedAt))
  #expect(stale.availability[.cpu] == .stale(lastSuccessfulAt: start))
  #expect(stale.availability[.memory] == .stale(lastSuccessfulAt: start))
  #expect(stale.availability[.memory] != .stale(lastSuccessfulAt: start.addingTimeInterval(60)))
  #expect(stale.network.interfaceNames == ["en0", "utun3"])
  #expect(stale.availability[.network] == .stale(lastSuccessfulAt: start))
  #expect(await collector.calls == 2)
}

@Test func firstCollectorFailurePublishesUnavailableSnapshot() async throws {
  let service = SystemMetricsService(
    collector: FakeSystemCollector(result: .failure(TestFailure.collector)),
    publicIPProvider: FakePublicIPProvider(result: .success("203.0.113.8")),
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: false)
  await service.tickForTesting()
  let snapshot = try #require(await service.currentSnapshot())

  #expect(snapshot.cpu.totalUsage == nil)
  #expect(snapshot.availability[.cpu] == .unavailable(code: "systemMetricsUnavailable"))
}

@Test func publicIPFailureIsBoundedAndDoesNotEraseFreshTransferAvailability() async throws {
  let collector = FakeSystemCollector(snapshot: fixtureSnapshot())
  let publicIP = FakePublicIPProvider(result: .failure(TestFailure.publicIP))
  let service = SystemMetricsService(
    collector: collector,
    publicIPProvider: publicIP,
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  let snapshot = try #require(await service.currentSnapshot())

  #expect(snapshot.cpu.totalUsage?.value == 24.5)
  #expect(snapshot.network.publicIPAddress == nil)
  #expect(snapshot.availability[.network] == .fresh(capturedAt: Date(timeIntervalSince1970: 10_000)))
}

@Test func publicIPFetchIsCancelledAtTheTwoSecondBoundary() async throws {
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: HangingPublicIPProvider(),
    clock: TestClock(
      start: Date(timeIntervalSince1970: 10_000), returnImmediatelyForTwoSeconds: true)
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  let snapshot = try #require(await service.currentSnapshot())

  #expect(snapshot.network.publicIPAddress == nil)
  #expect(snapshot.availability[.network] == .fresh(capturedAt: Date(timeIntervalSince1970: 10_000)))
}

@Test func failedPublicIPLookupIsNotRepeatedForSixtySeconds() async {
  let clock = TestClock(start: Date(timeIntervalSince1970: 10_000))
  let publicIP = FakePublicIPProvider(result: .failure(TestFailure.publicIP))
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: clock
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  for seconds in [1.0, 58.0] {
    clock.advance(by: seconds)
    await service.tickForTesting()
    await service.waitForPublicIPLookupForTesting()
  }
  #expect(await publicIP.calls == 1)

  clock.advance(by: 1)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  #expect(await publicIP.calls == 2)
}

@Test func timedOutPublicIPLookupIsNotRepeatedForSixtySeconds() async {
  let clock = TestClock(
    start: Date(timeIntervalSince1970: 10_000), returnImmediatelyForTwoSeconds: true)
  let publicIP = HangingPublicIPProvider()
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: clock
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  let firstCalls = await publicIP.calls
  clock.advance(by: 59)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()

  // The timeout may win before the provider is entered, so compare counts.
  #expect(await publicIP.calls == firstCalls)
}

@Test func slowPublicIPLookupDoesNotDelayReadingsOrStartASecondLookup() async throws {
  let start = Date(timeIntervalSince1970: 10_000)
  let clock = TestClock(start: start)
  let publicIP = GatedPublicIPProvider()
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: clock
  )

  await service.start(publicIPEnabled: true)
  let ticks = Task {
    await service.tickForTesting()
    clock.advance(by: 1)
    await service.tickForTesting()
  }
  let arrived = await eventually {
    await service.currentSnapshot()?.capturedAt == start.addingTimeInterval(1)
  }
  #expect(arrived)
  let waiting = await service.currentSnapshot()
  #expect(waiting?.cpu.totalUsage?.value == 24.5)
  #expect(waiting?.network.downloadBytesPerSecond == 200)
  #expect(waiting?.network.publicIPAddress == nil)

  #expect(await eventually { await publicIP.calls == 1 })
  await publicIP.answer(call: 1, with: .success("203.0.113.8"))
  await ticks.value
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  #expect(await service.currentSnapshot()?.network.publicIPAddress == "203.0.113.8")
  #expect(await publicIP.calls == 1)
}

@Test func expiredPublicIPStaysVisibleDuringTheRefreshAndIsDroppedWhenItFails() async throws {
  let clock = TestClock(start: Date(timeIntervalSince1970: 10_000))
  let publicIP = GatedPublicIPProvider()
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: clock
  )

  await service.start(publicIPEnabled: true)
  let first = Task { await service.tickForTesting() }
  #expect(await eventually { await publicIP.calls == 1 })
  await publicIP.answer(call: 1, with: .success("203.0.113.8"))
  await first.value
  await service.waitForPublicIPLookupForTesting()

  clock.advance(by: 300)
  let second = Task { await service.tickForTesting() }
  #expect(await eventually { await publicIP.calls == 2 })
  #expect(
    await eventually {
      await service.currentSnapshot()?.network.publicIPAddress == "203.0.113.8"
    })
  await publicIP.answer(call: 2, with: .failure(TestFailure.publicIP))
  await second.value
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  #expect(await service.currentSnapshot()?.network.publicIPAddress == nil)
  #expect(await publicIP.calls == 2)
}

@Test func turningPublicIPOffRemovesTheAddressFromTheNextSnapshot() async {
  let publicIP = FakePublicIPProvider(result: .success("203.0.113.8"))
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  #expect(await service.currentSnapshot()?.network.publicIPAddress == "203.0.113.8")

  await service.setPublicIPEnabled(false)
  await service.tickForTesting()
  #expect(await service.currentSnapshot()?.network.publicIPAddress == nil)
  #expect(await publicIP.calls == 1)
}

@Test func lateAnswerFromBeforeTurningPublicIPOffIsDiscarded() async {
  let publicIP = GatedPublicIPProvider()
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: true)
  let first = Task { await service.tickForTesting() }
  #expect(await eventually { await publicIP.calls == 1 })
  await service.setPublicIPEnabled(false)
  await service.setPublicIPEnabled(true)
  let second = Task { await service.tickForTesting() }
  // Turning it on again asks at once, although the first request never ended.
  #expect(await eventually { await publicIP.calls == 2 })

  await publicIP.answer(call: 1, with: .success("198.51.100.1"))
  await first.value
  await service.tickForTesting()
  #expect(await service.currentSnapshot()?.network.publicIPAddress == nil)

  await publicIP.answer(call: 2, with: .success("203.0.113.8"))
  await second.value
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  #expect(await service.currentSnapshot()?.network.publicIPAddress == "203.0.113.8")
  #expect(await publicIP.calls == 2)
}

@Test func onlyTurningPublicIPOffAndOnAgainSkipsTheWaitAfterAFailure() async {
  let publicIP = FakePublicIPProvider(result: .failure(TestFailure.publicIP))
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  // The app sends the current value again on every settings change.
  await service.setPublicIPEnabled(true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  #expect(await publicIP.calls == 1)

  await service.setPublicIPEnabled(false)
  await service.setPublicIPEnabled(true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  #expect(await publicIP.calls == 2)
}

@Test func turningPublicIPOffRemovesTheAddressEvenWhenTheNextCollectionFails() async {
  let service = SystemMetricsService(
    collector: FakeSystemCollector(
      snapshot: fixtureSnapshot(), then: .success(fixtureSnapshot()),
      .failure(TestFailure.collector)),
    publicIPProvider: FakePublicIPProvider(result: .success("203.0.113.8")),
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  #expect(await service.currentSnapshot()?.network.publicIPAddress == "203.0.113.8")

  await service.setPublicIPEnabled(false)
  await service.tickForTesting()
  #expect(await service.currentSnapshot()?.network.publicIPAddress == nil)
  #expect(await service.currentSnapshot()?.network.downloadBytesPerSecond == 200)
}

@Test func stoppingTheServiceDropsTheRunningPublicIPLookup() async {
  let publicIP = GatedPublicIPProvider()
  let service = SystemMetricsService(
    collector: FakeSystemCollector(snapshot: fixtureSnapshot()),
    publicIPProvider: publicIP,
    clock: TestClock(start: Date(timeIntervalSince1970: 10_000))
  )

  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  #expect(await eventually { await publicIP.calls == 1 })
  await service.stop()
  await service.start(publicIPEnabled: true)
  await service.tickForTesting()
  // The dropped lookup neither blocks the next one nor counts as a failure.
  #expect(await eventually { await publicIP.calls == 2 })
  await publicIP.answer(call: 1, with: .failure(TestFailure.publicIP))
  await publicIP.answer(call: 2, with: .success("203.0.113.8"))
  await service.waitForPublicIPLookupForTesting()
  await service.tickForTesting()
  #expect(await service.currentSnapshot()?.network.publicIPAddress == "203.0.113.8")
}

private func eventually(_ condition: () async -> Bool) async -> Bool {
  let deadline = ContinuousClock.now + .seconds(60)
  while ContinuousClock.now < deadline {
    if await condition() { return true }
    try? await Task.sleep(for: .milliseconds(10))
  }
  return await condition()
}

private func fixtureSnapshot(capturedAt: Date = Date(timeIntervalSince1970: 10_000))
  -> SystemMetricsSnapshot
{
  SystemMetricsSnapshot(
    capturedAt: capturedAt,
    cpu: .init(totalUsage: MetricPercentage(24.5), perCoreUsage: [MetricPercentage(24.5)!]),
    memory: .init(
      usedBytes: 4_000, freeBytes: 6_000, swapUsedBytes: 0, pressure: "normal",
      totalBytes: 32_000, compressedBytes: 4_096, wiredBytes: 8_192),
    disks: [
      .init(
        name: "Macintosh HD", usedBytes: 8_000, freeBytes: 2_000, readBytesPerSecond: 10,
        writeBytesPerSecond: 5, totalBytes: 10_000)
    ],
    network: .init(
      uploadBytesPerSecond: 100, downloadBytesPerSecond: 200, localIPAddresses: ["192.0.2.4"],
      publicIPAddress: nil, interfaceNames: ["en0", "utun3"]),
    battery: .init(level: MetricPercentage(100), isCharging: true, health: MetricPercentage(96)),
    availability: Dictionary(
      uniqueKeysWithValues: MonitorModuleID.allCases.map { ($0, .fresh(capturedAt: capturedAt)) })
  )
}

private enum TestFailure: Error {
  case collector
  case publicIP
}

private final actor FakeSystemCollector: SystemMetricsCollecting {
  private var results: [Result<SystemMetricsSnapshot, Error>]
  private let fallback: Result<SystemMetricsSnapshot, Error>
  private(set) var calls = 0

  init(snapshot: SystemMetricsSnapshot) {
    results = [.success(snapshot)]
    fallback = .success(snapshot)
  }

  init(snapshot: SystemMetricsSnapshot, then next: Result<SystemMetricsSnapshot, Error>...) {
    results = [.success(snapshot)] + next
    fallback = next.last ?? .success(snapshot)
  }

  init(result: Result<SystemMetricsSnapshot, Error>) {
    results = [result]
    fallback = result
  }

  func collect(at _: Date) async throws -> SystemMetricsSnapshot {
    calls += 1
    let result: Result<SystemMetricsSnapshot, Error>
    if results.isEmpty {
      result = fallback
    } else {
      result = results.removeFirst()
    }
    return try result.get()
  }
}

private final actor FakePublicIPProvider: PublicIPProviding {
  let result: Result<String, Error>
  private(set) var calls = 0

  init(result: Result<String, Error>) {
    self.result = result
  }

  func fetchPublicIP() async throws -> String {
    calls += 1
    return try result.get()
  }
}

private final actor HangingPublicIPProvider: PublicIPProviding {
  private(set) var calls = 0

  func fetchPublicIP() async throws -> String {
    calls += 1
    try await Task.sleep(for: .seconds(3600))
    return "203.0.113.8"
  }
}

/// Answers only when told to, and ignores cancellation like a request that is already on its way back.
/// A call nobody answers fails after two real minutes, so a regression fails the test instead of hanging it.
private final actor GatedPublicIPProvider: PublicIPProviding {
  private var pending: [Int: CheckedContinuation<String, Error>] = [:]
  private(set) var calls = 0

  func fetchPublicIP() async throws -> String {
    calls += 1
    let call = calls
    Task {
      try? await Task.sleep(for: .seconds(120))
      answer(call: call, with: .failure(TestFailure.publicIP))
    }
    return try await withCheckedThrowingContinuation { pending[call] = $0 }
  }

  func answer(call: Int, with result: Result<String, Error>) {
    pending.removeValue(forKey: call)?.resume(with: result)
  }
}

private final class TestClock: NeedlbarClock, @unchecked Sendable {
  private let lock = NSLock()
  private var value: Date
  private let returnImmediatelyForTwoSeconds: Bool

  init(start: Date, returnImmediatelyForTwoSeconds: Bool = false) {
    value = start
    self.returnImmediatelyForTwoSeconds = returnImmediatelyForTwoSeconds
  }

  var now: Date {
    lock.withLock { value }
  }

  func advance(by seconds: TimeInterval) {
    lock.withLock { value = value.addingTimeInterval(seconds) }
  }

  func sleep(for duration: Duration) async throws {
    if returnImmediatelyForTwoSeconds, duration == .seconds(2) { return }
    try await Task.sleep(for: .seconds(3600))
  }
}

extension NSLock {
  fileprivate func withLock<T>(_ operation: () -> T) -> T {
    lock()
    defer { unlock() }
    return operation()
  }
}
