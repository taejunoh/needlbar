import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

/// The spec's sample data (2026-12-15, section 3) as a snapshot, for the system zone's tests.
/// Everything is synthetic.
@MainActor
enum SystemZoneFixtures {
    static let gib: UInt64 = 1_073_741_824

    struct Variant {
        var cpuStale = false
        var memoryStale = false
        var diskStale = false
        var networkStale = false
        var batteryStale = false
        var pressure: String? = "normal"
        var noBattery = false
        var health: Double? = 96
        var powerState: BatteryPowerState? = .pluggedIn
        var localIPs = ["192.168.0.12", "fe80::1c2a:44ff:fe10:9b3e"]
        var publicIP: String? = "203.0.113.7"
        var memoryTotal: UInt64? = 32 * 1_073_741_824
        var memoryFree: UInt64? = 12_348_030_976
        var memorySwap: UInt64? = 1_288_490_189
        var noNetworkReading = false
        /// The stale flags apply to the samples from this index on, so the history before it is
        /// fresh and a stale row still has a line to dim.
        var staleFromIndex = 0
    }

    static let coreLoads: [Double] = [44, 36, 31, 27, 38, 22, 26, 18, 14, 11, 9, 7, 6, 5]

    /// One system sample. `index` shapes the I/O series, so the sparklines have something to draw.
    static func system(_ variant: Variant, at date: Date, index: Int = 59) -> SystemMetricsSnapshot {
        let wave = (sin(Double(index) * 1.7) + 1) / 2
        let last = index == 59
        func availability(_ stale: Bool) -> MetricAvailability {
            stale && index >= variant.staleFromIndex ? .stale(lastSuccessfulAt: date.addingTimeInterval(-90)) : .fresh(capturedAt: date)
        }
        var states: [MonitorModuleID: MetricAvailability] = [
            .cpu: availability(variant.cpuStale), .memory: availability(variant.memoryStale),
            .disk: availability(variant.diskStale), .network: availability(variant.networkStale),
            .battery: variant.noBattery ? .unavailable(code: "battery") : availability(variant.batteryStale),
        ]
        states[.ai] = .fresh(capturedAt: date)
        return SystemMetricsSnapshot(
            capturedAt: date,
            cpu: .init(totalUsage: MetricPercentage(21), perCoreUsage: coreLoads.compactMap { MetricPercentage($0) }),
            memory: .init(
                usedBytes: 22_011_707_392, freeBytes: variant.memoryFree, swapUsedBytes: variant.memorySwap,
                pressure: variant.pressure, totalBytes: variant.memoryTotal),
            disks: [
                .init(
                    name: "Macintosh HD", usedBytes: 407_700_000_000, freeBytes: 586_700_000_000,
                    readBytesPerSecond: last ? 1_200_000 : UInt64(200_000 + 6_000_000 * wave),
                    writeBytesPerSecond: last ? 431_500 : UInt64(80_000 + 900_000 * wave),
                    totalBytes: 994_400_000_000)
            ],
            network: .init(
                uploadBytesPerSecond: variant.noNetworkReading ? nil : (last ? 18_000 : UInt64(6_000 + 30_000 * wave)),
                downloadBytesPerSecond: variant.noNetworkReading ? nil : (last ? 142_000 : UInt64(30_000 + 260_000 * wave)),
                localIPAddresses: variant.localIPs, publicIPAddress: variant.publicIP),
            battery: variant.noBattery
                ? .init(level: nil, powerState: nil, health: nil)
                : .init(level: MetricPercentage(100), powerState: variant.powerState, health: variant.health.flatMap { MetricPercentage($0) }),
            availability: states)
    }

    static func configuration(
        providers shown: [ProviderID], modules: Set<MonitorModuleID>, localIP: Bool = false, publicIP: Bool = false
    ) -> SystemMonitorConfiguration {
        var configuration = SystemMonitorConfiguration(
            aiOrder: [.claude, .codex, .gemini, .cursor], dashboardVisibleModules: modules)
        for provider in ProviderID.allCases { configuration.ai[provider]?.dashboardVisible = shown.contains(provider) }
        configuration.ai[.gemini]?.metric = .usage
        configuration.localIPEnabled = localIP
        configuration.publicIPEnabled = publicIP
        return configuration
    }

    static func providers(now: Date) throws -> [ProviderSnapshot] {
        let tokens: UInt64 = 1_280_000
        let period = UsagePeriod(
            inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0, totalTokens: tokens,
            estimatedCostUSD: 3)
        let usage = UsageSnapshot(
            inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0, totalTokens: tokens,
            estimatedCostUSD: 3, today: period, last7Days: period, last30Days: period)
        let gemini = ProviderSnapshot(
            provider: .gemini, usage: usage, quota: nil, usageStatus: .fresh, quotaStatus: .unavailable, updatedAt: now)
        let grok = ProviderSnapshot(
            provider: .cursor, usage: nil, quota: nil, usageStatus: .unavailable, quotaStatus: .unavailable, updatedAt: now)
        return [try AIZoneRowTests.claude(now: now), try AIZoneRowTests.codex(now: now), gemini, grok]
    }

    /// A model that has seen 60 samples, the last one `now`.
    static func model(
        _ variant: Variant = Variant(),
        providers shown: [ProviderID] = [.claude, .codex, .gemini],
        modules: Set<MonitorModuleID> = Set(MonitorModuleID.allCases),
        ip: Bool = false,
        localIP: Bool? = nil,
        publicIP: Bool? = nil,
        now: Date = Date()
    ) throws -> SystemDashboardModel {
        let configuration = configuration(
            providers: shown, modules: modules, localIP: localIP ?? ip, publicIP: publicIP ?? ip)
        let providers = try providers(now: now)
        func snapshot(_ index: Int) -> CombinedUsageSnapshot {
            let date = now.addingTimeInterval(Double(index - 59) * 2)
            let system = system(variant, at: date, index: index)
            return CombinedUsageSnapshot(
                system: system, providers: providers, capturedAt: date, systemAvailability: system.availability)
        }
        let model = SystemDashboardModel(snapshot: snapshot(0), configuration: configuration)
        for index in 1..<60 {
            model.update(
                snapshot: snapshot(index), configuration: configuration, claudeAutomaticChecksOff: false,
                claudeCheckInFlight: false, loginStates: [:])
        }
        return model
    }

    /// The whole panel's natural height.
    static func height(_ model: SystemDashboardModel, expanded: Bool = false) throws -> CGFloat {
        let layout = SystemDashboardPopoverLayout(height: SystemDashboardPanelSizing.fallbackHeight)
        layout.quotaDetailsExpanded = expanded
        return try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: layout))
    }
}
