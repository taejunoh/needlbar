import SwiftUI
import Testing
@testable import NeedlbarApp

struct PerCoreActivitySummaryTests {
    @Test func fourteenCoresGiveTheAverageAndTheHighest() {
        let values: [Double] = [10, 12, 15, 20, 20, 22, 25, 25, 30, 30, 35, 40, 41, 81]
        // Sum 406, 14 cores: average 29.
        #expect(PerCoreActivitySummary.value(values) == "14 cores, average 29%, highest 81%")
    }

    @Test func oneCoreIsNamedByItsOwnPercent() {
        #expect(PerCoreActivitySummary.value([22.6]) == "1 core, 23%")
    }

    @Test func noCoresAreNoData() {
        #expect(PerCoreActivitySummary.value([]) == "No per-core data")
        #expect(PerCoreActivitySummary.value([.nan, .infinity]) == "No per-core data")
    }

    @Test func nonFiniteValuesAreDropped() {
        #expect(PerCoreActivitySummary.value([20, .nan, 40]) == "2 cores, average 30%, highest 40%")
    }

    @Test func valuesAreClampedToTheZeroToHundredRange() {
        #expect(PerCoreActivitySummary.value([150, -20]) == "2 cores, average 50%, highest 100%")
    }
}

@Suite(.serialized, .mainActorHangGuard)
@MainActor
struct SettingsStudioHeadingTests {
    @Test func aSettingsSectionTitleIsOneHeading() throws {
        try AccessibilityHostedView(SettingsStudioSection(title: "Show in dashboard") { Text("Body") }) { hosted in
            let headings = hosted.items.filter { $0.role == "AXHeading" }
            #expect(headings.map(\.label) == ["Show in dashboard"], "\(hosted.items)")
        }
    }
}
