import Foundation
import NeedlbarCore

/// One label-and-value row of the System Info page.
struct SystemInfoRow: Equatable, Identifiable {
    let label: String
    /// Nil when the fact is not known: the row says "—", and VoiceOver "Unavailable".
    let value: String?
    /// Set for memory pressure at warning or critical: the value is drawn as a status line.
    var tone: StatusTone?
    /// Only a volume name may truncate (in the middle, with the full text as tooltip and value).
    var truncatesInTheMiddle = false
    /// A second line under the value, for a note about the value itself.
    var note: String?

    var id: String { label }
    var displayValue: String { value ?? "—" }
    var accessibilityValue: String { value ?? "Unavailable" }
}

struct SystemInfoGroup: Equatable, Identifiable {
    let title: String
    let rows: [SystemInfoRow]
    /// Captions under the group, each said once.
    let notes: [String]

    var id: String { title }
}

/// The facts of the four hardware cards, as read-only rows. Built from the four existing
/// presentation values; nothing here is a live rate or a quota. The dashboard shows those.
enum SystemInfoContent {
    static func groups(
        cpu: SettingsCPUInformationValue,
        ram: SettingsRAMInformationValue,
        disk: SettingsDiskInformationValue,
        network: SettingsNetworkInformationValue
    ) -> [SystemInfoGroup] {
        [cpuGroup(cpu), memoryGroup(ram), diskGroup(disk), networkGroup(network)]
    }

    static func cpuGroup(_ value: SettingsCPUInformationValue) -> SystemInfoGroup {
        let hardware = value.hardware
        let name = hardware?.name
        let counts = [
            hardware?.physicalCoreCount.map { "\($0) physical" },
            hardware?.logicalCoreCount.map { "\($0) logical" },
        ].compactMap { $0 }
        let groups = hardware?.coreGroups.map { "\($0.name) · \($0.physicalCoreCount) cores" } ?? []
        return SystemInfoGroup(title: "CPU", rows: [
            SystemInfoRow(label: "Model", value: name),
            SystemInfoRow(label: "Cores", value: counts.isEmpty ? nil : counts.joined(separator: ", ")),
            SystemInfoRow(label: "Core groups", value: groups.isEmpty ? nil : groups.joined(separator: ", ")),
            SystemInfoRow(label: "Sampled", value: value.sampledText),
        ], notes: [])
    }

    static func memoryGroup(_ value: SettingsRAMInformationValue) -> SystemInfoGroup {
        let pressure = value.pressure
        return SystemInfoGroup(title: "Memory", rows: [
            SystemInfoRow(label: "Total", value: gibibytes(value.totalBytes)),
            SystemInfoRow(label: "Compressed", value: gibibytes(value.compressedBytes)),
            SystemInfoRow(label: "Wired", value: gibibytes(value.wiredBytes)),
            SystemInfoRow(label: "Swap", value: gibibytes(value.swapUsedBytes)),
            SystemInfoRow(label: "Pressure", value: pressure?.capitalized, tone: StatusTone.memoryPressure(pressure)),
            SystemInfoRow(label: "Sampled", value: value.sampledText),
        ], notes: ["Compressed and Wired are included in Used. Swap uses disk space."])
    }

    static func diskGroup(_ value: SettingsDiskInformationValue) -> SystemInfoGroup {
        SystemInfoGroup(title: "Disk", rows: [
            SystemInfoRow(label: "System volume (/)", value: value.name, truncatesInTheMiddle: true),
            SystemInfoRow(label: "Total", value: value.totalBytes.map { SystemDashboardPresentation.decimalBytes($0) }),
            SystemInfoRow(label: "Sampled", value: value.sampledText),
        ], notes: ["Capacity is for the system volume. I/O is for its backing device and may include other volumes."])
    }

    static func networkGroup(_ value: SettingsNetworkInformationValue) -> SystemInfoGroup {
        let names = value.interfaceNames.flatMap { $0.isEmpty ? nil : $0.joined(separator: " · ") }
        let known = value.interfaceNames != nil
        let label = value.metadataIsStale ? "Last known interface names" : "Reported interface names"
        let omitted = value.interfaceNamesOmitted ? "Some reported names are not shown" : nil
        return SystemInfoGroup(title: "Network", rows: [
            SystemInfoRow(
                label: label,
                value: names ?? (known ? "None reported" : nil),
                note: omitted),
            SystemInfoRow(label: "Traffic sampled", value: value.trafficSampledText),
        ], notes: [
            "Combined traffic across reported network interfaces. May include loopback and VPN traffic.",
            "Public IP may be cached; the traffic sample time is not its lookup time.",
        ])
    }

    private static func gibibytes(_ bytes: UInt64?) -> String? {
        bytes.map { SystemDashboardPresentation.binaryBytes($0) }
    }
}
