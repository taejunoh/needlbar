import Foundation

public actor SystemMetricsService {
  private struct PublicIPCache: Sendable {
    let address: String
    let fetchedAt: Date
  }

  private struct PublicIPLookup {
    let id: UUID
    let task: Task<Void, Never>
  }

  private let collector: any SystemMetricsCollecting
  private let publicIPProvider: any PublicIPProviding
  private let clock: any NeedlbarClock
  private let publicIPCacheLifetime: TimeInterval
  private let publicIPFailureRetryDelay: TimeInterval
  private var publicIPEnabled = false
  private var publicIPCache: PublicIPCache?
  private var publicIPLastFailedAt: Date?
  private var publicIPLookup: PublicIPLookup?
  private var latestSnapshot: SystemMetricsSnapshot?
  private var loopTask: Task<Void, Never>?
  private var updateContinuations: [UUID: AsyncStream<SystemMetricsSnapshot>.Continuation] = [:]

  public init(
    collector: any SystemMetricsCollecting = MacSystemMetricsCollector(),
    publicIPProvider: any PublicIPProviding = URLSessionPublicIPProvider(),
    clock: any NeedlbarClock = SystemMetricsClock(),
    publicIPCacheLifetime: TimeInterval = 300,
    publicIPFailureRetryDelay: TimeInterval = 60
  ) {
    self.collector = collector
    self.publicIPProvider = publicIPProvider
    self.clock = clock
    self.publicIPCacheLifetime = publicIPCacheLifetime
    self.publicIPFailureRetryDelay = publicIPFailureRetryDelay
  }

  public func start(publicIPEnabled: Bool) {
    setPublicIPEnabled(publicIPEnabled)
    guard loopTask == nil else { return }
    loopTask = Task { [weak self] in
      guard let self else { return }
      await self.runLoop()
    }
  }

  public func stop() {
    loopTask?.cancel()
    loopTask = nil
    cancelPublicIPLookup()
  }

  public func setPublicIPEnabled(_ enabled: Bool) {
    publicIPEnabled = enabled
    if !enabled {
      cancelPublicIPLookup()
      publicIPCache = nil
      publicIPLastFailedAt = nil
    }
  }

  public func updates() -> AsyncStream<SystemMetricsSnapshot> {
    let identifier = UUID()
    return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
      updateContinuations[identifier] = continuation
      if let latestSnapshot {
        continuation.yield(latestSnapshot)
      }
      continuation.onTermination = { [weak self] _ in
        Task { await self?.removeUpdateContinuation(identifier) }
      }
    }
  }

  public func currentSnapshot() -> SystemMetricsSnapshot? {
    latestSnapshot
  }

  public func tickForTesting() async {
    await tick()
  }

  func waitForPublicIPLookupForTesting() async {
    await publicIPLookup?.task.value
  }

  private func runLoop() async {
    while !Task.isCancelled {
      do {
        try await clock.sleep(for: .seconds(1))
      } catch {
        return
      }
      guard !Task.isCancelled else { return }
      await tick()
    }
  }

  private func tick() async {
    let timestamp = monotonicNow()
    var snapshot: SystemMetricsSnapshot
    do {
      snapshot = try await collector.collect(at: timestamp)
      snapshot = normalized(snapshot, at: timestamp)
      if publicIPEnabled {
        startPublicIPLookupIfDue(at: timestamp)
      }
    } catch {
      snapshot = failedSnapshot(at: timestamp)
    }
    // Turning the setting off clears the cache, so this also removes the address.
    latestSnapshot = replacingPublicIP(in: snapshot, with: publicIPCache?.address)
    publishLatestSnapshot()
  }

  /// Runs the lookup in its own task, so a slow endpoint never delays a system reading. Its answer
  /// appears in the first snapshot after it arrives; until then an expired address stays visible.
  private func startPublicIPLookupIfDue(at timestamp: Date) {
    guard !Task.isCancelled, publicIPLookup == nil else { return }
    if let cache = publicIPCache,
      timestamp.timeIntervalSince(cache.fetchedAt) < publicIPCacheLifetime
    {
      return
    }
    if let failedAt = publicIPLastFailedAt,
      timestamp.timeIntervalSince(failedAt) < publicIPFailureRetryDelay
    {
      return
    }

    let id = UUID()
    let task = Task { [weak self, publicIPProvider, clock] in
      let address = try? await Self.fetchPublicIPWithTimeout(
        provider: publicIPProvider, clock: clock)
      await self?.finishPublicIPLookup(id, address: address)
    }
    publicIPLookup = PublicIPLookup(id: id, task: task)
  }

  private func finishPublicIPLookup(_ id: UUID, address: String?) {
    // A lookup cancelled by the setting or by `stop()` must not bring back an address or a wait.
    guard publicIPLookup?.id == id else { return }
    publicIPLookup = nil
    let finishedAt = monotonicNow()
    if let address {
      publicIPCache = PublicIPCache(address: address, fetchedAt: finishedAt)
      publicIPLastFailedAt = nil
    } else {
      publicIPCache = nil
      publicIPLastFailedAt = finishedAt
    }
  }

  private func cancelPublicIPLookup() {
    publicIPLookup?.task.cancel()
    publicIPLookup = nil
  }

  private static func fetchPublicIPWithTimeout(
    provider: any PublicIPProviding, clock: any NeedlbarClock
  ) async throws -> String {
    try await withThrowingTaskGroup(of: String.self) { group in
      group.addTask {
        try await provider.fetchPublicIP()
      }
      group.addTask {
        try await clock.sleep(for: .seconds(2))
        throw PublicIPTimeoutError()
      }
      defer { group.cancelAll() }
      guard let result = try await group.next() else {
        throw PublicIPTimeoutError()
      }
      return result
    }
  }

  private func monotonicNow() -> Date {
    let current = clock.now
    guard let latestSnapshot else { return current }
    return max(current, latestSnapshot.capturedAt)
  }

  private func normalized(_ snapshot: SystemMetricsSnapshot, at timestamp: Date)
    -> SystemMetricsSnapshot
  {
    guard snapshot.capturedAt != timestamp else { return snapshot }
    let availability = Dictionary(
      uniqueKeysWithValues: MonitorModuleID.allCases.map { module in
        let value = snapshot.availability[module] ?? .fresh(capturedAt: timestamp)
        switch value {
        case .fresh:
          return (module, MetricAvailability.fresh(capturedAt: timestamp))
        case .stale, .unavailable:
          return (module, value)
        }
      })
    return SystemMetricsSnapshot(
      capturedAt: timestamp,
      cpu: snapshot.cpu,
      memory: snapshot.memory,
      disks: snapshot.disks,
      network: snapshot.network,
      battery: snapshot.battery,
      availability: availability
    )
  }

  private func failedSnapshot(at timestamp: Date) -> SystemMetricsSnapshot {
    guard let latestSnapshot else {
      return SystemMetricsSnapshot(
        capturedAt: timestamp,
        cpu: .init(totalUsage: nil, perCoreUsage: []),
        memory: .init(usedBytes: nil, freeBytes: nil, swapUsedBytes: nil, pressure: nil),
        disks: [],
        network: .init(
          uploadBytesPerSecond: nil, downloadBytesPerSecond: nil, localIPAddresses: [],
          publicIPAddress: nil),
        battery: .init(level: nil, isCharging: nil, health: nil),
        availability: unavailableAvailability(code: "systemMetricsUnavailable")
      )
    }

    let availability = Dictionary(
      uniqueKeysWithValues: MonitorModuleID.allCases.map { module in
        let previous = latestSnapshot.availability[module]
        let lastSuccessfulAt: Date
        switch previous {
        case .fresh(let capturedAt): lastSuccessfulAt = capturedAt
        case .stale(let date): lastSuccessfulAt = date
        case .unavailable, nil: lastSuccessfulAt = latestSnapshot.capturedAt
        }
        return (module, MetricAvailability.stale(lastSuccessfulAt: lastSuccessfulAt))
      })
    return SystemMetricsSnapshot(
      capturedAt: timestamp,
      cpu: latestSnapshot.cpu,
      memory: latestSnapshot.memory,
      disks: latestSnapshot.disks,
      network: latestSnapshot.network,
      battery: latestSnapshot.battery,
      availability: availability
    )
  }

  private func replacingPublicIP(in snapshot: SystemMetricsSnapshot, with address: String?)
    -> SystemMetricsSnapshot
  {
    SystemMetricsSnapshot(
      capturedAt: snapshot.capturedAt,
      cpu: snapshot.cpu,
      memory: snapshot.memory,
      disks: snapshot.disks,
      network: .init(
        uploadBytesPerSecond: snapshot.network.uploadBytesPerSecond,
        downloadBytesPerSecond: snapshot.network.downloadBytesPerSecond,
        localIPAddresses: snapshot.network.localIPAddresses,
        publicIPAddress: address,
        interfaceNames: snapshot.network.interfaceNames
      ),
      battery: snapshot.battery,
      availability: snapshot.availability
    )
  }

  private func unavailableAvailability(code: String) -> [MonitorModuleID: MetricAvailability] {
    Dictionary(
      uniqueKeysWithValues: MonitorModuleID.allCases.map { ($0, .unavailable(code: code)) })
  }

  private func publishLatestSnapshot() {
    guard let latestSnapshot else { return }
    for continuation in updateContinuations.values {
      continuation.yield(latestSnapshot)
    }
  }

  private func removeUpdateContinuation(_ identifier: UUID) {
    updateContinuations.removeValue(forKey: identifier)
  }
}

private struct PublicIPTimeoutError: Error {}
