import AppKit
import Foundation
import ObjectiveC
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// What the system zone puts on screen, read from the hosted panel as a pixel or a hover would find it
// (spec 2026-12-15, sections 4.3 and 7): the columns at both content widths, the RAM line at its
// longest, the tooltips, the stale mark and the dimming of each row, and the panel growing with the
// addresses. Everything is synthetic.
@Suite("SystemZoneDrawn", .serialized, .mainActorHangGuard)
@MainActor
struct SystemZoneDrawnTests {
    typealias Fixtures = SystemZoneFixtures

    static let fiveRows = ["CPU", "RAM", "Disk", "Network", "Battery"]
    static let mib = 1_048_576.0

    // MARK: Hosting

    /// The whole panel, 320 wide and tall enough not to scroll. With `legacyScrollers` it is built
    /// while the system says its scroll bars are always visible (a mouse is plugged in, or System
    /// Settings says so), and a `height` shorter than the content makes it scroll, so the bar takes
    /// its width (17 pt, 15 on macOS 15). `contentWidth` is what the rows have: 288, or that much less.
    private func panel(
        _ model: SystemDashboardModel,
        legacyScrollers: Bool = false,
        height: CGFloat = 2_000,
        _ body: (AccessibilityHostedView, _ contentWidth: CGFloat) throws -> Void
    ) throws {
        let layout = SystemDashboardPopoverLayout(height: height)
        func build() -> NSHostingView<AnyView> {
            NSHostingView(
                rootView: AnyView(
                    SystemDashboardPopoverView(model: model, layout: layout).frame(width: 320, alignment: .topLeading)))
        }
        if !legacyScrollers {
            try AccessibilityHostedView(view: build(), width: 320) { try body($0, 288) }
            return
        }
        // The system's scroll bar style is read when a scroll view is made, so the panel is built
        // and first laid out while it says "legacy".
        try LegacyScrollers.whileActive {
            let hosting = build()
            try AccessibilityHostedView(view: hosting, width: 320) { hosted in
                let scrollView = try #require(Self.scrollView(in: hosting), "the panel has no scroll view")
                hosted.settle()
                let contentWidth = scrollView.contentSize.width - 32
                #expect(scrollView.scrollerStyle == .legacy && contentWidth < 280, "content is \(contentWidth) wide")
                try body(hosted, contentWidth)
            }
        }
    }

    private static func scrollView(in view: NSView) -> NSScrollView? {
        if let scrollView = view as? NSScrollView { return scrollView }
        for child in view.subviews { if let found = scrollView(in: child) { return found } }
        return nil
    }

    /// The row's line 1, as a rectangle in the hosted view: the element's own frame, which is the
    /// content box, so no padding is in it.
    private func row(_ hosted: AccessibilityHostedView, _ title: String) throws -> NSRect {
        let frame = try #require(hosted.frame(role: "AXStaticText", label: title), "\(title): \(hosted.items)")
        return hosted.viewRect(forAccessibilityFrame: frame)
    }

    private static func width(of text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 11)]).width
    }

    // MARK: Columns

    /// Each row's three columns hold their content, measured from the row's own content box: the
    /// label inside 72, the value inside the next 64, and the right region inside what is left.
    private func checkColumns(
        _ hosted: AccessibilityHostedView, _ drawn: DrawnBitmap, titles: [String] = SystemZoneDrawnTests.fiveRows,
        contentWidth: CGFloat
    ) throws {
        for title in titles {
            let content = try row(hosted, title)
            #expect(abs(content.minX - 16) <= 0.5, "\(title) starts at x \(content.minX)")
            #expect(abs(content.width - contentWidth) <= 0.5, "\(title) is \(content.width) wide, not \(contentWidth)")
            let x0 = content.minX, top = content.minY
            let label = drawn.inkColumns(in: NSRect(x: x0, y: top, width: 72, height: 22))
            let labelFirst = try #require(label.first, "\(title) label has no ink")
            #expect(labelFirst >= x0 - 0.5, "\(title) label starts at \(labelFirst)")
            let value = drawn.inkColumns(in: NSRect(x: x0 + 72, y: top, width: 64, height: 22))
            if title != "Network" {
                let end = try #require(value.last, "\(title) value has no ink")
                #expect(end < x0 + 136, "\(title) value ends at \(end)")
            }
            let right = drawn.inkColumns(in: NSRect(x: x0 + 148, y: top, width: content.width - 148 + 12, height: 22))
            if title != "Network" {
                let end = try #require(right.last, "\(title) right region has no ink")
                #expect(end <= content.maxX + 0.5, "\(title) right region ends at \(end), the content at \(content.maxX)")
            }
        }
        // The battery text may spill into the gap but not into the value column.
        guard titles.contains("Battery") else { return }
        let battery = try row(hosted, "Battery")
        let text = drawn.inkColumns(in: NSRect(x: battery.minX + 136, y: battery.minY, width: battery.width - 136 + 12, height: 22))
        let first = try #require(text.first, "the battery text has no ink")
        let last = try #require(text.last)
        #expect(first >= battery.minX + 136, "the battery text starts at \(first)")
        // Flush right. The last glyph's side bearing differs between macOS versions (2.5 pt on 15).
        #expect(last <= battery.maxX + 0.5 && last >= battery.maxX - 4, "the battery text ends at \(last), the content at \(battery.maxX)")
    }

    @Test func theColumnsHoldTheirContentAtTheLongestStrings() throws {
        var variant = Fixtures.Variant()
        variant.pressure = "critical"
        variant.powerState = .onBattery
        variant.health = 100
        try panel(try Fixtures.model(variant)) { hosted, contentWidth in
            #expect(contentWidth == 288)
            try checkColumns(hosted, try #require(hosted.bitmap()), contentWidth: contentWidth)
        }
    }

    @Test func withAlwaysVisibleScrollBarsTheRowsStartWhereTheHeaderDoesAndFitTheNarrowerContent() throws {
        var variant = Fixtures.Variant()
        variant.pressure = "critical"
        variant.powerState = .onBattery
        variant.health = 100
        // CPU, RAM, Disk and Network, in a scroll area 240 high: the panel scrolls, so the bar is there.
        let four = try Fixtures.model(variant, providers: [], modules: [.cpu, .memory, .disk, .network])
        try panel(four, legacyScrollers: true, height: 74 + 240) { hosted, contentWidth in
            // The always-visible bar is 17 pt wide on macOS 27 and 15 pt on macOS 15.
            let barWidth = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
            #expect(barWidth >= 10, "\(barWidth)")
            #expect(abs(contentWidth - (288 - barWidth)) <= 0.5, "\(contentWidth) beside a \(barWidth) pt bar")
            let drawn = try #require(hosted.bitmap())
            try checkColumns(hosted, drawn, titles: ["CPU", "RAM", "Disk"], contentWidth: contentWidth)
            // The header's glyph and the rows' labels begin at the same x.
            let glyph = drawn.inkColumns(in: NSRect(x: 0, y: 0, width: 40, height: 36))
            let labels = drawn.inkColumns(in: NSRect(x: 0, y: try row(hosted, "CPU").minY, width: 72, height: 22))
            let glyphStart = try #require(glyph.first), labelStart = try #require(labels.first)
            #expect(abs(glyphStart - labelStart) <= 1.5, "glyph at \(glyphStart), CPU label at \(labelStart)")
            // The capacity bar and the sparkline took the narrower region (123, not 140) and end at the content's edge.
            let ram = try row(hosted, "RAM")
            // The fill is 64% of the region: it ends at 243 in a 123 pt region, 254 in a 140 pt one.
            let bar = drawn.inkColumns(in: NSRect(x: ram.minX + 148, y: ram.minY + 8, width: 140, height: 6))
            let fillEnd = ram.minX + 148 + (contentWidth - 148) * 0.6406
            #expect(abs((bar.last ?? 0) - fillEnd) <= 1.5, "the bar's fill ends at \(bar.last ?? -1), not \(fillEnd)")
            #expect(abs((bar.first ?? 0) - (ram.minX + 148)) <= 1, "and starts at \(bar.first ?? -1)")
            let disk = try row(hosted, "Disk")
            let plot = drawn.inkColumns(
                in: NSRect(x: disk.minX + 148, y: disk.minY + 22 + 2 + 14 + 4, width: 140, height: 28))
            #expect(abs((plot.last ?? 0) - disk.maxX) <= 3, "the sparkline ends at \(plot.last ?? -1), the content at \(disk.maxX)")
            #expect((plot.first ?? 0) <= disk.minX + 148 + 3 && (plot.first ?? 0) >= disk.minX + 148 - 0.5, "and starts at \(plot.first ?? -1)")
        }
        let battery = try Fixtures.model(variant, providers: [], modules: [.battery])
        try panel(battery, legacyScrollers: true, height: 74 + 40) { hosted, contentWidth in
            try checkColumns(hosted, try #require(hosted.bitmap()), titles: ["Battery"], contentWidth: contentWidth)
        }
    }

    // MARK: RAM line

    private func ramVariant(freeAndSwap mebibytes: Double? = nil) -> Fixtures.Variant {
        var variant = Fixtures.Variant()
        variant.pressure = "warning"
        if let mebibytes {
            variant.memoryFree = UInt64(mebibytes * Self.mib)
            variant.memorySwap = UInt64(mebibytes * Self.mib)
        }
        return variant
    }

    /// The left text's ink width, the gap to the pressure word and the pressure word's width, on RAM line 2.
    private func ramLine(
        _ hosted: AccessibilityHostedView, _ drawn: DrawnBitmap, contentWidth: CGFloat
    ) throws -> (leftWidth: CGFloat, gap: CGFloat, rightWidth: CGFloat, rightEnd: CGFloat) {
        let ram = try row(hosted, "RAM")
        let line = NSRect(x: ram.minX, y: ram.minY + 22 + 2, width: contentWidth + 8, height: 14)
        let columns = drawn.inkColumns(in: line)
        let first = try #require(columns.first, "the RAM line has no ink")
        let leftEnd = try #require(drawn.firstRunEnd(in: line, gap: 7), "no left text")
        let rightStart = try #require(columns.first { $0 > leftEnd + 7 }, "no pressure word")
        let rightEnd = try #require(columns.last)
        return (leftEnd - first, rightStart - leftEnd, rightEnd - rightStart, rightEnd)
    }

    @Test func theLongestRamLineKeepsAWholeTextBesideTheWholePressureWord() throws {
        let variant = ramVariant(freeAndSwap: 888.8)
        let model = try Fixtures.model(variant)
        let memory = model.presentation.memory
        #expect(memory.detail == "888.8 MiB free · Swap 888.8 MiB")
        #expect(memory.detailWhole == "889 MiB free · Swap 889 MiB")
        #expect(memory.pressureText == "Pressure warning")
        try panel(model) { hosted, contentWidth in
            let (left, gap, rightWidth, rightEnd) = try ramLine(hosted, try #require(hosted.bitmap()), contentWidth: contentWidth)
            // The pressure word with its symbol takes about 111 pt of layout, so the full amounts (173)
            // and the word need 292 of the 288: the whole numbers are drawn, and none of them is cut.
            let expected = Self.width(of: memory.detailWhole)
            #expect(Self.width(of: memory.detail) - expected > 15, "the two texts are too alike to tell apart")
            #expect(abs(left - expected) <= 3, "the left text is \(left) wide, \"\(memory.detailWhole)\" needs \(expected)")
            #expect(gap >= 7.5, "the two texts are \(gap) apart")
            #expect(rightWidth > 100, "the pressure word is \(rightWidth) wide")
            #expect(rightEnd <= 16 + contentWidth + 0.5, "the pressure word ends at \(rightEnd)")
        }
    }

    @Test func aRamLineThatFitsKeepsItsDecimals() throws {
        let model = try Fixtures.model(ramVariant())
        let memory = model.presentation.memory
        #expect(memory.detail == "11.5 GiB free · Swap 1.2 GiB")
        try panel(model) { hosted, contentWidth in
            let (left, gap, rightWidth, _) = try ramLine(hosted, try #require(hosted.bitmap()), contentWidth: contentWidth)
            let expected = Self.width(of: memory.detail)
            #expect(Self.width(of: memory.detail) + 8 + rightWidth <= contentWidth)
            #expect(abs(left - expected) <= 3, "the left text is \(left) wide, \"\(memory.detail)\" needs \(expected)")
            #expect(gap >= 7.5)
        }
    }

    @Test func whereTheContentIsNarrowerTheAmountsLoseTheirDecimalsAndNothingIsCut() throws {
        // At 271 the amounts that fit at 288 do not: 11.5 GiB free · Swap 1.2 GiB is fine, so use the
        // longer one the whole numbers are made for.
        let model = try Fixtures.model(ramVariant(freeAndSwap: 888.8), providers: [], modules: [.memory])
        let memory = model.presentation.memory
        try panel(model, legacyScrollers: true, height: 74 + 50) { hosted, contentWidth in
            let (left, gap, rightWidth, rightEnd) = try ramLine(hosted, try #require(hosted.bitmap()), contentWidth: contentWidth)
            let expected = Self.width(of: memory.detailWhole)
            #expect(Self.width(of: memory.detail) - expected > 15, "the two texts are too alike to tell apart")
            #expect(Self.width(of: memory.detailWhole) + 8 + rightWidth <= contentWidth, "the whole numbers do not fit")
            #expect(abs(left - expected) <= 3, "the left text is \(left) wide, \"\(memory.detailWhole)\" needs \(expected)")
            #expect(gap >= 7.5, "the two texts are \(gap) apart")
            #expect(rightEnd <= 16 + contentWidth + 0.5, "the pressure word ends at \(rightEnd)")
        }
    }

    // MARK: Tooltips, stale, dimming

    @Test func hoveringAnywhereOnTheRamOrDiskLineShowsUsedOfTotal() throws {
        try panel(try Fixtures.model()) { hosted, _ in
            let ram = try row(hosted, "RAM"), disk = try row(hosted, "Disk")
            #expect(hosted.toolTip(x: ram.minX + 90, y: ram.minY + 11) == "20.5 GiB used of 32.0 GiB")
            #expect(hosted.toolTip(x: disk.minX + 90, y: disk.minY + 11) == "407.7 GB used of 994.4 GB")
            // The label and the bar count too. The CPU line has no tooltip.
            #expect(hosted.toolTip(x: ram.minX + 10, y: ram.minY + 11) == "20.5 GiB used of 32.0 GiB")
            #expect(hosted.toolTip(x: ram.minX + 200, y: ram.minY + 11) == "20.5 GiB used of 32.0 GiB")
            let cpu = try row(hosted, "CPU")
            #expect(hosted.toolTip(x: cpu.minX + 90, y: cpu.minY + 11) == nil)
            // The volume name is the only other text with one: its whole name.
            #expect(hosted.toolTip(x: disk.minX + 20, y: disk.minY + 22 + 2 + 7) == "Macintosh HD")
        }
    }

    @Test func everyStaleRowDrawsTheStaleMarkInsteadOfItsRightRegion() throws {
        var stale = Fixtures.Variant()
        stale.cpuStale = true
        stale.memoryStale = true
        stale.diskStale = true
        stale.networkStale = true
        stale.batteryStale = true
        try panel(try Fixtures.model(stale)) { hosted, _ in
            let drawn = try #require(hosted.bitmap())
            for title in Self.fiveRows {
                let content = try row(hosted, title)
                let right = drawn.inkColumns(in: NSRect(x: content.minX + 148, y: content.minY, width: 152, height: 22))
                // "Stale" with its symbol is about 55 pt wide at the right edge: no bar, core bars or
                // battery text (which start at 148 or 160) are left.
                let start = try #require(right.first, "\(title) draws no stale mark")
                #expect(start > content.minX + 148 + 60, "\(title) draws ink from \(start)")
            }
        }
        // And a fresh panel draws nothing there for Network, and starts at the region's left edge
        // for the rows with a bar or cores.
        try panel(try Fixtures.model()) { hosted, _ in
            let drawn = try #require(hosted.bitmap())
            let network = try row(hosted, "Network")
            #expect(drawn.inkColumns(in: NSRect(x: network.minX + 148, y: network.minY, width: 152, height: 22)).isEmpty)
        }
    }

    @Test func aStaleValueAndItsSparklineAreDrawnDimmed() throws {
        func strengths(_ variant: Fixtures.Variant) throws -> (value: CGFloat, sparkline: CGFloat) {
            var result: (CGFloat, CGFloat) = (0, 0)
            try panel(try Fixtures.model(variant)) { hosted, _ in
                let drawn = try #require(hosted.bitmap())
                let cpu = try row(hosted, "CPU"), disk = try row(hosted, "Disk")
                let value = drawn.strongestInk(in: NSRect(x: cpu.minX + 72, y: cpu.minY, width: 64, height: 22))
                let chart = NSRect(x: disk.minX + 148, y: disk.minY + 22 + 2 + 14 + 4, width: disk.width - 148, height: 28)
                let sparkline = drawn.strongestInk(in: chart, background: NSPoint(x: chart.midX, y: chart.minY + 1))
                result = (value, sparkline)
            }
            return result
        }
        let fresh = try strengths(Fixtures.Variant())
        var staleVariant = Fixtures.Variant()
        staleVariant.cpuStale = true
        staleVariant.diskStale = true
        // Only the last samples are stale, so most of the line is still there to be dimmed.
        staleVariant.staleFromIndex = 55
        let stale = try strengths(staleVariant)
        #expect(fresh.value > 0.4 && fresh.sparkline > 0.4, "fresh \(fresh)")
        // 0.55 of the strength, with some room for the glyph edges.
        #expect(stale.value < fresh.value * 0.75, "the value: fresh \(fresh.value), stale \(stale.value)")
        #expect(stale.value > fresh.value * 0.35, "the value is still readable: \(stale.value)")
        #expect(stale.sparkline < fresh.sparkline * 0.75, "the sparkline: fresh \(fresh.sparkline), stale \(stale.sparkline)")
        #expect(stale.sparkline > fresh.sparkline * 0.35)
    }

    // MARK: Additional addresses

    @Test func openingAdditionalAddressesGrowsThePanelByWhatIsDrawnAndNotifiesOnce() throws {
        final class Notifications { var count = 0 }
        let notifications = Notifications()
        var variant = Fixtures.Variant()
        variant.localIPs = ["192.168.0.12", "fe80::1", "fe80::2"]
        let model = try Fixtures.model(variant, providers: [], modules: [.network, .battery], localIP: true)
        let layout = SystemDashboardPopoverLayout(height: 2_000)
        let closed = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: layout))
        let view = SystemDashboardPopoverView(
            model: model, layout: layout, onQuotaDetailsExpansionChanged: { notifications.count += 1 })
        try AccessibilityHostedView(view, width: 320) { hosted in
            let batteryClosed = try row(hosted, "Battery").minY
            #expect(!layout.additionalAddressesExpanded)
            try hosted.press(role: "AXDisclosureTriangle", label: "Additional addresses")
            #expect(layout.additionalAddressesExpanded)
            #expect(notifications.count == 1, "opening notifies once")
            let drawnGrowth = try row(hosted, "Battery").minY - batteryClosed
            // Two further addresses, 14 pt each.
            #expect(drawnGrowth == 28, "the content below moved \(drawnGrowth)")
            // The measurement the menu bar controller resizes the panel by sees the same growth.
            let open = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: layout))
            #expect(open - closed == drawnGrowth, "measured \(open - closed), drawn \(drawnGrowth)")
            try hosted.press(role: "AXDisclosureTriangle", label: "Additional addresses")
            #expect(!layout.additionalAddressesExpanded)
            #expect(notifications.count == 2)
            #expect(try row(hosted, "Battery").minY == batteryClosed)
        }
        #expect(layout.setAdditionalAddressesExpanded(true), "the setter reports a change")
        #expect(!layout.setAdditionalAddressesExpanded(true), "and nothing when there is none")
    }

    // MARK: Per-core bars

    @Test func thePerCoreBarsAreOneImageWithTheSummaryWhereSettingsDrawsThem() throws {
        let values: [Double] = [10, 20, 30, 40]
        for bars in [
            PerCoreActivityBars(values: values),
            PerCoreActivityBars(values: values, height: 20, spacing: 2, cornerRadius: 2),
        ] {
            try AccessibilityHostedView(bars.frame(width: 288), width: 288) { hosted in
                let cores = hosted.items.filter { $0.label == "CPU cores" }
                #expect(cores.count == 1, "\(hosted.items)")
                #expect(cores.first?.role == "AXImage", "\(cores)")
                #expect(cores.first?.value == PerCoreActivitySummary.value(values), "\(cores)")
                #expect(hosted.items.count == 1, "no element per core: \(hosted.items)")
            }
        }
    }
}

/// Makes the system say its scroll bars are always visible (a mouse is connected, or System Settings
/// says "Always"), for the scroll views made while it is on. The setting is read through a class
/// method, which is exchanged for the length of the call and put back, whatever happens.
private enum LegacyScrollers {
    private final class Override: NSObject {
        @objc class func legacyStyle() -> NSScroller.Style { .legacy }
    }

    @MainActor
    static func whileActive<T>(_ body: () throws -> T) throws -> T {
        let original = try #require(class_getClassMethod(NSScroller.self, #selector(getter: NSScroller.preferredScrollerStyle)))
        let replacement = try #require(class_getClassMethod(Override.self, #selector(Override.legacyStyle)))
        method_exchangeImplementations(original, replacement)
        defer { method_exchangeImplementations(original, replacement) }
        return try body()
    }
}
