import Combine
import Foundation
import NeedlbarCore
import NeedlbarWidgetSupport

public enum DashboardFreshness: Equatable, Sendable {
    case fresh
    case stale
    case unavailable

    init(_ availability: MetricAvailability?) {
        switch availability {
        case .fresh:
            self = .fresh
        case .stale:
            self = .stale
        case .unavailable, .none:
            self = .unavailable
        }
    }

    public var label: String {
        switch self {
        case .fresh: "Fresh"
        case .stale: "Stale"
        case .unavailable: "Unavailable"
        }
    }
}

public struct SystemDashboardHistory: Equatable, Sendable {
    public struct DiskSample: Equatable, Sendable {
        public let capturedAt: Date
        public let readBytesPerSecond: Double?
        public let writeBytesPerSecond: Double?
    }

    public struct NetworkSample: Equatable, Sendable {
        public let capturedAt: Date
        public let uploadBytesPerSecond: Double?
        public let downloadBytesPerSecond: Double?
    }

    public private(set) var disk: [DiskSample] = []
    public private(set) var network: [NetworkSample] = []

    public init() {}

    mutating func append(_ system: SystemMetricsSnapshot?) {
        guard let system, !network.contains(where: { $0.capturedAt == system.capturedAt }) else { return }

        let diskIsFresh = Self.isFresh(.disk, in: system)
        let networkIsFresh = Self.isFresh(.network, in: system)
        let volume = system.disks.first

        disk.append(DiskSample(
            capturedAt: system.capturedAt,
            readBytesPerSecond: diskIsFresh ? volume?.readBytesPerSecond.map { Double($0) } : nil,
            writeBytesPerSecond: diskIsFresh ? volume?.writeBytesPerSecond.map { Double($0) } : nil
        ))
        network.append(NetworkSample(
            capturedAt: system.capturedAt,
            uploadBytesPerSecond: networkIsFresh ? system.network.uploadBytesPerSecond.map { Double($0) } : nil,
            downloadBytesPerSecond: networkIsFresh ? system.network.downloadBytesPerSecond.map { Double($0) } : nil
        ))
        if disk.count > 60 { disk.removeFirst(disk.count - 60) }
        if network.count > 60 { network.removeFirst(network.count - 60) }
    }

    private static func isFresh(_ module: MonitorModuleID, in system: SystemMetricsSnapshot) -> Bool {
        guard let availability = system.availability[module] else { return false }
        if case .fresh = availability { return true }
        return false
    }
}

/// The dashboard's prompt in the Claude row while automatic checks are off: one
/// caption line, which is also the row's reason for having no reading, and a
/// button that turns them on.
public struct ClaudeAutomaticChecksPrompt: Equatable, Sendable {
    public let caption: String
    public let actionTitle: String

    public static let turnOn = ClaudeAutomaticChecksPrompt(
        caption: ClaudeAutomaticChecksCopy.offCaption,
        actionTitle: ClaudeAutomaticChecksCopy.turnOn
    )
}

public struct SystemDashboardPresentation: Equatable, Sendable {
    public struct FableQuotaDetail: Equatable, Sendable {
        public let remaining: String
        public let freshness: PresentationFreshness
        public let isLastKnown: Bool
        public let statusText: String?
        public let lastCheckedText: String?
        /// Where the compact Claude row shows Fable: beside the caption while its
        /// state is the main figure's, on a line of its own when the two differ.
        public let placement: Placement
        /// What VoiceOver says after "Fable" while it sits on the caption line.
        public let captionAccessibilityValue: String

        public enum Placement: Equatable, Sendable { case captionLine, ownLine }

        /// The words beside "Fable" on its own line: "Last known", then a status that needs the
        /// user ("Error", "Authentication required", a failure reason). A stale quota has no word
        /// of its own: "Last known" says it.
        public var compactStatusText: String? {
            let labels = [isLastKnown ? String(localized: "Last known") : nil, statusText].compactMap { $0 }
            return labels.isEmpty ? nil : labels.joined(separator: " · ")
        }

        /// What VoiceOver says after "Fable" on its own line: the value, and its status words.
        public var lineAccessibilityValue: String {
            [captionAccessibilityValue, statusText].compactMap { $0 }.joined(separator: ", ")
        }
    }

    public struct CPU: Equatable, Sendable {
        public let usage: String
        public let usagePercent: Double?
        public let perCoreUsage: [String]
        public let perCorePercents: [Double]
        public let freshness: DashboardFreshness
        /// What VoiceOver says for the row: "21 percent. 14 cores, average 21%, highest 44%".
        public let accessibilityValue: String
    }

    public struct Memory: Equatable, Sendable {
        public let used: String
        public let available: String
        public let free: String
        public let swap: String
        public let pressure: String
        public let usedPercent: Double?
        public let freshness: DashboardFreshness
        /// "20.5 GiB used of 32.0 GiB": the value's tooltip and part of its VoiceOver value. Nil
        /// when the used amount is unknown.
        public let usedOfTotal: String?
        /// Under the RAM line, left: "11.5 GiB free · Swap 1.2 GiB".
        public let detail: String
        /// Under the RAM line, right: "Pressure normal". Warning and critical are a status line.
        public let pressureText: String
        /// "normal", "warning" or "critical"; nil for any other word or none.
        public let pressureWord: String?
        public let accessibilityValue: String
    }

    public struct Disk: Equatable, Sendable {
        public let name: String
        public let used: String
        public let free: String
        public let read: String
        public let write: String
        public let usedPercent: Double?
        public let freshness: DashboardFreshness
        /// "407.7 GB used of 994.4 GB": the value's tooltip and part of its VoiceOver value.
        public let usedOfTotal: String?
        public let accessibilityValue: String
    }

    public struct Network: Equatable, Sendable {
        public let upload: String
        public let download: String
        public let localIPAddresses: [String]
        public let primaryLocalAddress: String?
        public let additionalLocalAddresses: [String]
        public let publicIPAddress: String?
        public let freshness: DashboardFreshness
        public let accessibilityValue: String
    }

    public struct Battery: Equatable, Sendable {
        public let level: String
        public let status: String
        public let health: String
        public let levelPercent: Double?
        public let healthPercent: Double?
        public let freshness: DashboardFreshness
        /// No battery, or no reading: the row shows "—" and "Unavailable".
        public let isUnavailable: Bool
        /// The right side of the row: "Plugged in · Health 96%", or "Plugged in · Health —".
        public let detail: String
        public let accessibilityValue: String
    }

    public struct AIProvider: Equatable, Sendable {
        public let provider: ProviderID
        public let value: String
        public let usageStatus: PresentationFreshness
        public let quotaStatus: PresentationFreshness
        public let action: ProviderAuthenticationAction?
        /// While a sign-in runs for a row whose action is a browser login: the
        /// title of its disabled button. Nil otherwise, which leaves it enabled.
        public let loginProgressTitle: String?
        /// A failed sign-in's copy, shown under the caption in the error style.
        /// Nil when there is none, and after the user cancelled.
        public let loginFailureText: String?
        /// Claude only. The row exists only while Claude is visible on the dashboard,
        /// and the action does not depend on the quota state.
        public let checkNowAction: ClaudeCheckNowAction?
        /// Claude only, while automatic checks are off. Its caption is neutral:
        /// secondary colour, and it changes no status, so a row that has no reading
        /// because nothing has run shows no error. A failure from a manual run
        /// keeps its own reason beside it.
        public let automaticChecksPrompt: ClaudeAutomaticChecksPrompt?
        public let apiBillingAction: ProviderAPIBillingAction?
        public let fable: FableQuotaDetail?
        public let quotaIsLastKnown: Bool
        public let quotaLastKnownRemaining: String?
        /// "Awaiting fresh reading", with the window's name in front when another
        /// window still shows, once a reading's limit has reset since it was taken.
        public let quotaAwaitingText: String?
        public let quotaUnavailable: Bool
        public let quotaFailureReasonText: String?
        public let quotaLastCheckedText: String?
        public let quotaSourceText: String?
        public let quotaObservationLabel: String
        public let compactQuotaValue: String
        /// Set only when the caption is a failure reason, which is shown as a warning.
        public let compactQuotaLabelTone: StatusTone?
        /// The recovery line under the failure reason; nil when there is no reason.
        public let quotaFailureDetailText: String?
        public let showsCompactClaudeQuota: Bool
        /// Claude only. True: the compact row shows the check controls on the row.
        /// False: "Check now" is inside Quota details.
        public let checkNowOnRow: Bool
        /// Claude only. True: Quota details holds the "View Claude usage" link,
        /// because the headline does not.
        public let claudeUsageLinkInDetails: Bool

        // The redesigned row (spec 2026-12-15, section 4.2).

        /// The figure and bar of a quota row (Claude and Codex while their metric is Remaining).
        /// `nil` for a plain row.
        public let figure: QuotaRowFigure?
        /// The row's caption: "Session · resets in 3h · checked 12m ago". Empty for a Codex row
        /// that has no reading and nothing to await, which has no caption line.
        public let rowCaption: String
        /// The same caption with the word "checked" dropped, for when line 2 is too narrow.
        public let rowCaptionWithoutChecked: String
        /// The absolute time of the reading the caption's age names, for its tooltip.
        public let rowCaptionHelp: String?
        /// The one status mark after the name: a stream status, else Critical, else Low.
        public let mark: RowMark?
        /// A check is running and Check now is not on the row: the mark slot shows a spinner.
        public let showsCheckingIndicator: Bool
        /// Claude's windows under Quota details, without the one the figure shows.
        public let detailWindows: [QuotaWindowLine]
        /// What VoiceOver says for the row's summary element.
        public let accessibilitySummary: String
    }

    /// True while the AI zone is on the dashboard. The zone is always first; the saved order no
    /// longer places it.
    public let showsAIZone: Bool
    /// The visible system modules in the saved order, without AI.
    public let systemModuleIDs: [MonitorModuleID]
    public var moduleIDs: [MonitorModuleID] { (showsAIZone ? [.ai] : []) + systemModuleIDs }
    public let cpu: CPU
    public let memory: Memory
    public let disk: Disk
    public let network: Network
    public let battery: Battery
    public let ai: [AIProvider]

    public init(
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        claudeAutomaticChecksOff: Bool = false,
        claudeCheckInFlight: Bool = false,
        loginStates: [ProviderID: ProviderLoginState] = [:],
        now: Date = .now
    ) {
        let system = snapshot.system
        let cpuUsage = system?.cpu.totalUsage?.value
        let cpuFreshness = DashboardFreshness(snapshot.systemAvailability[.cpu])
        let perCore = system?.cpu.perCoreUsage.map(\.value) ?? []
        cpu = CPU(
            usage: Self.percentage(system?.cpu.totalUsage),
            usagePercent: cpuUsage,
            perCoreUsage: system?.cpu.perCoreUsage.map(Self.percentage) ?? [],
            perCorePercents: perCore,
            freshness: cpuFreshness,
            accessibilityValue: Self.stalePrefixed(
                cpuUsage.map { value in
                    perCore.isEmpty
                        ? Self.spokenPercent(value)
                        : "\(Self.spokenPercent(value)). \(PerCoreActivitySummary.value(perCore))"
                } ?? Self.unavailableText,
                cpuFreshness)
        )

        let memoryUsed = system?.memory.usedBytes
        let memoryAvailable = system?.memory.freeBytes
        let memoryPercent = Self.ratioPercent(used: memoryUsed, available: memoryAvailable)
        let memoryFreshness = DashboardFreshness(snapshot.systemAvailability[.memory])
        let memoryUsedOfTotal = Self.usedOfTotal(
            used: memoryUsed, free: memoryAvailable, total: system?.memory.totalBytes, format: Self.binaryBytes)
        let pressureWord = system?.memory.pressure.flatMap { ["normal", "warning", "critical"].contains($0) ? $0 : nil }
        memory = Memory(
            used: Self.binaryBytes(memoryUsed),
            available: Self.binaryBytes(memoryAvailable),
            free: Self.binaryBytes(memoryAvailable),
            swap: Self.binaryBytes(system?.memory.swapUsedBytes),
            pressure: system?.memory.pressure ?? "—",
            usedPercent: memoryPercent,
            freshness: memoryFreshness,
            usedOfTotal: memoryUsedOfTotal,
            detail: "\(Self.binaryBytes(memoryAvailable)) free · Swap \(Self.binaryBytes(system?.memory.swapUsedBytes))",
            pressureText: "Pressure \(pressureWord ?? "—")",
            pressureWord: pressureWord,
            accessibilityValue: Self.stalePrefixed(
                memoryPercent.map { percent in
                    let facts = [
                        memoryUsedOfTotal,
                        memoryAvailable.map { "\(Self.binaryBytes($0)) free" },
                        system?.memory.swapUsedBytes.map { "swap \(Self.binaryBytes($0))" },
                        pressureWord.map { "pressure \($0)" },
                    ].compactMap { $0 }
                    let lead = "\(Self.spokenPercent(percent)) used"
                    return facts.isEmpty ? lead : "\(lead). \(facts.joined(separator: ", "))"
                } ?? Self.unavailableText,
                memoryFreshness)
        )

        let volume = system?.disks.first
        let diskPercent = Self.ratioPercent(used: volume?.usedBytes, available: volume?.freeBytes)
        let diskFreshness = DashboardFreshness(snapshot.systemAvailability[.disk])
        let diskUsedOfTotal = Self.usedOfTotal(
            used: volume?.usedBytes, free: volume?.freeBytes, total: volume?.totalBytes, format: Self.decimalBytes)
        disk = Disk(
            name: volume?.name ?? "—",
            used: Self.decimalBytes(volume?.usedBytes),
            free: Self.decimalBytes(volume?.freeBytes),
            read: Self.transfer(volume?.readBytesPerSecond),
            write: Self.transfer(volume?.writeBytesPerSecond),
            usedPercent: diskPercent,
            freshness: diskFreshness,
            usedOfTotal: diskUsedOfTotal,
            accessibilityValue: Self.stalePrefixed(
                volume.flatMap { volume in
                    diskPercent.map { percent in
                        let facts = [
                            volume.name,
                            diskUsedOfTotal,
                            volume.freeBytes.map { "\(Self.decimalBytes($0)) free" },
                        ].compactMap { $0 }.joined(separator: ", ")
                        return "\(Self.spokenPercent(percent)) used. \(facts). "
                            + "Read \(Self.transfer(volume.readBytesPerSecond)), "
                            + "write \(Self.transfer(volume.writeBytesPerSecond))"
                    }
                } ?? Self.unavailableText,
                diskFreshness)
        )

        let addresses = configuration.localIPEnabled ? (system?.network.localIPAddresses ?? []) : []
        let primary = addresses.first(where: Self.isIPv4) ?? addresses.first
        let networkFreshness = DashboardFreshness(snapshot.systemAvailability[.network])
        let download = Self.transfer(system?.network.downloadBytesPerSecond)
        let upload = Self.transfer(system?.network.uploadBytesPerSecond)
        network = Network(
            upload: upload,
            download: download,
            localIPAddresses: addresses,
            primaryLocalAddress: primary,
            additionalLocalAddresses: addresses.filter { $0 != primary },
            publicIPAddress: configuration.publicIPEnabled ? system?.network.publicIPAddress : nil,
            freshness: networkFreshness,
            accessibilityValue: Self.stalePrefixed("Download \(download), upload \(upload)", networkFreshness)
        )

        let batteryLevel = system?.battery.level?.value
        let batteryFreshness = DashboardFreshness(snapshot.systemAvailability[.battery])
        let batteryStatus = Self.batteryStatus(system?.battery.powerState)
        let batteryHealth = Self.percentage(system?.battery.health)
        battery = Battery(
            level: Self.percentage(system?.battery.level),
            status: batteryStatus,
            health: batteryHealth,
            levelPercent: batteryLevel,
            healthPercent: system?.battery.health?.value,
            freshness: batteryFreshness,
            isUnavailable: batteryLevel == nil,
            detail: [batteryStatus == "—" ? nil : batteryStatus, "Health \(batteryHealth)"]
                .compactMap { $0 }.joined(separator: " · "),
            accessibilityValue: Self.stalePrefixed(
                batteryLevel.map { level in
                    [
                        Self.spokenPercent(level),
                        batteryStatus == "—" ? nil : batteryStatus.lowercased(),
                        system?.battery.health.map { "health \(Self.spokenPercent($0.value))" } ?? "health unavailable",
                    ].compactMap { $0 }.joined(separator: ", ")
                } ?? Self.unavailableText,
                batteryFreshness)
        )

        ai = configuration.aiOrder.compactMap { provider in
            let preference = configuration.ai[provider] ?? .defaults(for: provider)
            guard preference.dashboardVisible else { return nil }
            let providerSnapshot = snapshot.providers.first { $0.provider == provider }
            let popover = ProviderPopoverPresentation(snapshot: providerSnapshot ?? .unavailable(for: provider), now: now)
            let usageStatus = PresentationFreshness(providerSnapshot?.usageStatus ?? .unavailable)
            let quotaStatus = popover.quotaFreshness
            // One figure for the menu bar, this row and Settings. Claude's quota texts
            // apply for every metric; another provider's only while its row shows quota.
            let figure = providerSnapshot.map { ProviderQuotaFigureSelector.select(snapshot: $0, now: now) }
                ?? ProviderQuotaFigure(reading: nil, supersededByReset: [])
            let texts = QuotaFigureTexts(provider: provider, figure: figure)
            let isClaude = provider == .claude
            let showsQuotaTexts = isClaude || preference.metric == .remaining
            let figureIsLastKnown = showsQuotaTexts && texts.isLastKnown
            let figureIsCurrent = figure.reading?.freshness == .current
            let compactCaption = Self.compactCaption(
                isClaude: isClaude, hasReading: figure.reading != nil, isLastKnown: figureIsLastKnown,
                failureReason: popover.quotaFailureReasonText,
                awaitsFreshReading: texts.awaitingText != nil, snapshot: providerSnapshot)
            let action = popover.authenticationAction
            var loginState: ProviderLoginState = .idle
            if case .browserLogin = action { loginState = loginStates[provider] ?? .idle }
            let isQuotaRow = (isClaude || provider == .codex) && preference.metric == .remaining
            let checkNowOnRow = isClaude && (claudeAutomaticChecksOff
                || providerSnapshot?.claudeQuotaFailureReason != nil
                || figure.reading == nil)
            // The mark treats a stale quota stream as fresh: a last-known quota is said by the
            // dimmed figure and "Last known", not by an orange word.
            let markQuotaStatus: PresentationFreshness = quotaStatus == .stale ? .fresh : quotaStatus
            let claudeReasonOrBridge = provider == .claude && (popover.quotaFailureReasonText != nil
                || popover.quotaSourceText == "Reported by Claude Code")
            let statusQuota: PresentationFreshness = claudeReasonOrBridge ? .fresh : markQuotaStatus
            let rowStatus = DashboardReadabilityPolicy.providerStatus(usage: usageStatus, quota: statusQuota)
                .map { text in
                    RowStatus(
                        text: text,
                        needsAction: [usageStatus, statusQuota].contains { $0 == .requiresAuthentication || $0 == .error })
                }
            let plainCaption = provider == .cursor && preference.metric == .remaining
                ? String(localized: "Quota is in Grok Spending")
                : (!isClaude && figureIsLastKnown ? String(localized: "Last known") : Self.providerCaption(preference.metric))
            let compactValue = showsQuotaTexts ? texts.percent ?? "—" : popover.headlineQuotaRemaining ?? "—"
            let rowContent = QuotaRowContent.make(.init(
                provider: provider, snapshot: providerSnapshot, isQuotaRow: isQuotaRow, figure: figure,
                texts: texts, isLastKnown: figureIsLastKnown, quotaValue: compactValue,
                plainValue: Self.providerValue(preference.metric, snapshot: providerSnapshot, texts: texts),
                plainCaption: plainCaption, compactCaptionLabel: compactCaption.label, status: rowStatus,
                quotaStreamBlocked: quotaStatus == .requiresAuthentication || quotaStatus == .error,
                checkInFlight: claudeCheckInFlight, checkNowOnRow: checkNowOnRow, now: now))
            return AIProvider(
                provider: provider,
                value: Self.providerValue(preference.metric, snapshot: providerSnapshot, texts: texts),
                usageStatus: usageStatus,
                quotaStatus: quotaStatus,
                action: action,
                loginProgressTitle: ProviderLoginCopy.progressButtonTitle(for: loginState),
                loginFailureText: ProviderLoginCopy.dashboardFailureLine(for: loginState),
                checkNowAction: provider == .claude ? .checkNow(isInFlight: claudeCheckInFlight) : nil,
                automaticChecksPrompt: provider == .claude && claudeAutomaticChecksOff ? .turnOn : nil,
                apiBillingAction: preference.apiBillingLinkVisible ? ProviderAPIBillingAction(provider: provider) : nil,
                fable: Self.fableDetail(
                    provider: provider, metric: preference.metric, snapshot: providerSnapshot,
                    // The compact row already shows the quota reason; Fable then falls
                    // back to its own freshness words instead of repeating it.
                    failureReasonText: popover.quotaFailureReasonText != nil ? nil : popover.fableFailureReasonText,
                    figureIsLastKnown: figureIsLastKnown, now: now),
                quotaIsLastKnown: figureIsLastKnown,
                // Claude's row names the percent again in its own line; another
                // provider's row already shows it as the row's value.
                quotaLastKnownRemaining: isClaude && figureIsLastKnown ? texts.percent : nil,
                quotaAwaitingText: showsQuotaTexts ? texts.awaitingText : nil,
                quotaUnavailable: popover.quotaUnavailable,
                quotaFailureReasonText: popover.quotaFailureReasonText,
                quotaLastCheckedText: isClaude || (showsQuotaTexts && !figureIsCurrent) ? texts.lastCheckedText : nil,
                quotaSourceText: texts.sourceText,
                quotaObservationLabel: isClaude ? texts.observationLabel : popover.quotaObservationLabel,
                compactQuotaValue: compactValue,
                compactQuotaLabelTone: compactCaption.tone,
                quotaFailureDetailText: popover.quotaFailureReasonText == nil ? nil : popover.quotaFailureDetailText,
                showsCompactClaudeQuota: provider == .claude && preference.metric == .remaining,
                // Age alone does not bring the button back: with automatic checks on,
                // opening the dashboard has already started a run.
                checkNowOnRow: checkNowOnRow,
                claudeUsageLinkInDetails: isClaude && popover.authenticationAction == nil,
                figure: rowContent.figure,
                rowCaption: rowContent.caption,
                rowCaptionWithoutChecked: rowContent.captionWithoutChecked,
                rowCaptionHelp: rowContent.captionHelp,
                mark: rowContent.mark,
                showsCheckingIndicator: rowContent.showsCheckingIndicator,
                detailWindows: rowContent.detailWindows,
                accessibilitySummary: rowContent.accessibilitySummary
            )
        }

        let configuredOrder = configuration.order
        let validOrder = configuredOrder.count == MonitorModuleID.allCases.count
            && Set(configuredOrder) == Set(MonitorModuleID.allCases)
            ? configuredOrder
            : MonitorModuleID.defaultOrder
        showsAIZone = configuration.dashboardVisibleModules.contains(.ai)
        systemModuleIDs = validOrder.filter { $0 != .ai && configuration.dashboardVisibleModules.contains($0) }
    }

    /// The caption beside the Claude headline. With a reading it keeps its two labels
    /// (the age goes beside it). Without one it is, first that applies: the failure
    /// reason, "Awaiting fresh reading", "Not checked yet" only when nothing has ever
    /// been read or received, else "No current reading". It never says "Checking…":
    /// the Check now button already does while a check runs.
    private static func compactCaption(
        isClaude: Bool, hasReading: Bool, isLastKnown: Bool, failureReason: String?,
        awaitsFreshReading: Bool, snapshot: ProviderSnapshot?
    ) -> (label: String, tone: StatusTone?) {
        let reading = isLastKnown ? String(localized: "Last known") : String(localized: "Quota remaining")
        guard isClaude, !hasReading else { return (reading, nil) }
        if let failureReason { return (failureReason, .needsAttention) }
        if awaitsFreshReading { return (String(localized: "Awaiting fresh reading"), nil) }
        let neverChecked = snapshot.map {
            $0.quotaLastSuccessfulAt == nil && $0.claudeStatusLineQuota == nil && $0.quotaStatus == .unavailable
        } ?? true
        return (neverChecked ? String(localized: "Not checked yet") : String(localized: "No current reading"), nil)
    }

    private static func providerValue(
        _ metric: AIProviderDisplayMetric, snapshot: ProviderSnapshot?, texts: QuotaFigureTexts
    ) -> String {
        guard let snapshot else { return "—" }
        switch metric {
        case .usage:
            return snapshot.usage.map { Self.dashboardTokens($0.today.totalTokens) } ?? "—"
        case .remaining:
            // Claude's own row shows `compactQuotaValue`; this field keeps its rule
            // of naming the percent only while it is current.
            if snapshot.provider == .claude, texts.isLastKnown { return "—" }
            return texts.percent ?? "—"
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

    private static func providerCaption(_ metric: AIProviderDisplayMetric) -> String {
        switch metric {
        case .usage: "Tokens today"
        case .remaining: "Quota remaining"
        case .cost: "Estimated cost today"
        case .connectionStatus: "Connection"
        }
    }

    private static func fableDetail(
        provider: ProviderID,
        metric: AIProviderDisplayMetric,
        snapshot: ProviderSnapshot?,
        failureReasonText: String?,
        figureIsLastKnown: Bool,
        now: Date
    ) -> FableQuotaDetail? {
        guard provider == .claude, metric == .remaining else { return nil }
        let window = snapshot.flatMap { ClaudeQuotaPresentationSelector.select(snapshot: $0, now: now).fable }
        guard let snapshot, let window else {
            return FableQuotaDetail(
                remaining: "—",
                freshness: .unavailable,
                isLastKnown: false,
                statusText: failureReasonText,
                lastCheckedText: nil,
                // A missing value never takes a line unless it has a reason to show.
                placement: failureReasonText == nil ? .captionLine : .ownLine,
                captionAccessibilityValue: "unavailable"
            )
        }
        // A reset makes a reading wrong only when it was taken before it, as for the other windows:
        // the row shows "Fable —" and the details say it awaits a fresh reading.
        if ProviderQuotaFigureSelector.isSupersededByReset(
            resetsAt: window.resetsAt, checkedAt: window.observedAt, now: now) {
            return FableQuotaDetail(
                remaining: "—",
                freshness: .unavailable,
                isLastKnown: false,
                statusText: failureReasonText,
                lastCheckedText: nil,
                placement: failureReasonText == nil ? .captionLine : .ownLine,
                captionAccessibilityValue: "awaiting fresh reading"
            )
        }
        let freshness: PresentationFreshness = window.isLastKnown
            ? (snapshot.quotaStatus == .fresh ? .stale : PresentationFreshness(snapshot.quotaStatus))
            : .fresh
        let hasSafeClaudeFallbackReason = snapshot.claudeQuotaFailureReason != nil
        let remaining = MetricFormatter.quotaRemaining(window.remainingPercent)
        // On the caption line Fable borrows the caption's state, so it sits there
        // only while the two agree and it has no reason of its own.
        let sharesTheFigureState = failureReasonText == nil && window.isLastKnown == figureIsLastKnown
        return FableQuotaDetail(
            remaining: remaining,
            freshness: freshness,
            isLastKnown: window.isLastKnown,
            statusText: failureReasonText ?? (hasSafeClaudeFallbackReason ? nil : Self.fableStatus(freshness)),
            lastCheckedText: window.isLastKnown
                ? window.observedAt.map { DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .short) }
                : nil,
            placement: sharesTheFigureState ? .captionLine : .ownLine,
            captionAccessibilityValue: window.isLastKnown
                ? "\(remaining) remaining, last known"
                : "\(remaining) remaining"
        )
    }

    private static func fableStatus(_ freshness: PresentationFreshness) -> String? {
        switch freshness {
        case .fresh, .unavailable: return nil
        // A stale quota is "Last known" (see `FableQuotaDetail.compactStatusText`), not a warning.
        case .stale: return nil
        case .requiresAuthentication: return String(localized: "Authentication required")
        case .error: return String(localized: "Error")
        }
    }

    private static func dashboardTokens(_ value: UInt64) -> String {
        let divisor: Double
        let suffix: String
        switch value {
        case 1_000_000_000...:
            divisor = 1_000_000_000
            suffix = "B"
        case 1_000_000...:
            divisor = 1_000_000
            suffix = "M"
        case 1_000...:
            divisor = 1_000
            suffix = "K"
        default:
            return String(value)
        }
        return String(format: "%.2f", Double(value) / divisor)
            .replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression) + suffix
    }

    static let unavailableText = "Unavailable"

    /// "64 percent", for VoiceOver.
    private static func spokenPercent(_ value: Double) -> String {
        "\(Int(value.rounded())) percent"
    }

    /// A stale row's value starts "Stale, ".
    private static func stalePrefixed(_ value: String, _ freshness: DashboardFreshness) -> String {
        freshness == .stale ? "Stale, \(value)" : value
    }

    /// "20.5 GiB used of 32.0 GiB". The total is the reported one, or used plus free when the
    /// platform did not report it; nil while the used amount is unknown.
    private static func usedOfTotal(
        used: UInt64?, free: UInt64?, total: UInt64?, format: (UInt64?) -> String
    ) -> String? {
        guard let used else { return nil }
        let sum = free.flatMap { used.addingReportingOverflow($0) }
        guard let total = total ?? (sum.flatMap { $0.overflow ? nil : $0.partialValue }) else { return nil }
        return "\(format(used)) used of \(format(total))"
    }

    private static func percentage(_ value: MetricPercentage?) -> String {
        guard let value else { return "—" }
        return "\(Int(value.value.rounded()))%"
    }

    private static func binaryBytes(_ value: UInt64?) -> String {
        format(value, divisor: 1_024, units: ["B", "KiB", "MiB", "GiB", "TiB"])
    }

    private static func decimalBytes(_ value: UInt64?) -> String {
        format(value, divisor: 1_000, units: ["B", "KB", "MB", "GB", "TB"])
    }

    private static func transfer(_ value: UInt64?) -> String {
        format(value, divisor: 1_000, units: ["B/s", "KB/s", "MB/s", "GB/s"])
    }

    private static func format(_ value: UInt64?, divisor: Double, units: [String]) -> String {
        guard let value else { return "—" }
        var amount = Double(value)
        var index = 0
        while amount >= divisor && index < units.count - 1 {
            amount /= divisor
            index += 1
        }
        return index == 0 ? "\(value) \(units[index])" : String(format: "%.1f %@", amount, units[index])
    }

    private static func ratioPercent(used: UInt64?, available: UInt64?) -> Double? {
        guard let used, let available else { return nil }
        let total = used.addingReportingOverflow(available)
        guard !total.overflow, total.partialValue > 0 else { return nil }
        return min(100, (Double(used) / Double(total.partialValue)) * 100)
    }

    static func batteryStatus(_ powerState: BatteryPowerState?) -> String {
        switch powerState {
        case .charging: "Charging"
        case .pluggedIn: "Plugged in"
        case .onBattery: "On battery"
        case nil: "—"
        }
    }

    private static func isIPv4(_ address: String) -> Bool {
        address.split(separator: ".").count == 4
    }
}

@MainActor
public final class SystemDashboardModel: ObservableObject {
    @Published public private(set) var presentation: SystemDashboardPresentation
    @Published public private(set) var history: SystemDashboardHistory
    private var latestSnapshot: CombinedUsageSnapshot
    private var latestConfiguration: SystemMonitorConfiguration
    private var latestClaudeAutomaticChecksOff: Bool
    private var latestClaudeCheckInFlight: Bool
    private var latestLoginStates: [ProviderID: ProviderLoginState]

    public init(
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        claudeAutomaticChecksOff: Bool = false,
        claudeCheckInFlight: Bool = false,
        loginStates: [ProviderID: ProviderLoginState] = [:]
    ) {
        latestSnapshot = snapshot
        latestConfiguration = configuration
        latestClaudeAutomaticChecksOff = claudeAutomaticChecksOff
        latestClaudeCheckInFlight = claudeCheckInFlight
        latestLoginStates = loginStates
        presentation = SystemDashboardPresentation(
            snapshot: snapshot, configuration: configuration, claudeAutomaticChecksOff: claudeAutomaticChecksOff,
            claudeCheckInFlight: claudeCheckInFlight, loginStates: loginStates)
        var initialHistory = SystemDashboardHistory()
        initialHistory.append(snapshot.system)
        history = initialHistory
    }

    public func update(
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        claudeAutomaticChecksOff: Bool,
        claudeCheckInFlight: Bool,
        loginStates: [ProviderID: ProviderLoginState]
    ) {
        latestSnapshot = snapshot
        latestConfiguration = configuration
        latestClaudeAutomaticChecksOff = claudeAutomaticChecksOff
        latestClaudeCheckInFlight = claudeCheckInFlight
        latestLoginStates = loginStates
        presentation = SystemDashboardPresentation(
            snapshot: snapshot, configuration: configuration, claudeAutomaticChecksOff: claudeAutomaticChecksOff,
            claudeCheckInFlight: claudeCheckInFlight, loginStates: loginStates)
        history.append(snapshot.system)
    }

    public func reproject(at now: Date) {
        presentation = SystemDashboardPresentation(
            snapshot: latestSnapshot, configuration: latestConfiguration,
            claudeAutomaticChecksOff: latestClaudeAutomaticChecksOff,
            claudeCheckInFlight: latestClaudeCheckInFlight, loginStates: latestLoginStates, now: now)
    }
}

private extension ProviderSnapshot {
    static func unavailable(for provider: ProviderID) -> ProviderSnapshot {
        ProviderSnapshot(
            provider: provider,
            usage: nil,
            quota: nil,
            usageStatus: .unavailable,
            quotaStatus: .unavailable,
            updatedAt: .now
        )
    }
}
