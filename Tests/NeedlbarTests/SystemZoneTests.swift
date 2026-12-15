import AppKit
import Foundation
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// The system zone, header and footer (spec 2026-12-15, sections 4.3, 4.4, 4.5 and 7; PR 3): what each
// row says and speaks, and how tall each row and the whole panel are. Everything is synthetic.

// MARK: - Presentation

@Suite("SystemZonePresentation")
@MainActor
struct SystemZonePresentationTests {
    static func presentation(
        _ variant: SystemZoneFixtures.Variant = .init(), local: Bool = true, publicIP: Bool = true
    ) -> SystemDashboardPresentation {
        let now = Date(timeIntervalSince1970: 100_000)
        let system = SystemZoneFixtures.system(variant, at: now)
        return SystemDashboardPresentation(
            snapshot: CombinedUsageSnapshot(
                system: system, providers: [], capturedAt: now, systemAvailability: system.availability),
            configuration: SystemZoneFixtures.configuration(
                providers: [], modules: Set(MonitorModuleID.allCases), localIP: local, publicIP: publicIP),
            now: now)
    }

    // MARK: Used of total

    @Test func ramAndDiskCarryUsedOfTotalForTheTooltipAndTheSpokenValue() {
        let presentation = Self.presentation()
        #expect(presentation.memory.usedOfTotal == "20.5 GiB used of 32.0 GiB")
        #expect(presentation.disk.usedOfTotal == "407.7 GB used of 994.4 GB")
        #expect(presentation.memory.accessibilityValue.contains("20.5 GiB used of 32.0 GiB"))
        #expect(presentation.disk.accessibilityValue.contains("407.7 GB used of 994.4 GB"))
    }

    @Test func theTotalIsUsedPlusFreeWhenThePlatformReportsNone() {
        var variant = SystemZoneFixtures.Variant()
        variant.memoryTotal = nil
        // 22,011,707,392 used + 12,348,030,976 free is exactly 32 GiB.
        #expect(Self.presentation(variant).memory.usedOfTotal == "20.5 GiB used of 32.0 GiB")
    }

    // MARK: Row texts

    @Test func theRamLinesAreFreeAndSwapOnTheLeftAndPressureOnTheRight() {
        let memory = Self.presentation().memory
        #expect(memory.detail == "11.5 GiB free · Swap 1.2 GiB")
        #expect(memory.pressureText == "Pressure normal")
        #expect(memory.pressureWord == "normal")
        for word in ["warning", "critical"] {
            var variant = SystemZoneFixtures.Variant()
            variant.pressure = word
            let pressured = Self.presentation(variant).memory
            #expect(pressured.pressureText == "Pressure \(word)")
            #expect(StatusTone.memoryPressure(pressured.pressureWord) == .warning)
        }
        var unknown = SystemZoneFixtures.Variant()
        unknown.pressure = "weird"
        #expect(Self.presentation(unknown).memory.pressureText == "Pressure —")
        #expect(StatusTone.memoryPressure(Self.presentation(unknown).memory.pressureWord) == nil)
    }

    @Test func theBatteryLineIsThePowerStateAndHealth() {
        #expect(Self.presentation().battery.detail == "Plugged in · Health 96%")
        var unknownHealth = SystemZoneFixtures.Variant()
        unknownHealth.health = nil
        #expect(Self.presentation(unknownHealth).battery.detail == "Plugged in · Health —")
        var charging = SystemZoneFixtures.Variant()
        charging.powerState = .charging
        #expect(Self.presentation(charging).battery.detail == "Charging · Health 96%")
        var noState = SystemZoneFixtures.Variant()
        noState.powerState = nil
        #expect(Self.presentation(noState).battery.detail == "Health 96%")
    }

    @Test func noBatteryIsADashAndNotHidden() {
        var variant = SystemZoneFixtures.Variant()
        variant.noBattery = true
        let presentation = Self.presentation(variant)
        #expect(presentation.battery.isUnavailable)
        #expect(presentation.battery.level == "—")
        #expect(presentation.battery.accessibilityValue == "Unavailable")
        #expect(presentation.systemModuleIDs.contains(.battery))
        #expect(!Self.presentation().battery.isUnavailable)
    }

    // MARK: Spoken values

    @Test func eachRowIsOneStopWithTheSpecsValue() {
        let presentation = Self.presentation()
        #expect(presentation.cpu.accessibilityValue == "21 percent. 14 cores, average 21%, highest 44%")
        #expect(presentation.memory.accessibilityValue
            == "64 percent used. 20.5 GiB used of 32.0 GiB, 11.5 GiB free, swap 1.2 GiB, pressure normal")
        #expect(presentation.disk.accessibilityValue
            == "41 percent used. Macintosh HD, 407.7 GB used of 994.4 GB, 586.7 GB free. Read 1.2 MB/s, write 431.5 KB/s")
        // The rates keep the dashboard's one decimal ("142.0 KB/s"); the spec's sample rounds it.
        #expect(presentation.network.accessibilityValue == "Download 142.0 KB/s, upload 18.0 KB/s")
        #expect(presentation.battery.accessibilityValue == "100 percent, plugged in, health 96 percent")
    }

    @Test func aBatteryWithNoHealthSaysSo() {
        var variant = SystemZoneFixtures.Variant()
        variant.health = nil
        #expect(Self.presentation(variant).battery.accessibilityValue
            == "100 percent, plugged in, health unavailable")
    }

    @Test func aStaleRowsValueStartsStale() {
        var variant = SystemZoneFixtures.Variant()
        variant.cpuStale = true
        variant.memoryStale = true
        variant.diskStale = true
        variant.networkStale = true
        variant.batteryStale = true
        let presentation = Self.presentation(variant)
        for value in [
            presentation.cpu.accessibilityValue, presentation.memory.accessibilityValue,
            presentation.disk.accessibilityValue, presentation.network.accessibilityValue,
            presentation.battery.accessibilityValue,
        ] {
            #expect(value.hasPrefix("Stale, "), "\(value)")
        }
        #expect(!Self.presentation().cpu.accessibilityValue.hasPrefix("Stale"))
    }

    // MARK: IP addresses

    @Test func addressesAppearOnlyWhenTheirOwnSwitchIsOn() {
        let none = Self.presentation(local: false, publicIP: false).network
        #expect(none.primaryLocalAddress == nil && none.additionalLocalAddresses.isEmpty && none.publicIPAddress == nil)
        let local = Self.presentation(local: true, publicIP: false).network
        #expect(local.primaryLocalAddress == "192.168.0.12")
        #expect(local.additionalLocalAddresses == ["fe80::1c2a:44ff:fe10:9b3e"])
        #expect(local.publicIPAddress == nil)
        let publicOnly = Self.presentation(local: false, publicIP: true).network
        #expect(publicOnly.primaryLocalAddress == nil)
        #expect(publicOnly.publicIPAddress == "203.0.113.7")
    }
}

// MARK: - Layout

@Suite("SystemZoneLayout", .serialized, .mainActorHangGuard)
@MainActor
struct SystemZoneLayoutTests {
    typealias Fixtures = SystemZoneFixtures

    /// Header 36, a hairline, the zone, a hairline, footer 36.
    static func emptyPanel() throws -> CGFloat {
        try Fixtures.height(Fixtures.model(providers: [], modules: []))
    }

    /// One system module's row height: the panel with only it, less the empty panel and the zone's
    /// 4 + 4 padding.
    static func rowHeight(
        _ module: MonitorModuleID, variant: Fixtures.Variant = .init(), ip: Bool = false
    ) throws -> CGFloat {
        let one = try Fixtures.height(Fixtures.model(variant, providers: [], modules: [module], ip: ip))
        return one - (try emptyPanel()) - 8
    }

    // MARK: Heights

    @Test func headerAndFooterAre36AndTheHairlinesAre1() throws {
        // Header 36 + hairline 1 + hairline 1 + footer 36, with no zone at all.
        #expect(try Self.emptyPanel() == 74)
    }

    @Test func theEverydayPanelIs597() throws {
        let height = try Fixtures.height(Fixtures.model())
        #expect(abs(height - 597) <= 2, "everyday panel \(height)")
    }

    @Test func everyModuleAndFourProvidersFitTheBudgetAndMatchTheTable() throws {
        let four = try Fixtures.height(Fixtures.model(providers: [.claude, .codex, .gemini, .cursor]))
        #expect(four <= 680, "four providers, no IP rows: \(four)")
        #expect(abs(four - 671) <= 2, "four providers \(four)")
        let withAddresses = try Fixtures.height(Fixtures.model(providers: [.claude, .codex, .gemini, .cursor], ip: true))
        #expect(abs(withAddresses - 731) <= 2, "with IP rows \(withAddresses)")
    }

    @Test func theTableOfWholePanels() throws {
        let allSystem = Set(MonitorModuleID.allCases).subtracting([.ai])
        #expect(abs(try Fixtures.height(Fixtures.model(providers: [.claude, .codex, .gemini], modules: [.ai])) - 300) <= 2)
        #expect(abs(try Fixtures.height(Fixtures.model(providers: [], modules: allSystem)) - 370) <= 2)
        #expect(abs(try Fixtures.height(Fixtures.model(providers: [.claude])) - 471) <= 2)
    }

    @Test func eachSystemRowHasItsHeight() throws {
        let expected: [(MonitorModuleID, CGFloat)] = [
            (.cpu, 38), (.memory, 54), (.disk, 86), (.network, 68), (.battery, 38),
        ]
        for (module, height) in expected {
            // The row's own 8 + 8 padding is inside it; a lone row has no hairline.
            let measured = try Self.rowHeight(module)
            #expect(measured == height, "\(module): \(measured)")
        }
    }

    @Test func staleRowsKeepTheirHeightAndTheWholePanelDoesNotMove() throws {
        let fresh = try Fixtures.height(Fixtures.model())
        var variant = Fixtures.Variant()
        variant.cpuStale = true
        variant.memoryStale = true
        variant.diskStale = true
        variant.networkStale = true
        variant.batteryStale = true
        #expect(try Fixtures.height(Fixtures.model(variant)) == fresh)
    }

    @Test func noBatteryAndAMemoryPressureWarningKeepTheirHeight() throws {
        let fresh = try Fixtures.height(Fixtures.model())
        var noBattery = Fixtures.Variant()
        noBattery.noBattery = true
        #expect(try Fixtures.height(Fixtures.model(noBattery)) == fresh)
        for word in ["warning", "critical"] {
            var pressured = Fixtures.Variant()
            pressured.pressure = word
            #expect(try Fixtures.height(Fixtures.model(pressured)) == fresh, "\(word)")
        }
    }

    @Test func theThreeAddressLinesAddSixtyClosedAndEachFollowsItsOwnSwitch() throws {
        let none = try Self.rowHeight(.network)
        #expect(none == 68)
        #expect(try Self.rowHeight(.network, ip: true) - none == 60)
        let local = try Fixtures.height(Fixtures.model(providers: [], modules: [.network], localIP: true, publicIP: false))
        let publicOnly = try Fixtures.height(Fixtures.model(providers: [], modules: [.network], localIP: false, publicIP: true))
        let base = try Fixtures.height(Fixtures.model(providers: [], modules: [.network]))
        // The local switch brings the local line and the additional-addresses line (the fixture has two).
        #expect(local - base == 40)
        #expect(publicOnly - base == 20)
    }

    @Test func aMachineWithOneLocalAddressHasNoAdditionalAddressesLine() throws {
        var variant = Fixtures.Variant()
        variant.localIPs = ["192.168.0.12"]
        let base = try Fixtures.height(Fixtures.model(variant, providers: [], modules: [.network]))
        let local = try Fixtures.height(Fixtures.model(variant, providers: [], modules: [.network], localIP: true))
        #expect(local - base == 20)
    }

    // MARK: Hosted

    private func hostedPanel(
        _ model: SystemDashboardModel, height: CGFloat = 2_000, _ body: (AccessibilityHostedView) throws -> Void
    ) throws {
        let view = SystemDashboardPopoverView(model: model, layout: SystemDashboardPopoverLayout(height: height))
        try AccessibilityHostedView(view, body: body)
    }

    @Test func eachRowSpeaksItsOwnSummary() throws {
        let model = try Fixtures.model()
        try hostedPanel(model) { hosted in
            let presentation = model.presentation
            let values = [
                "CPU": presentation.cpu.accessibilityValue, "RAM": presentation.memory.accessibilityValue,
                "Disk": presentation.disk.accessibilityValue, "Network": presentation.network.accessibilityValue,
                "Battery": presentation.battery.accessibilityValue,
            ]
            for (title, value) in values {
                let row = try #require(hosted.items.first { $0.label == title }, "\(title): \(hosted.items)")
                #expect(row.value == value, "\(title)")
            }
            // The old rows' labels, the cores image and the legends are no longer separate stops.
            for label in ["CPU cores", "Usage", "Idle", "Used", "Available", "Level", "Status", "Health"] {
                #expect(!hosted.items.contains { $0.label == label }, "\(label) is still a stop")
            }
            #expect(!hosted.staticTexts.contains("System dashboard"))
        }
    }

    @Test func staleRowsSpeakTheirStaleness() throws {
        var variant = Fixtures.Variant()
        variant.cpuStale = true
        try hostedPanel(try Fixtures.model(variant)) { hosted in
            let cpu = try #require(hosted.items.first { $0.label == "CPU" })
            #expect(cpu.value.hasPrefix("Stale, 21 percent"), "\(cpu.value)")
            let ram = try #require(hosted.items.first { $0.label == "RAM" })
            #expect(!ram.value.hasPrefix("Stale"))
        }
    }

    @Test func addressLinesAreTheirOwnElementsAndTheDisclosureOpensTheRest() throws {
        let model = try Fixtures.model(providers: [], modules: [.network], ip: true)
        try hostedPanel(model) { hosted in
            let local = try #require(hosted.items.first { $0.label == "Local IP" }, "\(hosted.items)")
            #expect(local.value == "192.168.0.12")
            let publicIP = try #require(hosted.items.first { $0.label == "Public IP" })
            #expect(publicIP.value == "203.0.113.7")
            #expect(!hosted.items.contains { $0.label == "Additional local IP" })
            try hosted.press(role: "AXDisclosureTriangle", label: "Additional addresses")
            let other = try #require(hosted.items.first { $0.label == "Additional local IP" }, "\(hosted.items)")
            #expect(other.value == "fe80::1c2a:44ff:fe10:9b3e")
        }
    }

    @Test func noAddressLineAppearsWithItsSwitchOff() throws {
        try hostedPanel(try Fixtures.model(providers: [], modules: [.network])) { hosted in
            for label in ["Local IP", "Public IP", "Additional addresses"] {
                #expect(!hosted.items.contains { $0.label == label }, "\(label)")
            }
        }
    }

    @Test func theValueCarriesUsedOfTotalAsItsTooltip() throws {
        let view = SystemRowLine(label: "RAM", value: "64%", valueHelp: "20.5 GiB used of 32.0 GiB") { EmptyView() }
        try AccessibilityHostedView(view, width: 288) { hosted in
            #expect(hosted.items.contains { $0.help == "20.5 GiB used of 32.0 GiB" }, "\(hosted.items)")
        }
    }

    @Test func theColumnsHoldTheirContentAtTheLongestStrings() throws {
        // The longest right-hand texts the zone can show, at full size.
        var variant = Fixtures.Variant()
        variant.pressure = "critical"
        variant.powerState = .onBattery
        variant.health = 100
        let model = try Fixtures.model(variant)
        try hostedPanel(model) { hosted in
            let drawn = try #require(hosted.bitmap())
            for title in ["CPU", "RAM", "Disk", "Battery"] {
                let frame = try #require(hosted.frame(role: "AXStaticText", label: title), "\(title)")
                let row = hosted.viewRect(forAccessibilityFrame: frame)
                // Line 1 sits 8 below the row's top: label at x 16, value at x 88, right region 164 to 304.
                let line = NSRect(x: 0, y: row.minY, width: 320, height: 22)
                let label = drawn.inkColumns(in: NSRect(x: 0, y: line.minY, width: 88, height: 22))
                let labelFirst = try #require(label.first, "\(title) label has no ink"), labelLast = try #require(label.last)
                #expect(labelFirst >= 15.5 && labelLast < 88, "\(title) label \(labelFirst)...\(labelLast)")
                let value = drawn.inkColumns(in: NSRect(x: 88, y: line.minY, width: 76, height: 22))
                #expect(try #require(value.last, "\(title) value has no ink") < 152, "\(title) value ends at \(value.last ?? -1)")
                let right = drawn.inkColumns(in: NSRect(x: 164, y: line.minY, width: 156, height: 22))
                #expect(try #require(right.last, "\(title) right region has no ink") <= 304.5, "\(title) right region ends at \(right.last ?? -1)")
            }
            // The battery text starts inside its region, right of the value column.
            let battery = hosted.viewRect(forAccessibilityFrame: try #require(hosted.frame(role: "AXStaticText", label: "Battery")))
            let text = drawn.inkColumns(in: NSRect(x: 152, y: battery.minY, width: 168, height: 22))
            let textFirst = try #require(text.first, "the battery text has no ink"), textLast = try #require(text.last)
            #expect(textFirst >= 160, "the battery text starts at \(textFirst)")
            #expect(textLast > 296 && textLast <= 304.5, "and ends at \(textLast)")
            // The pressure word and the free-and-swap text share line 2 without touching.
            let ram = hosted.viewRect(forAccessibilityFrame: try #require(hosted.frame(role: "AXStaticText", label: "RAM")))
            let detail = NSRect(x: 0, y: ram.minY + 8 + 22 + 2, width: 320, height: 14)
            let runEnd = try #require(drawn.firstRunEnd(in: detail, gap: 8), "no left text")
            let columns = drawn.inkColumns(in: detail)
            let pressureStart = try #require(columns.first { $0 > runEnd + 8 })
            #expect(pressureStart - runEnd >= 8, "the left text ends at \(runEnd), pressure starts at \(pressureStart)")
            #expect((columns.last ?? 0) <= 304.5)
        }
    }

    @Test func aStaleRowShowsTheWarningInsteadOfTheBars() throws {
        var variant = Fixtures.Variant()
        variant.cpuStale = true
        try hostedPanel(try Fixtures.model(variant, providers: [], modules: [.cpu])) { hosted in
            let drawn = try #require(hosted.bitmap())
            let cpu = hosted.viewRect(forAccessibilityFrame: try #require(hosted.frame(role: "AXStaticText", label: "CPU")))
            let right = drawn.inkColumns(in: NSRect(x: 164, y: cpu.minY, width: 156, height: 22))
            // "Stale" and its symbol are about 50 pt wide at the right edge; 14 bars would start at 164.
            let first = try #require(right.first, "the stale mark has no ink")
            #expect(first > 230, "ink starts at \(first)")
        }
    }
}
