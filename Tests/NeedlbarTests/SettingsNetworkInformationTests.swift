import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

@Suite("SettingsNetworkInformation")
@MainActor
struct SettingsNetworkInformationTests {
    @Test func trafficPreservesIndependentRatesAndFreshnessDates() {
        let capturedAt = Date(timeIntervalSince1970: 1_790_755_200)
        let presentation = SettingsNetworkInformationPresentation(snapshot: Self.snapshot(
            download: 1_048_576, upload: 0, availability: .fresh(capturedAt: capturedAt)
        ))

        #expect(presentation.value.downloadBytesPerSecond == 1_048_576)
        #expect(presentation.value.uploadBytesPerSecond == 0)
        #expect(presentation.value.status == .fresh(capturedAt: capturedAt))

        presentation.update(snapshot: Self.snapshot(
            download: nil, upload: 131_072, availability: .fresh(capturedAt: capturedAt)
        ))
        #expect(presentation.value.downloadBytesPerSecond == nil)
        #expect(presentation.value.uploadBytesPerSecond == 131_072)
    }

    @Test func trafficUnavailableOrMissingAvailabilityClearsOrphanRatesAndDate() {
        let capturedAt = Date(timeIntervalSince1970: 1_790_755_200)
        let presentation = SettingsNetworkInformationPresentation(snapshot: Self.snapshot(
            download: 100, upload: 200, availability: .fresh(capturedAt: capturedAt)
        ))

        presentation.update(snapshot: Self.snapshot(download: 100, upload: 200,
            availability: .unavailable(code: "networkUnavailable")))
        #expect(presentation.value.downloadBytesPerSecond == nil)
        #expect(presentation.value.uploadBytesPerSecond == nil)
        #expect(presentation.value.successfulAt == nil)
        #expect(presentation.value.status == .unavailable)

        presentation.update(snapshot: Self.snapshot(download: 100, upload: 200, availability: nil))
        #expect(presentation.value.downloadBytesPerSecond == nil)
        #expect(presentation.value.successfulAt == nil)
    }

    @Test func staleTrafficUsesLastSuccessfulDateAndCanBeDataLess() {
        let lastSuccess = Date(timeIntervalSince1970: 1_790_668_800)
        let failedAttempt = lastSuccess.addingTimeInterval(86_400)
        let presentation = SettingsNetworkInformationPresentation(snapshot: Self.snapshot(
            download: 0, upload: 42, availability: .stale(lastSuccessfulAt: lastSuccess),
            capturedAt: failedAttempt
        ))
        #expect(presentation.value.status == .stale(lastSuccessfulAt: lastSuccess))
        #expect(presentation.value.successfulAt == lastSuccess)
        #expect(presentation.value.successfulAt != failedAttempt)

        presentation.update(snapshot: Self.snapshot(download: nil, upload: nil,
            availability: .stale(lastSuccessfulAt: lastSuccess), capturedAt: failedAttempt))
        #expect(presentation.value.status == .unavailable)
        #expect(presentation.value.downloadBytesPerSecond == nil)
        #expect(presentation.value.successfulAt == nil)
    }

    @Test func missingSystemClearsTrafficInterfacesAndAddressesThenRecovers() {
        let capturedAt = Date(timeIntervalSince1970: 1_790_755_200)
        let presentation = SettingsNetworkInformationPresentation(snapshot: Self.snapshot(
            download: 100, upload: 200, availability: .fresh(capturedAt: capturedAt),
            names: ["en0"], local: ["192.0.2.10"], publicIP: "198.51.100.10"
        ))

        presentation.update(snapshot: CombinedUsageSnapshot(system: nil, providers: [], capturedAt: capturedAt,
            systemAvailability: [.network: .stale(lastSuccessfulAt: capturedAt)]))
        #expect(presentation.value.downloadBytesPerSecond == nil)
        #expect(presentation.value.interfaceNames == nil)
        #expect(presentation.value.localIPAddresses.isEmpty)
        #expect(presentation.value.publicIPAddress == nil)

        presentation.update(snapshot: Self.snapshot(download: 0, upload: nil,
            availability: .fresh(capturedAt: capturedAt)))
        #expect(presentation.value.downloadBytesPerSecond == 0)
        #expect(presentation.value.status == .fresh(capturedAt: capturedAt))
    }

    @Test func interfacesRenderWithoutTrafficAndDistinguishUnknownFromNoNames() {
        let capturedAt = Date(timeIntervalSince1970: 1_790_755_200)
        let presentation = SettingsNetworkInformationPresentation(snapshot: Self.snapshot(
            download: nil, upload: nil, availability: .fresh(capturedAt: capturedAt), names: ["utun3", "en0"]
        ))
        #expect(presentation.value.interfaceNames == ["en0", "utun3"])
        #expect(presentation.value.status == .unavailable)

        presentation.update(snapshot: Self.snapshot(download: nil, upload: nil,
            availability: .fresh(capturedAt: capturedAt), names: []))
        #expect(presentation.value.interfaceNames == [])
        presentation.update(snapshot: Self.snapshot(download: nil, upload: nil,
            availability: .fresh(capturedAt: capturedAt), names: nil))
        #expect(presentation.value.interfaceNames == nil)

        presentation.update(snapshot: Self.snapshot(download: nil, upload: nil,
            availability: .fresh(capturedAt: capturedAt), names: ["en0", "EN0", "en0"]))
        #expect(presentation.value.interfaceNames == ["EN0", "en0"])
        #expect(!presentation.value.interfaceNamesOmitted)
    }

    @Test func interfaceNamesNormalizeSortDeduplicateAndExplainOmissions() {
        let capturedAt = Date(timeIntervalSince1970: 1_790_755_200)
        let controls = "bad\u{0007}name"
        let longName = String(repeating: "x", count: 65)
        let many = (0..<17).map { String(format: "en%02d", $0) }
        let presentation = SettingsNetworkInformationPresentation(snapshot: Self.snapshot(
            download: nil, upload: nil, availability: .fresh(capturedAt: capturedAt),
            names: [" utun3 ", "en0", "en0", controls, longName] + many
        ))

        #expect(presentation.value.interfaceNames == ["en0", "en00", "en01", "en02", "en03", "en04", "en05", "en06", "en07", "en08", "en09", "en10", "en11", "en12", "en13", "en14"])
        #expect(presentation.value.interfaceNamesOmitted)

        presentation.update(snapshot: Self.snapshot(download: nil, upload: nil,
            availability: .fresh(capturedAt: capturedAt), names: [controls, longName]))
        #expect(presentation.value.interfaceNames == nil)
        #expect(presentation.value.interfaceNamesOmitted)
    }

    @Test func staleMetadataRemainsLastKnownWhenTrafficHasNoUsableRates() {
        let lastSuccess = Date(timeIntervalSince1970: 1_790_668_800)
        let presentation = SettingsNetworkInformationPresentation(snapshot: Self.snapshot(
            download: nil, upload: nil, availability: .stale(lastSuccessfulAt: lastSuccess),
            names: ["en0"], local: ["192.0.2.10"], publicIP: "198.51.100.10"
        ))

        #expect(presentation.value.status == .unavailable)
        #expect(presentation.value.metadataIsStale)
        #expect(presentation.value.interfaceNames == ["en0"])
        #expect(presentation.value.localIPAddresses == ["192.0.2.10"])
        #expect(presentation.value.publicIPAddress == "198.51.100.10")
    }

    @Test func addressesRequireNumericLiteralsAndRetainLocalOrder() {
        let capturedAt = Date(timeIntervalSince1970: 1_790_755_200)
        let presentation = SettingsNetworkInformationPresentation(snapshot: Self.snapshot(
            download: 0, upload: nil, availability: .fresh(capturedAt: capturedAt),
            local: [" 192.0.2.10 ", "2001:db8::10", "192.0.2.10", "localhost", "999.1.1.1", "bad\u{0007}ip", String(repeating: "a", count: 46)],
            publicIP: " 198.51.100.10 "
        ))

        #expect(presentation.value.localIPAddresses == ["192.0.2.10", "2001:db8::10"])
        #expect(presentation.value.publicIPAddress == "198.51.100.10")
    }

    @Test func trafficSampledTextIsTheTimeLastKnownOrUnavailable() {
        let successfulAt = Date(timeIntervalSince1970: 1_790_668_800)
        let time = successfulAt.formatted(date: .abbreviated, time: .shortened)
        func text(_ availability: MetricAvailability?, download: UInt64? = 1) -> String {
            SettingsNetworkInformationPresentation(snapshot: Self.snapshot(
                download: download, upload: nil, availability: availability)).value.trafficSampledText
        }
        #expect(text(.fresh(capturedAt: successfulAt)) == time)
        #expect(text(.stale(lastSuccessfulAt: successfulAt)) == "Last known · \(time)")
        #expect(text(.unavailable(code: "networkUnavailable")) == "Unavailable")
        #expect(text(nil) == "Unavailable")
        #expect(text(.fresh(capturedAt: successfulAt), download: nil) == "Unavailable", "no rate, no traffic time")
    }

    @Test func eachIPSwitchChangesOnlyItself() throws {
        let name = "SettingsNetworkInformation.ip.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let configuration = ModuleConfiguration(defaults: defaults)
        let model = SystemMonitorSettingsModel(configuration: configuration)
        #expect(!configuration.systemMonitor.localIPEnabled && !configuration.systemMonitor.publicIPEnabled)
        model.setPublicIPEnabled(true)
        #expect(!configuration.systemMonitor.localIPEnabled && configuration.systemMonitor.publicIPEnabled)
        model.setLocalIPEnabled(true)
        #expect(configuration.systemMonitor.localIPEnabled && configuration.systemMonitor.publicIPEnabled)
        model.setPublicIPEnabled(false)
        #expect(configuration.systemMonitor.localIPEnabled && !configuration.systemMonitor.publicIPEnabled)
        model.setLocalIPEnabled(false)
        #expect(!configuration.systemMonitor.localIPEnabled && !configuration.systemMonitor.publicIPEnabled)
    }

    @Test func addressesStayInThePresentationForTheDashboardAndNotInSystemInfo() {
        let retained = SettingsNetworkInformationPresentation(snapshot: Self.snapshot(download: 0, upload: nil,
            availability: .fresh(capturedAt: Date(timeIntervalSince1970: 1_790_755_200)),
            local: ["192.0.2.10"], publicIP: "198.51.100.10"))
        #expect(retained.value.localIPAddresses == ["192.0.2.10"])
        #expect(retained.value.publicIPAddress == "198.51.100.10")
        let group = SystemInfoContent.networkGroup(retained.value)
        let everyText = group.rows.flatMap { [$0.label, $0.value ?? "", $0.note ?? ""] } + group.notes
        #expect(!everyText.contains { $0.contains("192.0.2.10") || $0.contains("198.51.100.10") })
    }

    private static func snapshot(
        download: UInt64?, upload: UInt64?, availability: MetricAvailability?,
        names: [String]? = nil, local: [String] = [], publicIP: String? = nil,
        capturedAt: Date = Date(timeIntervalSince1970: 1_790_755_200)
    ) -> CombinedUsageSnapshot {
        var systemAvailability: [MonitorModuleID: MetricAvailability] = [:]
        if let availability { systemAvailability[.network] = availability }
        let system = SystemMetricsSnapshot(
            capturedAt: capturedAt,
            cpu: .init(totalUsage: nil, perCoreUsage: []),
            memory: .init(usedBytes: nil, freeBytes: nil, swapUsedBytes: nil, pressure: nil),
            disks: [],
            network: .init(uploadBytesPerSecond: upload, downloadBytesPerSecond: download,
                           localIPAddresses: local, publicIPAddress: publicIP, interfaceNames: names),
            battery: .init(level: nil, isCharging: nil, health: nil),
            availability: systemAvailability
        )
        return CombinedUsageSnapshot(system: system, providers: [], capturedAt: capturedAt,
                                     systemAvailability: systemAvailability)
    }
}
