import AppKit
import Foundation
import NeedlbarCore

public struct MenuBarDashboardValuePart: Equatable, Sendable {
    public let text: String
    public let widthSamples: [String]
    /// True for a last-known quota figure, which the two-line image draws lighter.
    public let isDimmed: Bool

    public init(_ text: String, samples: [String], isDimmed: Bool = false) {
        self.text = text
        self.widthSamples = samples
        self.isDimmed = isDimmed
    }
}

public struct MenuBarDashboardSegment: Equatable, Sendable {
    public let moduleID: MonitorModuleID
    public let label: String
    public let compactLabel: String
    public let primary: MenuBarDashboardValuePart
    public let secondary: MenuBarDashboardValuePart?
    public let providerOverflowCount: Int
    /// True for the AI segment when a provider is on the menu bar: when more modules are
    /// on than fit, this one is the last to be left out.
    public let isKeptWhenCrowded: Bool

    public init(
        _ moduleID: MonitorModuleID,
        label: String,
        primary: MenuBarDashboardValuePart,
        secondary: MenuBarDashboardValuePart? = nil,
        providerOverflowCount: Int = 0,
        compactLabel: String? = nil,
        isKeptWhenCrowded: Bool = false
    ) {
        self.moduleID = moduleID
        self.label = label
        self.primary = primary
        self.secondary = secondary
        self.providerOverflowCount = providerOverflowCount
        self.compactLabel = compactLabel ?? label
        self.isKeptWhenCrowded = isKeptWhenCrowded
    }
}

public struct MenuBarDashboardRenderResult: Equatable, Sendable {
    public enum Layout: Equatable, Sendable {
        case expanded
        case compact
    }

    public let layout: Layout
    public let title: String
    /// The modules actually represented in `title`, in configured order.
    public let moduleIDs: [MonitorModuleID]
    /// The visible modules configured by the user, before width fitting.
    public let configuredModuleIDs: [MonitorModuleID]
    /// Every configured module, uncropped, with a last-known quota figure named in
    /// words. It is the status item's tooltip and its accessibility label.
    public let tooltip: String
    /// What the status item shows when the pointer rests on it: only the AI providers whose
    /// quota figure is last known or awaiting a fresh reading, worded as in `tooltip`. It
    /// leaves out live figures (CPU, network and the like), so it changes only when a quota
    /// state changes. Nil when no shown provider is in either state.
    public let hoverHelp: String?
    /// The menu-bar-visible AI providers after the first, in order, which the AI column
    /// never shows. Empty unless AI is among the configured modules.
    public let overflowProviderNames: [String]
    /// True when the available width can only accommodate the menu-bar icon.
    public let usesIconFallback: Bool
    public let segments: [MenuBarDashboardSegment]
    public let textCandidates: [String]

    public init(
        layout: Layout,
        title: String,
        moduleIDs: [MonitorModuleID],
        configuredModuleIDs: [MonitorModuleID]? = nil,
        tooltip: String? = nil,
        hoverHelp: String? = nil,
        overflowProviderNames: [String] = [],
        usesIconFallback: Bool = false,
        segments: [MenuBarDashboardSegment] = [],
        textCandidates: [String] = []
    ) {
        self.layout = layout
        self.title = title
        self.moduleIDs = moduleIDs
        self.configuredModuleIDs = configuredModuleIDs ?? moduleIDs
        self.tooltip = tooltip ?? title
        self.hoverHelp = hoverHelp
        self.overflowProviderNames = overflowProviderNames
        self.usesIconFallback = usesIconFallback
        self.segments = segments
        self.textCandidates = textCandidates
    }
}

public enum MenuBarDashboardRenderer {
    public static let compactWidthThreshold: Double = 240

    /// When a quota figure is read, and how its checked time is written.
    private struct QuotaTime {
        let now: Date
        let calendar: Calendar
        let locale: Locale
    }

    /// How a quota figure that is last known is written.
    private enum QuotaStyle {
        /// The percent alone, for the two-line image, which dims it instead.
        case figure
        /// The percent with a trailing "?", for the plain title, which cannot dim.
        case marked
        /// The percent and the words, for the tooltip and VoiceOver.
        case described
    }

    public static func render(
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        availableWidth: Double,
        now: Date = .now,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> MenuBarDashboardRenderResult {
        let time = QuotaTime(now: now, calendar: calendar, locale: locale)
        let configuredModuleIDs = orderedVisibleModules(configuration)
        let measuredBudget = availableWidth == .infinity
            ? compactWidthThreshold
            : min(compactWidthThreshold, availableWidth)
        let layout: MenuBarDashboardRenderResult.Layout =
            measuredBudget.isFinite && measuredBudget <= compactWidthThreshold ? .compact : .expanded
        let completeTitle = configuredModuleIDs
            .map {
                renderModule(
                    $0, snapshot: snapshot, configuration: configuration,
                    layout: .expanded, style: .described, time: time
                )
            }
            .joined(separator: "   ")
        let tooltip = completeTitle.isEmpty ? "Needlbar" : completeTitle
        let visibleProviders = visibleAIProviders(configuration)
        let keepsAI = !visibleProviders.isEmpty

        let fitted = fit(
            configuredModuleIDs,
            keepsAI: keepsAI,
            snapshot: snapshot,
            configuration: configuration,
            layout: layout,
            availableWidth: availableWidth,
            time: time
        )
        return MenuBarDashboardRenderResult(
            // `fit` may choose compact spelling even when the caller supplied a
            // wide budget, so report the layout actually rendered.
            layout: fitted.layout,
            title: fitted.title,
            moduleIDs: fitted.moduleIDs,
            configuredModuleIDs: configuredModuleIDs,
            tooltip: tooltip,
            hoverHelp: hoverHelp(
                configuredModuleIDs, snapshot: snapshot, configuration: configuration, time: time
            ),
            overflowProviderNames: configuredModuleIDs.contains(.ai)
                ? visibleProviders.dropFirst().map(providerLabel)
                : [],
            usesIconFallback: fitted.usesIconFallback,
            segments: configuredModuleIDs.map {
                segment($0, snapshot: snapshot, configuration: configuration, time: time)
            },
            textCandidates: textCandidates(
                configuredModuleIDs, keepsAI: keepsAI,
                snapshot: snapshot, configuration: configuration, time: time
            )
        )
    }

    /// The tooltip's phrase for each shown AI provider whose Remaining figure is drawn dimmed
    /// as last known or is awaiting a fresh reading, joined as the tooltip joins them. Nil
    /// when there is none.
    private static func hoverHelp(
        _ ids: [MonitorModuleID],
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        time: QuotaTime
    ) -> String? {
        guard ids.contains(.ai) else { return nil }
        let providers = configuration.aiOrder.filter { (configuration.ai[$0] ?? .defaults(for: $0)).menuBarVisible }
        var phrases: [String] = []
        for provider in providers {
            let preference = configuration.ai[provider] ?? .defaults(for: provider)
            guard preference.metric == .remaining,
                  let providerSnapshot = snapshot.providers.first(where: { $0.provider == provider }) else {
                continue
            }
            let figure = quotaFigure(providerSnapshot, time: time)
            let isLastKnown: Bool = figure.reading?.freshness == .lastKnown
            let isAwaiting: Bool = figure.reading == nil && figure.awaitsFreshReading
            guard isLastKnown || isAwaiting else { continue }
            let value = providerValue(.remaining, snapshot: providerSnapshot, style: .described, time: time)
            phrases.append("\(providerLabel(provider)) \(value)")
        }
        return phrases.isEmpty ? nil : phrases.joined(separator: " · ")
    }

    /// The AI providers shown on the menu bar, in the configured order.
    private static func visibleAIProviders(_ configuration: SystemMonitorConfiguration) -> [ProviderID] {
        configuration.aiOrder.filter { (configuration.ai[$0] ?? .defaults(for: $0)).menuBarVisible }
    }

    private static let percentSamples = ["100%", "—"]

    private static func segment(
        _ id: MonitorModuleID,
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        time: QuotaTime
    ) -> MenuBarDashboardSegment {
        switch id {
        case .cpu:
            return .init(
                id,
                label: "CPU",
                primary: .init(percentage(snapshot.system?.cpu.totalUsage), samples: percentSamples)
            )
        case .memory:
            let memory = snapshot.system?.memory
            return .init(
                id,
                label: "RAM",
                primary: .init(
                    percentage(used: memory?.usedBytes, free: memory?.freeBytes),
                    samples: percentSamples
                )
            )
        case .disk:
            let disk = snapshot.system?.disks.first
            return .init(
                id,
                label: "Disk",
                primary: .init(
                    percentage(used: disk?.usedBytes, free: disk?.freeBytes),
                    samples: percentSamples
                ),
                compactLabel: "DSK"
            )
        case .network:
            let rates = ["999B", "999.9K", "999.9M", "999.9G", "—"]
            return .init(
                id,
                label: "NET",
                primary: .init(
                    "↑" + compactTransfer(snapshot.system?.network.uploadBytesPerSecond),
                    samples: rates.map { "↑" + $0 }
                ),
                secondary: .init(
                    "↓" + compactTransfer(snapshot.system?.network.downloadBytesPerSecond),
                    samples: rates.map { "↓" + $0 }
                )
            )
        case .battery:
            return .init(
                id,
                label: "BAT",
                primary: .init(percentage(snapshot.system?.battery.level), samples: percentSamples)
            )
        case .ai:
            let providers = configuration.aiOrder.filter {
                (configuration.ai[$0] ?? .defaults(for: $0)).menuBarVisible
            }
            guard let provider = providers.first else {
                return .init(id, label: "AI", primary: .init("—", samples: percentSamples))
            }

            let preference = configuration.ai[provider] ?? .defaults(for: provider)
            let samples: [String]
            switch preference.metric {
            case .remaining:
                samples = percentSamples
            case .usage:
                samples = ["999", "999.99K", "999.99M", "999.99B", "—"]
            case .cost:
                samples = ["$999,999.99", "—"]
            case .connectionStatus:
                samples = ["Connected", "Unavailable", "Sign in", "Stale", "Error", "—"]
            }
            let providerSnapshot = snapshot.providers.first { $0.provider == provider }
            let isLastKnown = preference.metric == .remaining
                && providerSnapshot.map { quotaFigure($0, time: time).reading?.freshness == .lastKnown } == true
            return .init(
                id,
                label: providerLabel(provider),
                primary: .init(
                    providerValue(preference.metric, snapshot: providerSnapshot, style: .figure, time: time),
                    samples: samples,
                    isDimmed: isLastKnown
                ),
                providerOverflowCount: max(0, providers.count - 1),
                compactLabel: compactProviderLabel(provider),
                isKeptWhenCrowded: !providers.isEmpty
            )
        }
    }

    private static func textCandidates(
        _ ids: [MonitorModuleID],
        keepsAI: Bool,
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        time: QuotaTime
    ) -> [String] {
        guard !ids.isEmpty else { return [] }
        return stride(from: min(MenuBarOverflowPolicy.maximumShown, ids.count), through: 1, by: -1).flatMap { count in
            [MenuBarDashboardRenderResult.Layout.compact, .expanded].map { layout in
                title(
                    modules: MenuBarOverflowPolicy.shown(ids, count: count) { $0 == .ai && keepsAI },
                    omittedCount: ids.count - count,
                    snapshot: snapshot,
                    configuration: configuration,
                    layout: layout,
                    time: time
                )
            }
        }
    }

    private static func fit(
        _ configuredModuleIDs: [MonitorModuleID],
        keepsAI: Bool,
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        layout: MenuBarDashboardRenderResult.Layout,
        availableWidth: Double,
        time: QuotaTime
    ) -> (title: String, layout: MenuBarDashboardRenderResult.Layout, moduleIDs: [MonitorModuleID], usesIconFallback: Bool) {
        let effectiveWidth = availableWidth == .infinity
            ? compactWidthThreshold
            : min(compactWidthThreshold, availableWidth)
        guard effectiveWidth.isFinite, effectiveWidth >= 22 else { return ("", layout, [], true) }

        let maximumModules = min(MenuBarOverflowPolicy.maximumShown, configuredModuleIDs.count)
        let alternateLayout: MenuBarDashboardRenderResult.Layout =
            layout == .expanded ? .compact : .expanded
        // Preserve as many configured modules as possible before choosing the more
        // compact spelling. This prevents a long expanded label from hiding a
        // module that would fit with compact labels.
        for count in stride(from: maximumModules, through: 1, by: -1) {
            for candidateLayout in [layout, alternateLayout] {
                let shown = MenuBarOverflowPolicy.shown(configuredModuleIDs, count: count) { $0 == .ai && keepsAI }
                let omittedCount = configuredModuleIDs.count - count
                let candidate = title(
                    modules: shown,
                    omittedCount: omittedCount,
                    snapshot: snapshot,
                    configuration: configuration,
                    layout: candidateLayout,
                    time: time
                )
                // An overflow marker without a rendered module is not useful to
                // VoiceOver or sighted users; use the explicit icon fallback instead.
                if measuredWidth(candidate) <= effectiveWidth {
                    return (candidate, candidateLayout, shown, false)
                }
            }
        }

        return ("", layout, [], true)
    }

    private static func title(
        modules: [MonitorModuleID],
        omittedCount: Int,
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        layout: MenuBarDashboardRenderResult.Layout,
        time: QuotaTime
    ) -> String {
        var values = modules.map {
            renderModule(
                $0, snapshot: snapshot, configuration: configuration,
                layout: layout, style: .marked, time: time
            )
        }
        if omittedCount > 0 {
            values.append("+\(omittedCount)")
        }
        return values.joined(separator: layout == .compact ? " · " : "   ")
    }

    private static func orderedVisibleModules(_ configuration: SystemMonitorConfiguration) -> [MonitorModuleID] {
        var seen = Set<MonitorModuleID>()
        return configuration.order.filter {
            configuration.menuBarVisibleModules.contains($0) && seen.insert($0).inserted
        }
    }

    private static func measuredWidth(_ string: String) -> Double {
        let font = NSFont.menuFont(ofSize: 0)
        return Double((string as NSString).size(withAttributes: [.font: font]).width)
    }

    private static func renderModule(
        _ id: MonitorModuleID,
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        layout: MenuBarDashboardRenderResult.Layout,
        style: QuotaStyle,
        time: QuotaTime
    ) -> String {
        switch id {
        case .cpu:
            return "CPU \(percentage(snapshot.system?.cpu.totalUsage))"
        case .memory:
            let memory = snapshot.system?.memory
            return "RAM \(percentage(used: memory?.usedBytes, free: memory?.freeBytes))"
        case .disk:
            let volume = snapshot.system?.disks.first
            return "DSK \(percentage(used: volume?.usedBytes, free: volume?.freeBytes))"
        case .network:
            let upload = layout == .compact
                ? compactTransfer(snapshot.system?.network.uploadBytesPerSecond)
                : transfer(snapshot.system?.network.uploadBytesPerSecond)
            let download = layout == .compact
                ? compactTransfer(snapshot.system?.network.downloadBytesPerSecond)
                : transfer(snapshot.system?.network.downloadBytesPerSecond)
            return "NET ↑\(upload) ↓\(download)"
        case .battery:
            return "BAT \(percentage(snapshot.system?.battery.level))"
        case .ai:
            return renderAI(
                snapshot: snapshot, configuration: configuration,
                compact: layout == .compact, style: style, time: time
            )
        }
    }

    private static func renderAI(
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        compact: Bool,
        style: QuotaStyle,
        time: QuotaTime
    ) -> String {
        let providers = configuration.aiOrder.filter { (configuration.ai[$0] ?? .defaults(for: $0)).menuBarVisible }
        let values = providers.prefix(compact ? 1 : providers.count).compactMap { provider -> String? in
            let preference = configuration.ai[provider] ?? .defaults(for: provider)
            let providerSnapshot = snapshot.providers.first { $0.provider == provider }
            let value = providerValue(preference.metric, snapshot: providerSnapshot, style: style, time: time)
            let label = compact ? compactProviderLabel(provider) : providerLabel(provider)
            return "\(label) \(value)"
        }
        guard !values.isEmpty else { return "AI —" }
        let remaining = compact ? providers.count - values.count : 0
        return "AI \(values.joined(separator: " · "))\(remaining > 0 ? " +\(remaining)" : "")"
    }

    private static func quotaFigure(_ snapshot: ProviderSnapshot, time: QuotaTime) -> ProviderQuotaFigure {
        ProviderQuotaFigureSelector.select(snapshot: snapshot, now: time.now)
    }

    /// The lowest window that is still valid. A last-known one is written as `style` says.
    private static func remainingValue(_ snapshot: ProviderSnapshot, style: QuotaStyle, time: QuotaTime) -> String {
        let figure = quotaFigure(snapshot, time: time)
        guard let reading = figure.reading else {
            return style == .described && figure.awaitsFreshReading ? "—, awaiting fresh reading" : "—"
        }
        let percent = MetricFormatter.quotaRemaining(reading.remainingPercent)
        guard reading.freshness == .lastKnown else { return percent }
        switch style {
        case .figure:
            return percent
        case .marked:
            return "\(percent)?"
        case .described:
            guard let checkedAt = reading.checkedAt else { return "\(percent), last known" }
            let verb = reading.source == .claudeCodeStatusLine ? "received" : "checked"
            let checked = ProviderQuotaFigureSelector.checkedTimeText(
                checkedAt, now: time.now, calendar: time.calendar, locale: time.locale
            )
            return "\(percent), last known, \(verb) \(checked)"
        }
    }

    private static func providerValue(
        _ metric: AIProviderDisplayMetric,
        snapshot: ProviderSnapshot?,
        style: QuotaStyle,
        time: QuotaTime
    ) -> String {
        guard let snapshot else { return "—" }
        switch metric {
        case .usage:
            return snapshot.usage.map { tokens($0.today.totalTokens) } ?? "—"
        case .remaining:
            return remainingValue(snapshot, style: style, time: time)
        case .cost:
            return snapshot.usage.map { MetricFormatter.costUSD($0.today.estimatedCostUSD) } ?? "—"
        case .connectionStatus:
            switch snapshot.usageStatus {
            case .fresh: return "Connected"
            case .stale: return "Stale"
            case .requiresAuthentication: return "Sign in"
            case .unavailable: return "Unavailable"
            case .error: return "Error"
            }
        }
    }

    private static func providerLabel(_ provider: ProviderID) -> String {
        switch provider {
        case .claude: return "Claude"
        case .codex: return "Codex"
        case .cursor: return "Grok"
        case .gemini: return "Gemini"
        }
    }

    private static func compactProviderLabel(_ provider: ProviderID) -> String {
        switch provider {
        case .claude: return "CL"
        case .codex: return "CX"
        case .cursor: return "GR"
        case .gemini: return "GM"
        }
    }

    private static func percentage(_ value: MetricPercentage?) -> String {
        guard let value else { return "—" }
        return "\(Int(value.value.rounded()))%"
    }

    private static func percentage(used: UInt64?, free: UInt64?) -> String {
        guard let used, let free else { return "—" }
        let total = used.addingReportingOverflow(free)
        guard !total.overflow, total.partialValue > 0 else { return "—" }
        return "\(Int((Double(used) / Double(total.partialValue) * 100).rounded()))%"
    }

    private static func tokens(_ value: UInt64) -> String {
        switch value {
        case 1_000_000_000...:
            return compact(Double(value) / 1_000_000_000, suffix: "B")
        case 1_000_000...:
            return compact(Double(value) / 1_000_000, suffix: "M")
        case 1_000...:
            return compact(Double(value) / 1_000, suffix: "K")
        default:
            return String(value)
        }
    }

    private static func compact(_ value: Double, suffix: String) -> String {
        String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
            .replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression) + suffix
    }

    private static func transfer(_ value: UInt64?) -> String {
        guard let value else { return "—" }
        return format(value, units: ["B/s", "KB/s", "MB/s", "GB/s"])
    }

    private static func compactTransfer(_ value: UInt64?) -> String {
        guard let value else { return "—" }
        var amount = Double(value)
        var index = 0
        let units = ["B", "K", "M", "G"]
        while amount >= 1_000 && index < units.count - 1 {
            amount /= 1_000
            index += 1
        }
        if index == 0 { return "\(value)B" }
        return String(format: "%.1f%@", locale: Locale(identifier: "en_US_POSIX"), amount, units[index])
            .replacingOccurrences(of: #"\.0([KMGB])$"#, with: "$1", options: .regularExpression)
    }

    private static func format(_ value: UInt64, units: [String]) -> String {
        var amount = Double(value)
        var index = 0
        while amount >= 1_000 && index < units.count - 1 {
            amount /= 1_000
            index += 1
        }
        if index == 0 { return "\(value) \(units[index])" }
        return String(
            format: "%.1f %@",
            locale: Locale(identifier: "en_US_POSIX"),
            amount,
            units[index]
        )
    }
}
