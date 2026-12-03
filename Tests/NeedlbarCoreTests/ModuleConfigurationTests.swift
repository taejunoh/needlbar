import Foundation
import Testing
@testable import NeedlbarCore

@Test func moduleConfigurationUsesApprovedDefaultsForAnEmptySuite() {
    let suiteName = "ModuleConfigurationTests.defaults.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let configuration = ModuleConfiguration(defaults: defaults)

    #expect(configuration.overview.isEnabled == true)
    #expect(configuration.claude.isEnabled == false)
    #expect(configuration.codex.isEnabled == false)
    #expect(configuration.cursor.isEnabled == false)
    #expect(configuration.overview.metric == .quotaRemaining)
    #expect(configuration.claude.metric == .quotaRemaining)
    #expect(configuration.codex.metric == .quotaRemaining)
    #expect(configuration.cursor.metric == .quotaRemaining)
}

@Test func moduleConfigurationPersistsOnlyModuleDisplayPreferences() {
    let suiteName = "ModuleConfigurationTests.persistence.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let configuration = ModuleConfiguration(defaults: defaults)
    configuration.claude = ModuleSettings(isEnabled: true, metric: .tokensToday)
    configuration.cursor = ModuleSettings(isEnabled: true, metric: .costToday)

    let reloaded = ModuleConfiguration(defaults: defaults)
    #expect(reloaded.claude == ModuleSettings(isEnabled: true, metric: .tokensToday))
    #expect(reloaded.cursor == ModuleSettings(isEnabled: true, metric: .costToday))
    #expect(reloaded.overview == ModuleSettings(isEnabled: true, metric: .quotaRemaining))
}

@Test func monitorConfigurationPersistsOrderVisibilityLocalAndPublicIPAndAIValues() {
    let defaults = freshMonitorConfigurationDefaults()
    let configuration = ModuleConfiguration(defaults: defaults)
    var value = configuration.systemMonitor
    value.order = [.ai, .cpu, .network, .memory, .disk, .battery]
    value.visibleModules = [.ai, .cpu, .network]
    value.localIPEnabled = true
    value.publicIPEnabled = true
    value.ai[.codex] = AIProviderDisplayPreference(isVisible: false, metric: .cost)
    configuration.setSystemMonitor(value)

    let reloaded = ModuleConfiguration(defaults: defaults).systemMonitor
    #expect(reloaded == value)
}

@Test func emptyMonitorConfigurationUsesCompactDefaultsAndProviderDefaults() {
    let defaults = freshMonitorConfigurationDefaults()
    let configuration = ModuleConfiguration(defaults: defaults)

    #expect(configuration.systemMonitor.order == MonitorModuleID.defaultOrder)
    #expect(configuration.systemMonitor.visibleModules == Set([.cpu, .memory, .ai]))
    #expect(configuration.systemMonitor.localIPEnabled == false)
    #expect(configuration.systemMonitor.publicIPEnabled == false)
    let remaining = AIProviderDisplayPreference(metric: .remaining)
    let expected: [ProviderID: AIProviderDisplayPreference] = [
        .claude: remaining,
        .codex: remaining,
        .cursor: remaining,
        .gemini: AIProviderDisplayPreference(isVisible: false, metric: .usage, dashboardVisible: true),
    ]
    #expect(configuration.systemMonitor.ai == expected)
}

@Test func apiBillingPreferencesAreStrictAndIndependent() {
    let defaults = freshMonitorConfigurationDefaults()
    let configuration = ModuleConfiguration(defaults: defaults)
    #expect(configuration.systemMonitor.ai[.claude]?.apiBillingLinkVisible == false)
    #expect(configuration.systemMonitor.ai[.codex]?.apiBillingLinkVisible == false)
    defaults.set("true", forKey: "needlbar.systemMonitor.ai.claude.apiBillingLink.visible")
    defaults.set(1, forKey: "needlbar.systemMonitor.ai.codex.apiBillingLink.visible")
    #expect(configuration.systemMonitor.ai[.claude]?.apiBillingLinkVisible == false)
    #expect(configuration.systemMonitor.ai[.codex]?.apiBillingLinkVisible == false)
    configuration.setAPIBillingLinkVisible(true, for: .claude)
    configuration.setAPIBillingLinkVisible(true, for: .codex)
    #expect(ModuleConfiguration(defaults: defaults).systemMonitor.ai[.claude]?.apiBillingLinkVisible == true)
    #expect(ModuleConfiguration(defaults: defaults).systemMonitor.ai[.codex]?.apiBillingLinkVisible == true)
    configuration.setAPIBillingLinkVisible(false, for: .claude)
    #expect(ModuleConfiguration(defaults: defaults).systemMonitor.ai[.claude]?.apiBillingLinkVisible == false)
    #expect(configuration.systemMonitor.ai[.cursor]?.apiBillingLinkVisible == false)
    let malformed = try! JSONDecoder().decode(
        AIProviderDisplayPreference.self, from: Data(#"{"apiBillingLinkVisible":"true"}"#.utf8))
    #expect(malformed.apiBillingLinkVisible == false)
}

@Test func invalidSavedAIMetricFallsBackToRemaining() {
    let defaults = freshMonitorConfigurationDefaults()
    defaults.set("not-a-metric", forKey: "needlbar.systemMonitor.ai.claude.metric")

    let preference = ModuleConfiguration(defaults: defaults).systemMonitor.ai[.claude]

    #expect(preference?.metric == .remaining)
}

@Test func savedAIUsageAndCostMetricsRemainExplicitAfterReload() {
    let defaults = freshMonitorConfigurationDefaults()
    defaults.set(AIProviderDisplayMetric.usage.rawValue, forKey: "needlbar.systemMonitor.ai.claude.metric")
    defaults.set(AIProviderDisplayMetric.cost.rawValue, forKey: "needlbar.systemMonitor.ai.cursor.metric")

    let preferences = ModuleConfiguration(defaults: defaults).systemMonitor.ai

    #expect(preferences[.claude]?.metric == .usage)
    #expect(preferences[.cursor]?.metric == .cost)
}

@Test func invalidMonitorOrderFallsBackToCanonicalOrder() {
    let defaults = freshMonitorConfigurationDefaults()
    defaults.set(["cpu", "cpu", "unknown"], forKey: "needlbar.systemMonitor.order")
    let configuration = ModuleConfiguration(defaults: defaults)

    #expect(configuration.systemMonitor.order == MonitorModuleID.defaultOrder)
}

private func freshMonitorConfigurationDefaults() -> UserDefaults {
    let suiteName = "ModuleConfigurationTests.monitor.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}
