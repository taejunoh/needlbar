import Foundation
import IOKit.ps
import Testing

@testable import NeedlbarCore

private func description(state: String?, charging: Bool?) -> [String: Any] {
    var value: [String: Any] = [:]
    if let state { value[kIOPSPowerSourceStateKey as String] = state }
    if let charging { value[kIOPSIsChargingKey as String] = NSNumber(value: charging) }
    return value
}

@Suite struct BatteryPowerStateTests {
    @Test func acPowerWhileChargingIsCharging() {
        let result = MacSystemMetricsCollector.batteryPowerState(
            fromPowerSourceDescription: description(state: kIOPSACPowerValue, charging: true))
        #expect(result == .charging)
    }

    @Test func acPowerWithoutChargingIsPluggedIn() {
        for charging in [false, nil] as [Bool?] {
            let result = MacSystemMetricsCollector.batteryPowerState(
                fromPowerSourceDescription: description(state: kIOPSACPowerValue, charging: charging))
            #expect(result == .pluggedIn)
        }
    }

    @Test func batteryPowerIsOnBatteryRegardlessOfChargingFlag() {
        for charging in [false, true, nil] as [Bool?] {
            let result = MacSystemMetricsCollector.batteryPowerState(
                fromPowerSourceDescription: description(state: kIOPSBatteryPowerValue, charging: charging))
            #expect(result == .onBattery)
        }
    }

    @Test func offLineStateIsUnknown() {
        for charging in [false, true, nil] as [Bool?] {
            let result = MacSystemMetricsCollector.batteryPowerState(
                fromPowerSourceDescription: description(state: kIOPSOffLineValue, charging: charging))
            #expect(result == nil)
        }
    }

    @Test func missingStateFallsBackToChargingFlagOnlyWhenTrue() {
        #expect(
            MacSystemMetricsCollector.batteryPowerState(
                fromPowerSourceDescription: description(state: nil, charging: true)) == .charging)
        #expect(
            MacSystemMetricsCollector.batteryPowerState(
                fromPowerSourceDescription: description(state: nil, charging: false)) == nil)
        #expect(
            MacSystemMetricsCollector.batteryPowerState(
                fromPowerSourceDescription: description(state: nil, charging: nil)) == nil)
    }

    @Test func chargingFlagConvenienceInitMapsToChargingAndOnBattery() {
        #expect(SystemMetricsSnapshot.Battery(level: nil, isCharging: true, health: nil).powerState == .charging)
        #expect(SystemMetricsSnapshot.Battery(level: nil, isCharging: false, health: nil).powerState == .onBattery)
        #expect(SystemMetricsSnapshot.Battery(level: nil, isCharging: nil, health: nil).powerState == nil)
    }
}
