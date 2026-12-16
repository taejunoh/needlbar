import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore
import NeedlbarSettingsStudioReviewSupport

@Suite("SettingsCPUInformation")
@MainActor
struct SettingsCPUInformationTests {
    @Test func freshUsageDerivesIdleAndPerCoreActivity() {
        let capturedAt = Date(timeIntervalSince1970: 40_000)
        let presentation = SettingsCPUInformationPresentation(snapshot: Self.snapshot(
            usage: 25,
            perCore: [10, 40, 25],
            availability: .fresh(capturedAt: capturedAt)
        ))

        #expect(presentation.value.totalUsagePercent == 25)
        #expect(presentation.value.idlePercent == 75)
        #expect(presentation.value.perCorePercents == [10, 40, 25])
        #expect(presentation.value.status == .fresh(capturedAt: capturedAt))
        #expect(presentation.value.sampledText == capturedAt.formatted(date: .abbreviated, time: .shortened))
    }

    @Test func staleSamplesFromDifferentDaysSayDifferentSuccessfulDates() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let firstSuccess = try #require(calendar.date(from: DateComponents(
            year: 2026, month: 9, day: 28, hour: 17, minute: 13
        )))
        let secondSuccess = try #require(calendar.date(from: DateComponents(
            year: 2026, month: 9, day: 29, hour: 17, minute: 13
        )))
        let failedAttempt = try #require(calendar.date(from: DateComponents(
            year: 2026, month: 9, day: 30, hour: 17, minute: 13
        )))
        let first = SettingsCPUInformationPresentation(snapshot: Self.snapshot(
            usage: 25, perCore: [25], availability: .stale(lastSuccessfulAt: firstSuccess), capturedAt: failedAttempt
        ))
        let second = SettingsCPUInformationPresentation(snapshot: Self.snapshot(
            usage: 25, perCore: [25], availability: .stale(lastSuccessfulAt: secondSuccess), capturedAt: failedAttempt
        ))
        let firstText = first.value.sampledText
        let secondText = second.value.sampledText

        #expect(firstText.hasPrefix("Last known · "))
        #expect(firstText.contains(firstSuccess.formatted(date: .abbreviated, time: .shortened)))
        #expect(secondText.contains(secondSuccess.formatted(date: .abbreviated, time: .shortened)))
        #expect(firstText != secondText)
        #expect(!firstText.contains(failedAttempt.formatted(date: .abbreviated, time: .shortened)))
    }

    @Test func freshToUnavailableOrMissingAvailabilityClearsPriorActivityAndSampleTime() {
        let sampledAt = Date(timeIntervalSince1970: 45_000)
        let freshSnapshot = Self.snapshot(
            usage: 25,
            perCore: [20, 30],
            availability: .fresh(capturedAt: sampledAt)
        )
        let presentation = SettingsCPUInformationPresentation(snapshot: freshSnapshot)

        presentation.update(snapshot: Self.snapshot(
            usage: 25,
            perCore: [20, 30],
            availability: .unavailable(code: "cpuUnavailable")
        ))

        #expect(presentation.value.totalUsagePercent == nil)
        #expect(presentation.value.idlePercent == nil)
        #expect(presentation.value.perCorePercents == nil)
        #expect(presentation.value.lastSuccessfulAt == nil)
        #expect(presentation.value.status == .unavailable)
        #expect(presentation.value.hardware?.name == "Apple M5 Pro")

        let missingAvailability = CombinedUsageSnapshot(
            system: freshSnapshot.system,
            providers: [],
            capturedAt: sampledAt.addingTimeInterval(30),
            systemAvailability: [:]
        )
        presentation.update(snapshot: missingAvailability)

        #expect(presentation.value.totalUsagePercent == nil)
        #expect(presentation.value.idlePercent == nil)
        #expect(presentation.value.perCorePercents == nil)
        #expect(presentation.value.lastSuccessfulAt == nil)
        #expect(presentation.value.status == .unavailable)
        #expect(presentation.value.hardware?.name == "Apple M5 Pro")
    }

    @Test func warmingUpDoesNotTurnHardwarePresenceIntoZeroActivity() {
        let presentation = SettingsCPUInformationPresentation(snapshot: Self.snapshot(
            usage: nil,
            perCore: [],
            availability: .unavailable(code: "cpuWarmingUp")
        ))

        #expect(presentation.value.hardware?.name == "Apple M5 Pro")
        #expect(presentation.value.status == .warmingUp)
        #expect(presentation.value.reason == "Waiting for the first CPU sample")
        #expect(presentation.value.totalUsagePercent == nil)
        #expect(presentation.value.idlePercent == nil)
        #expect(presentation.value.perCorePercents == nil)
    }

    @Test func staleUsageUsesLastSuccessfulSampleTimeInsteadOfSnapshotCaptureTime() {
        let lastSuccess = Date(timeIntervalSince1970: 50_000)
        let failedAttempt = Date(timeIntervalSince1970: 60_000)
        let presentation = SettingsCPUInformationPresentation(snapshot: Self.snapshot(
            usage: 25,
            perCore: [10, 40],
            availability: .stale(lastSuccessfulAt: lastSuccess),
            capturedAt: failedAttempt
        ))

        #expect(presentation.value.status == .stale(lastSuccessfulAt: lastSuccess))
        #expect(presentation.value.lastSuccessfulAt == lastSuccess)
        #expect(presentation.value.lastSuccessfulAt != failedAttempt)
        #expect(presentation.value.totalUsagePercent == 25)
        #expect(presentation.value.idlePercent == 75)
        #expect(presentation.value.perCorePercents == [10, 40])
    }

    @Test func unavailableCPUDoesNotExposeOrphanedActivityNumbers() {
        let presentation = SettingsCPUInformationPresentation(snapshot: Self.snapshot(
            usage: 25,
            perCore: [10, 40],
            availability: .unavailable(code: "cpuUnavailable")
        ))

        #expect(presentation.value.status == .unavailable)
        #expect(presentation.value.reason == "CPU information is unavailable")
        #expect(presentation.value.totalUsagePercent == nil)
        #expect(presentation.value.idlePercent == nil)
        #expect(presentation.value.perCorePercents == nil)
        #expect(presentation.value.hardware?.physicalCoreCount == 15)
    }

    @Test func missingSystemAndOptionalCPUFieldsStayEmpty() {
        let missingSystem = CombinedUsageSnapshot(
            system: nil,
            providers: [],
            capturedAt: .distantPast,
            systemAvailability: [.cpu: .unavailable(code: "cpuUnavailable")]
        )
        let missingFields = SettingsCPUInformationPresentation(snapshot: Self.snapshot(
            usage: nil,
            perCore: [],
            availability: .fresh(capturedAt: Date(timeIntervalSince1970: 70_000)),
            hardware: CPUHardwareInfo(name: nil, physicalCoreCount: nil, logicalCoreCount: nil)
        ))

        #expect(SettingsCPUInformationPresentation(snapshot: missingSystem).value.status == .unavailable)
        #expect(missingFields.value.hardware?.name == nil)
        #expect(missingFields.value.hardware?.physicalCoreCount == nil)
        #expect(missingFields.value.hardware?.logicalCoreCount == nil)
        #expect(missingFields.value.totalUsagePercent == nil)
        #expect(missingFields.value.idlePercent == nil)
        #expect(missingFields.value.perCorePercents == nil)
    }

    @Test func reviewFixtureKeepsDeterministicAppleSiliconCPUData() {
        let snapshot = SettingsStudioReviewFixtures.cpuSnapshot()
        let cpu = snapshot.system?.cpu

        #expect(cpu?.hardware?.name == "Apple M5 Pro")
        #expect(cpu?.hardware?.physicalCoreCount == 15)
        #expect(cpu?.hardware?.logicalCoreCount == 15)
        #expect(cpu?.hardware?.coreGroups.map(\.name) == ["Super", "Performance"])
        #expect(cpu?.totalUsage?.value == 25)
        #expect(cpu?.perCoreUsage.count == 15)
        #expect(cpu?.perCoreUsage.allSatisfy { $0.value == 25 } == true)
        #expect(snapshot.systemAvailability[.cpu] == .fresh(capturedAt: Date(timeIntervalSince1970: 1_790_755_200)))
    }

    private static func snapshot(
        usage: Double?,
        perCore: [Double],
        availability: MetricAvailability,
        capturedAt: Date = Date(timeIntervalSince1970: 30_000),
        hardware: CPUHardwareInfo = CPUHardwareInfo(
            name: "Apple M5 Pro",
            physicalCoreCount: 15,
            logicalCoreCount: 15,
            coreGroups: [
                CPUHardwareInfo.CoreGroup(name: "Super", physicalCoreCount: 5)!,
                CPUHardwareInfo.CoreGroup(name: "Performance", physicalCoreCount: 10)!,
            ]
        )
    ) -> CombinedUsageSnapshot {
        let system = SystemMetricsSnapshot(
            capturedAt: capturedAt,
            cpu: .init(totalUsage: usage.flatMap(MetricPercentage.init),
                       perCoreUsage: perCore.compactMap(MetricPercentage.init), hardware: hardware),
            memory: .init(usedBytes: nil, freeBytes: nil, swapUsedBytes: nil, pressure: nil),
            disks: [],
            network: .init(uploadBytesPerSecond: nil, downloadBytesPerSecond: nil,
                           localIPAddresses: [], publicIPAddress: nil),
            battery: .init(level: nil, isCharging: nil, health: nil),
            availability: [.cpu: availability]
        )
        return CombinedUsageSnapshot(
            system: system,
            providers: [],
            capturedAt: capturedAt,
            systemAvailability: [.cpu: availability]
        )
    }
}
