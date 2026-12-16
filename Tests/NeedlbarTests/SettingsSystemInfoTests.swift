import AppKit
import Foundation
import NeedlbarCore
import SwiftUI
import Testing
@testable import NeedlbarApp

// Section 6.5 and 8.5 of the dashboard redesign spec: System Info shows each hardware fact once,
// read-only, and no live rate. The four presentation models are unchanged; their own tests are in
// the SettingsCPU, RAM, Disk and Network suites.
@Suite("SettingsSystemInfo", .serialized, .mainActorHangGuard)
@MainActor
struct SettingsSystemInfoTests {
    static let sampledAt = Date(timeIntervalSince1970: 1_797_372_300)
    static let sampledText = sampledAt.formatted(date: .abbreviated, time: .shortened)
    private static let gib: UInt64 = 1_073_741_824

    /// The spec's sample data (section 3): a Mac as it would really report.
    static func sample(
        availability: MetricAvailability = .fresh(capturedAt: sampledAt),
        pressure: String? = "normal",
        diskName: String = "Macintosh HD",
        names: [String]? = ["en0", "utun3"]
    ) -> CombinedUsageSnapshot {
        let all: [MonitorModuleID: MetricAvailability] = [
            .cpu: availability, .memory: availability, .disk: availability, .network: availability,
        ]
        let system = SystemMetricsSnapshot(
            capturedAt: sampledAt,
            cpu: .init(
                totalUsage: MetricPercentage(21),
                perCoreUsage: [44, 36, 31, 27, 38, 22, 26, 18, 14, 11, 9, 7, 6, 5].compactMap(MetricPercentage.init),
                hardware: CPUHardwareInfo(
                    name: "Apple M4 Pro", physicalCoreCount: 14, logicalCoreCount: 14,
                    coreGroups: [
                        CPUHardwareInfo.CoreGroup(name: "Performance", physicalCoreCount: 10)!,
                        CPUHardwareInfo.CoreGroup(name: "Efficiency", physicalCoreCount: 4)!,
                    ])),
            memory: .init(
                usedBytes: 22_011_707_392, freeBytes: 12_348_030_976, swapUsedBytes: 1_288_490_189, pressure: pressure,
                totalBytes: 32 * gib, compressedBytes: 3_328_599_654, wiredBytes: 2_576_980_378),
            disks: [.init(
                name: diskName, usedBytes: 407_700_000_000, freeBytes: 586_700_000_000,
                readBytesPerSecond: 1_200_000, writeBytesPerSecond: 431_500, totalBytes: 994_400_000_000)],
            network: .init(
                uploadBytesPerSecond: 18_000, downloadBytesPerSecond: 142_000,
                localIPAddresses: ["192.168.0.12", "fe80::1c2a:44ff:fe10:9b3e"], publicIPAddress: "203.0.113.7",
                interfaceNames: names),
            battery: .init(level: nil, isCharging: nil, health: nil), availability: all)
        return CombinedUsageSnapshot(system: system, providers: [], capturedAt: sampledAt, systemAvailability: all)
    }

    static func groups(_ snapshot: CombinedUsageSnapshot?) -> [SystemInfoGroup] {
        SystemInfoContent.groups(
            cpu: SettingsCPUInformationPresentation(snapshot: snapshot).value,
            ram: SettingsRAMInformationPresentation(snapshot: snapshot).value,
            disk: SettingsDiskInformationPresentation(snapshot: snapshot).value,
            network: SettingsNetworkInformationPresentation(snapshot: snapshot).value)
    }

    private func rows(_ group: SystemInfoGroup) -> [String: String?] {
        Dictionary(uniqueKeysWithValues: group.rows.map { ($0.label, $0.value) })
    }

    @Test func theSampleDataGivesTheSpecsRows() throws {
        let groups = Self.groups(Self.sample())
        #expect(groups.map(\.title) == ["CPU", "Memory", "Disk", "Network"])
        #expect(groups[0].rows.map(\.label) == ["Model", "Cores", "Core groups", "Sampled"])
        #expect(rows(groups[0]) == [
            "Model": "Apple M4 Pro", "Cores": "14 physical, 14 logical",
            "Core groups": "Performance · 10 cores, Efficiency · 4 cores", "Sampled": Self.sampledText,
        ])
        #expect(groups[1].rows.map(\.label) == ["Total", "Compressed", "Wired", "Swap", "Pressure", "Sampled"])
        #expect(rows(groups[1]) == [
            "Total": "32.0 GiB", "Compressed": "3.1 GiB", "Wired": "2.4 GiB", "Swap": "1.2 GiB",
            "Pressure": "Normal", "Sampled": Self.sampledText,
        ])
        #expect(groups[2].rows.map(\.label) == ["System volume (/)", "Total", "Sampled"])
        #expect(rows(groups[2]) == ["System volume (/)": "Macintosh HD", "Total": "994.4 GB", "Sampled": Self.sampledText])
        #expect(groups[3].rows.map(\.label) == ["Reported interface names", "Traffic sampled"])
        #expect(rows(groups[3]) == ["Reported interface names": "en0 · utun3", "Traffic sampled": Self.sampledText])
    }

    @Test func theNotesOnlyExplainWhatTheRowsShow() {
        let groups = Self.groups(Self.sample())
        #expect(groups[0].notes.isEmpty)
        #expect(groups[1].notes == ["Compressed and Wired are part of used memory. Swap uses disk space."])
        #expect(groups[2].notes == ["Capacity is for the system volume."])
        #expect(groups[3].notes == ["Names reported by macOS. They may include loopback and VPN interfaces."])
        // The old notes explained a used share, I/O and combined traffic: none of that is on the page.
        let everyNote = groups.flatMap(\.notes).joined(separator: " ")
        for gone in ["included in Used", "I/O", "backing device", "Combined traffic", "Public IP", "lookup time"] {
            #expect(!everyNote.contains(gone), "\(gone)")
        }
    }

    @Test func diskSizesUseGigabytesAsTheDashboardDoes() throws {
        let disk = try #require(Self.groups(Self.sample()).first { $0.title == "Disk" })
        let total = try #require(disk.rows.first { $0.label == "Total" }?.value)
        #expect(total == "994.4 GB")
        #expect(!total.contains("GiB"), "the old card said GiB")
        let memory = try #require(Self.groups(Self.sample()).first { $0.title == "Memory" })
        #expect(memory.rows.first { $0.label == "Total" }?.value == "32.0 GiB", "memory stays in GiB")
    }

    @Test func staleDataSaysLastKnownInTheSampledRows() {
        let groups = Self.groups(Self.sample(availability: .stale(lastSuccessfulAt: Self.sampledAt)))
        let last = "Last known · \(Self.sampledText)"
        #expect(rows(groups[0])["Sampled"] == last)
        #expect(rows(groups[1])["Sampled"] == last)
        #expect(rows(groups[2])["Sampled"] == last)
        #expect(rows(groups[3])["Traffic sampled"] == last)
        #expect(rows(groups[3])["Last known interface names"] != nil, "the names are labelled last known too")
        #expect(rows(groups[3])["Reported interface names"] == nil)
        #expect(rows(groups[0])["Model"] == "Apple M4 Pro", "stale keeps the facts")
    }

    @Test func nothingReadYetShowsDashesAndSaysWhy() {
        let groups = Self.groups(nil)
        for group in groups {
            for row in group.rows where !row.label.hasSuffix("sampled") && row.label != "Sampled" {
                #expect(row.value == nil, "\(group.title) \(row.label)")
                #expect(row.displayValue == "—")
                #expect(row.accessibilityValue == "Unavailable")
            }
        }
        #expect(rows(groups[0])["Sampled"] == "CPU information is unavailable")
        #expect(rows(groups[1])["Sampled"] == "Memory information is unavailable")
        #expect(rows(groups[2])["Sampled"] == "Disk information is unavailable")
        #expect(rows(groups[3])["Traffic sampled"] == "Unavailable")
    }

    @Test func theFirstCPUSampleIsWaitedFor() {
        let snapshot = CombinedUsageSnapshot(
            system: Self.sample().system, providers: [], capturedAt: Self.sampledAt,
            systemAvailability: [.cpu: .unavailable(code: "cpuWarmingUp")])
        #expect(rows(Self.groups(snapshot)[0])["Sampled"] == "Waiting for the first CPU sample")
        #expect(rows(Self.groups(snapshot)[0])["Model"] == "Apple M4 Pro", "the hardware is known before the first sample")
    }

    @Test func eachFactIsOnceAndNoLiveRateOrAddressIsHere() {
        let groups = Self.groups(Self.sample())
        let labels = groups.flatMap { group in group.rows.map { "\(group.title).\($0.label)" } }
        #expect(Set(labels).count == labels.count, "\(labels)")
        #expect(labels.count == 15)
        // The notes are the existing sentences; they name Used and Public IP in passing. Rows are
        // what the page says about this Mac, and none of them is a rate, a share or an address.
        let rowTexts = groups.flatMap { group in group.rows.flatMap { [$0.label, $0.value ?? "", $0.note ?? ""] } }
        for live in ["/s", "Usage", "Idle", "Read", "Write", "Download", "Upload", "Used", "Available", "Free",
                     "%", "192.168", "fe80", "203.0.113", "Public IP", "Local IP"] {
            let hit = rowTexts.first { $0.contains(live) }
            #expect(hit == nil, "\(live) in \(hit ?? "")")
        }
    }

    @Test func memoryPressureAtWarningOrCriticalIsAStatusLine() throws {
        for pressure in ["warning", "critical"] {
            let memory = try #require(Self.groups(Self.sample(pressure: pressure)).first { $0.title == "Memory" })
            let row = try #require(memory.rows.first { $0.label == "Pressure" })
            #expect(row.tone == .needsAttention, "\(pressure)")
            #expect(row.value == pressure.capitalized)
        }
        let normal = try #require(Self.groups(Self.sample()).first { $0.title == "Memory" })
        #expect(normal.rows.first { $0.label == "Pressure" }?.tone == nil)
    }

    @Test func onlyTheVolumeNameMayTruncate() {
        let groups = Self.groups(Self.sample(diskName: String(repeating: "Macintosh HD System Volume ", count: 8)))
        let truncating = groups.flatMap(\.rows).filter(\.truncatesInTheMiddle)
        #expect(truncating.map(\.label) == ["System volume (/)"])
    }

    @Test func interfaceNamesThatAreOmittedOrMissingAreSaidSo() {
        let omitted = SettingsNetworkInformationPresentation(snapshot: Self.sample(names: ["en0", "bad\u{0007}name"])).value
        let group = SystemInfoContent.networkGroup(omitted)
        #expect(group.rows[0].value == "en0")
        #expect(group.rows[0].note == "Some reported names are not shown")
        let none = SystemInfoContent.networkGroup(SettingsNetworkInformationPresentation(snapshot: Self.sample(names: [])).value)
        #expect(none.rows[0].value == "None reported")
        let unknown = SystemInfoContent.networkGroup(SettingsNetworkInformationPresentation(snapshot: Self.sample(names: nil)).value)
        #expect(unknown.rows[0].value == nil)
    }

    // MARK: The page

    private func page(_ snapshot: CombinedUsageSnapshot?) throws -> (SettingsProviderPagesTests.Fixture, SettingsView) {
        let fixture = try SettingsProviderPagesTests.fixture()
        let settings = SettingsView(
            configuration: fixture.configuration, actions: fixture.actions,
            notificationPreferences: fixture.preferences, notificationService: fixture.notificationService,
            cpuInformationPresentation: SettingsCPUInformationPresentation(snapshot: snapshot),
            ramInformationPresentation: SettingsRAMInformationPresentation(snapshot: snapshot),
            diskInformationPresentation: SettingsDiskInformationPresentation(snapshot: snapshot),
            networkInformationPresentation: SettingsNetworkInformationPresentation(snapshot: snapshot))
        return (fixture, settings)
    }

    @Test func thePageShowsEachRowOnceAsOneLabelAndValueElement() throws {
        let (fixture, settings) = try page(Self.sample())
        defer { fixture.cleanup() }
        try AccessibilityHostedView(settings.hostedPage(.systemInfo, height: 1100), width: SettingsWindowMetrics.contentWidth) { hosted in
            let expected: [(String, String)] = [
                ("Model", "Apple M4 Pro"), ("Cores", "14 physical, 14 logical"),
                ("Core groups", "Performance · 10 cores, Efficiency · 4 cores"),
                ("Compressed", "3.1 GiB"), ("Wired", "2.4 GiB"), ("Swap", "1.2 GiB"), ("Pressure", "Normal"),
                ("System volume (/)", "Macintosh HD"), ("Reported interface names", "en0 · utun3"),
            ]
            for (label, value) in expected {
                let matches = hosted.items.filter { $0.label == label }
                #expect(matches.count == 1, "\(label): \(hosted.items)")
                #expect(matches.first?.value == value, "\(label)")
            }
            #expect(hosted.items.filter { $0.label == "Sampled" }.count == 3)
            #expect(hosted.items.filter { $0.label == "Traffic sampled" }.count == 1)
            for note in SystemInfoContent.groups(
                cpu: settings.cpuInformationPresentation.value, ram: settings.ramInformationPresentation.value,
                disk: settings.diskInformationPresentation.value, network: settings.networkInformationPresentation.value
            ).flatMap(\.notes) {
                #expect(hosted.staticTexts.filter { $0 == note }.count == 1, "\(note)")
            }
            #expect(hosted.buttons.isEmpty, "read-only: no button \(hosted.buttons)")
            #expect(!hosted.items.contains { $0.role == "AXCheckBox" || $0.role == "AXPopUpButton" }, "no control: \(hosted.items)")
        }
    }

    @Test func thePageDrawsRealStaleAndEmptyDataInBothAppearances() throws {
        for snapshot in [Self.sample(), Self.sample(availability: .stale(lastSuccessfulAt: Self.sampledAt)), nil] {
            let (fixture, settings) = try page(snapshot)
            defer { fixture.cleanup() }
            for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                let bitmap = try SettingsRendering.bitmap(
                    settings.settingsWindowContent(page: .constant(.systemInfo)),
                    size: NSSize(width: SettingsWindowMetrics.contentWidth, height: SettingsWindowMetrics.defaultHeight),
                    appearance: appearance)
                let area = NSRect(x: SettingsWindowMetrics.sidebarWidth + 2, y: 0, width: 515, height: SettingsWindowMetrics.defaultHeight)
                #expect(SettingsRendering.inkShare(bitmap, in: area) > 0.001, "\(appearance.rawValue)")
            }
        }
    }
}
