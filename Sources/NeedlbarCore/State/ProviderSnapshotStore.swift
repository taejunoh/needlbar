import Foundation
import NeedlbarClaudeStatusLineSupport

public struct QuotaAlertSample: Sendable, Equatable {
    public let provider: ProviderID
    public let quota: QuotaSnapshot?
    public let status: DataStatus
    public let lastSuccessfulAt: Date?
    public let revision: UInt64

    public init(
        provider: ProviderID,
        quota: QuotaSnapshot?,
        status: DataStatus,
        lastSuccessfulAt: Date?,
        revision: UInt64
    ) {
        self.provider = provider
        self.quota = quota
        self.status = status
        self.lastSuccessfulAt = lastSuccessfulAt
        self.revision = revision
    }
}

public actor ProviderSnapshotStore {
    private struct StreamState<Value: Sendable>: Sendable {
        var value: Value?
        var lastSuccessfulAt: Date?
        var latestFailure: DataStatus?
        var usageDayProvenance: WidgetUsageDayProvenance?
    }

    private struct State: Sendable {
        var usage = StreamState<UsageSnapshot>()
        var quota = StreamState<QuotaSnapshot>()
        var claudeQuotaFailureReason: ClaudeQuotaFailureReason?
        var claudeStatusLineQuota: StatusLineQuotaRecord?
        var quotaRevision: UInt64 = 0
        var everUpdated = false
        var updatedAt: Date
    }

    private var states: [ProviderID: State] = [:]
    private let now: @Sendable () -> Date
    private var updateContinuations: [UUID: AsyncStream<[ProviderSnapshot]>.Continuation] = [:]
    private var quotaAlertContinuations: [UUID: AsyncStream<Void>.Continuation] = [:]

    public init(now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
    }

    public func applyUsage(
        _ usage: UsageSnapshot,
        for provider: ProviderID,
        at date: Date? = nil,
        widgetDayProvenance: WidgetUsageDayProvenance? = nil
    ) {
        let timestamp = date ?? now()
        var state = state(for: provider, timestamp: timestamp)
        state.usage.value = usage
        state.usage.lastSuccessfulAt = timestamp
        state.usage.latestFailure = nil
        state.usage.usageDayProvenance = widgetDayProvenance
        state.everUpdated = true
        state.updatedAt = timestamp
        states[provider] = state
        publishUpdates()
    }

    public func applyQuota(_ quota: QuotaSnapshot, for provider: ProviderID, at date: Date? = nil) {
        let timestamp = date ?? now()
        var state = state(for: provider, timestamp: timestamp)
        state.quota.value = quota
        state.quota.lastSuccessfulAt = timestamp
        state.quota.latestFailure = nil
        state.claudeQuotaFailureReason = nil
        state.quotaRevision &+= 1
        state.everUpdated = true
        state.updatedAt = timestamp
        states[provider] = state
        publishUpdates()
        publishQuotaAlertChange()
    }

    public func markUsageFailure(for provider: ProviderID, status: DataStatus, at date: Date? = nil) {
        let timestamp = date ?? now()
        var state = state(for: provider, timestamp: timestamp)
        state.usage.latestFailure = normalizedFailure(status, lastSuccessfulAt: state.usage.lastSuccessfulAt)
        state.everUpdated = true
        state.updatedAt = timestamp
        states[provider] = state
        publishUpdates()
    }

    public func markQuotaFailure(
        for provider: ProviderID,
        status: DataStatus,
        claudeFailureReason: ClaudeQuotaFailureReason? = nil,
        at date: Date? = nil
    ) {
        let timestamp = date ?? now()
        var state = state(for: provider, timestamp: timestamp)
        state.quota.latestFailure = normalizedFailure(status, lastSuccessfulAt: state.quota.lastSuccessfulAt)
        if provider == .claude, let claudeFailureReason {
            state.claudeQuotaFailureReason = claudeFailureReason
        }
        state.everUpdated = true
        state.updatedAt = timestamp
        states[provider] = state
        publishUpdates()
    }

    /// Puts back a reading kept from an earlier launch (spec 2026-11-30 §4). It keeps
    /// its own time and reads as `.stale`, so every surface shows it as last known and
    /// no alert treats it as new: the revision does not move and no alert signal is
    /// sent. It does nothing once this provider's quota has a value, a time or a
    /// failure, so it can never replace a live reading.
    public func restoreQuota(_ quota: QuotaSnapshot, for provider: ProviderID, lastSuccessfulAt: Date) {
        var state = state(for: provider, timestamp: lastSuccessfulAt)
        guard state.quota.value == nil,
              state.quota.lastSuccessfulAt == nil,
              state.quota.latestFailure == nil else { return }
        state.quota.value = quota
        state.quota.lastSuccessfulAt = lastSuccessfulAt
        state.quota.latestFailure = .stale(lastSuccessfulAt: lastSuccessfulAt)
        // Usage may already have moved `updatedAt` on; it never goes back.
        state.updatedAt = state.everUpdated ? max(state.updatedAt, lastSuccessfulAt) : lastSuccessfulAt
        state.everUpdated = true
        states[provider] = state
        publishUpdates()
    }

    /// Status-line observations do not change direct quota freshness, errors, alerts, widgets, or exports.
    public func applyClaudeStatusLineQuota(_ incoming: StatusLineQuotaRecord) {
        guard incoming.schemaVersion == StatusLineQuotaRecord.currentSchemaVersion else { return }
        var state = state(for: .claude, timestamp: now())
        let merged = state.claudeStatusLineQuota.map {
            StatusLineQuotaMerger.merge(existing: $0, incoming: incoming)
        } ?? incoming
        guard state.claudeStatusLineQuota != merged else { return }
        state.claudeStatusLineQuota = merged
        states[.claude] = state
        publishUpdates()
    }

    /// Revalidate the active private-store generation inside this actor before changing display state.
    /// The closure and state mutation have no suspension point between them.
    public func applyClaudeStatusLineQuota(
        _ incoming: StatusLineQuotaRecord?,
        expectedGeneration: UUID?,
        activeGeneration: @Sendable () -> UUID?
    ) {
        let active = activeGeneration()
        guard active == expectedGeneration else {
            clearClaudeStatusLineQuotaUnlessActive(active)
            return
        }
        if let incoming, incoming.generation == expectedGeneration {
            applyClaudeStatusLineQuota(incoming)
        } else {
            clearClaudeStatusLineQuota()
        }
    }

    /// A delayed disconnect callback must not erase data from a newer reconnection.
    public func reconcileClaudeStatusLineQuota(activeGeneration: @Sendable () -> UUID?) {
        clearClaudeStatusLineQuotaUnlessActive(activeGeneration())
    }

    private func clearClaudeStatusLineQuotaUnlessActive(_ active: UUID?) {
        if let retained = states[.claude]?.claudeStatusLineQuota,
           retained.generation != active {
            clearClaudeStatusLineQuota()
        }
    }

    public func clearClaudeStatusLineQuota() {
        guard var state = states[.claude], state.claudeStatusLineQuota != nil else { return }
        state.claudeStatusLineQuota = nil
        states[.claude] = state
        publishUpdates()
    }

    public func snapshot(for provider: ProviderID) -> ProviderSnapshot {
        let state = states[provider] ?? State(updatedAt: now())
        return ProviderSnapshot(
            provider: provider,
            usage: state.usage.value,
            quota: state.quota.value,
            usageStatus: status(for: state.usage),
            quotaStatus: status(for: state.quota),
            updatedAt: state.updatedAt,
            claudeQuotaFailureReason: state.claudeQuotaFailureReason,
            quotaLastSuccessfulAt: state.quota.lastSuccessfulAt,
            claudeStatusLineQuota: provider == .claude ? state.claudeStatusLineQuota : nil
        )
    }

    public func snapshots() -> [ProviderSnapshot] {
        ProviderID.allCases.map { snapshot(for: $0) }
    }

    public func captureForExport(exportedAt: Date) -> ExportCapture {
        ExportCapture(
            exportedAt: exportedAt,
            providers: ProviderID.allCases.map { provider in
                let state = states[provider] ?? State(updatedAt: exportedAt)
                return ProviderExportState(
                    provider: provider,
                    usage: state.usage.value,
                    quota: state.quota.value,
                    usageStatus: status(for: state.usage),
                    quotaStatus: status(for: state.quota),
                    usageLastSuccessfulAt: state.usage.lastSuccessfulAt,
                    quotaLastSuccessfulAt: state.quota.lastSuccessfulAt,
                    everUpdated: state.everUpdated,
                    updatedAt: state.everUpdated ? state.updatedAt : nil
                )
            }
        )
    }

    public func captureForWidget(exportedAt: Date) -> WidgetStoreCapture {
        WidgetStoreCapture(exportedAt: exportedAt, providers: ProviderID.allCases.map { provider in
            let state = states[provider] ?? State(updatedAt: exportedAt)
            return WidgetProviderCapture(
                provider: provider,
                usage: state.usage.value,
                quota: state.quota.value,
                usageStatus: status(for: state.usage),
                quotaStatus: status(for: state.quota),
                usageLastSuccessfulAt: state.usage.lastSuccessfulAt,
                quotaLastSuccessfulAt: state.quota.lastSuccessfulAt,
                usageDayProvenance: state.usage.usageDayProvenance,
                claudeQuotaFailureReason: provider == .claude ? state.claudeQuotaFailureReason : nil
            )
        })
    }

    public func quotaAlertCapture() -> [QuotaAlertSample] {
        ProviderID.allCases.map { currentQuotaAlertSample(for: $0) }
    }

    public func currentQuotaAlertSample(for provider: ProviderID) -> QuotaAlertSample {
        let state = states[provider] ?? State(updatedAt: now())
        return QuotaAlertSample(
            provider: provider,
            quota: state.quota.value,
            status: status(for: state.quota),
            lastSuccessfulAt: state.quota.lastSuccessfulAt,
            revision: state.quotaRevision
        )
    }

    public func quotaAlertChangeSignals() -> AsyncStream<Void> {
        let identifier = UUID()
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            quotaAlertContinuations[identifier] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeQuotaAlertContinuation(identifier) }
            }
        }
    }

    public func updates() -> AsyncStream<[ProviderSnapshot]> {
        let identifier = UUID()
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            updateContinuations[identifier] = continuation
            continuation.yield(snapshots())
            continuation.onTermination = { [weak self] _ in
                Task {
                    await self?.removeUpdateContinuation(identifier)
                }
            }
        }
    }

    private func state(for provider: ProviderID, timestamp: Date) -> State {
        states[provider] ?? State(updatedAt: timestamp)
    }

    private func publishUpdates() {
        let snapshots = snapshots()
        for continuation in updateContinuations.values {
            continuation.yield(snapshots)
        }
    }

    private func publishQuotaAlertChange() {
        for continuation in quotaAlertContinuations.values {
            continuation.yield()
        }
    }

    private func removeUpdateContinuation(_ identifier: UUID) {
        updateContinuations.removeValue(forKey: identifier)
    }

    private func removeQuotaAlertContinuation(_ identifier: UUID) {
        quotaAlertContinuations.removeValue(forKey: identifier)
    }

    private func normalizedFailure(_ status: DataStatus, lastSuccessfulAt: Date?) -> DataStatus {
        switch status {
        case .fresh:
            return .error(message: "Refresh failed.", lastSuccessfulAt: lastSuccessfulAt)
        case .stale:
            if let lastSuccessfulAt {
                return .stale(lastSuccessfulAt: lastSuccessfulAt)
            }
            return .unavailable
        case .unavailable:
            return .unavailable
        case .requiresAuthentication:
            return .requiresAuthentication
        case .error(let message, _):
            return .error(message: message, lastSuccessfulAt: lastSuccessfulAt)
        }
    }

    private func status<Value: Sendable>(for stream: StreamState<Value>) -> DataStatus {
        guard let failure = stream.latestFailure else {
            return stream.value == nil ? .unavailable : .fresh
        }

        switch failure {
        case .requiresAuthentication where stream.value == nil:
            return .requiresAuthentication
        case .unavailable where stream.value == nil:
            return .unavailable
        case .stale(let lastSuccessfulAt):
            return .stale(lastSuccessfulAt: lastSuccessfulAt)
        case .requiresAuthentication:
            return .error(
                message: DataStatus.authenticationRequiredMessage,
                lastSuccessfulAt: stream.lastSuccessfulAt
            )
        case .unavailable:
            return .error(message: "Data is unavailable.", lastSuccessfulAt: stream.lastSuccessfulAt)
        case .error(let message, _):
            return .error(message: message, lastSuccessfulAt: stream.lastSuccessfulAt)
        case .fresh:
            return stream.value == nil ? .unavailable : .fresh
        }
    }
}

extension ProviderSnapshotStore: ExportCaptureProviding {}
