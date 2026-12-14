import Testing

@testable import NeedlbarApp
@testable import NeedlbarCore

@Suite struct BatteryStatusTextTests {
    @Test func powerStatesMapToUserFacingStrings() {
        #expect(SystemDashboardPresentation.batteryStatus(.charging) == "Charging")
        #expect(SystemDashboardPresentation.batteryStatus(.pluggedIn) == "Plugged in")
        #expect(SystemDashboardPresentation.batteryStatus(.onBattery) == "On battery")
        #expect(SystemDashboardPresentation.batteryStatus(nil) == "—")
    }
}
