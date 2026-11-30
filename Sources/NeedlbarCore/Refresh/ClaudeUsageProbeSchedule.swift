import Foundation

/// When a `claude -p /usage` run may start. A value with no clock, process or
/// store, owned by `RefreshCoordinator`. There is no timed run and no automatic
/// retry: an automatic run starts at launch, when automatic runs are turned on
/// or Claude is shown again, when the dashboard is opened, and after a shown
/// limit resets. Everything else is a manual request.
struct ClaudeUsageProbeSchedule: Sendable, Equatable {
    enum Action: Equatable, Sendable {
        case start
        /// Refused or joined. A refused startup request stays in
        /// `pendingTrigger`; a manual request joins the run in flight.
        case none
    }

    static let minimumInterval: TimeInterval = 5 * 60
    static let backoffSteps: [TimeInterval] = [5 * 60, 10 * 60, 20 * 60, 30 * 60]

    /// Off by default (spec 2026-11-16): while off, only a manual request starts a run.
    private(set) var automaticRunsEnabled: Bool
    private(set) var lastStartedAt: Date?
    private(set) var consecutiveAutomaticFailures = 0
    private(set) var backoffUntil: Date?
    private(set) var pendingTrigger: QuotaRefreshTrigger?

    init(automaticRunsEnabled: Bool = false) {
        self.automaticRunsEnabled = automaticRunsEnabled
    }

    /// Turning off drops every queued or delayed automatic run and keeps
    /// `lastStartedAt`, so the five-minute floor still holds after turning on again.
    /// A call that does not change the value does nothing.
    mutating func setAutomaticRunsEnabled(_ enabled: Bool) {
        guard enabled != automaticRunsEnabled else { return }
        automaticRunsEnabled = enabled
        guard !enabled else { return }
        pendingTrigger = nil
        backoffUntil = nil
        consecutiveAutomaticFailures = 0
    }

    mutating func request(_ trigger: QuotaRefreshTrigger, now: Date, inFlight: Bool) -> Action {
        if trigger == .manual { return inFlight ? .none : .start }
        // While off a refused request leaves nothing pending.
        guard automaticRunsEnabled else { return .none }
        guard !inFlight, automaticRunIsAllowed(now: now) else {
            // An open is answered now or not at all. Queued, it would start later
            // with nobody looking, which is a timed run.
            if trigger == .dashboardOpened { return .none }
            // A refused resume is queued only when no run has started yet. Otherwise
            // a run started within the last five minutes, so its reading is current
            // and turning on right after Check now starts no second run.
            if trigger != .automaticResumed || lastStartedAt == nil {
                pendingTrigger = pendingTrigger ?? trigger
            }
            return .none
        }
        return .start
    }

    /// The automatic run that is due now, if any. A pending request comes
    /// first, then a passed reset. Nothing else is ever due: no timer and no retry.
    func dueTrigger(resetTimes: [Date], now: Date, inFlight: Bool) -> QuotaRefreshTrigger? {
        guard !inFlight, automaticRunIsAllowed(now: now) else { return nil }
        if let pendingTrigger { return pendingTrigger }
        let resetPassed = resetTimes.contains { reset in
            reset <= now && (lastStartedAt.map { $0 < reset } ?? true)
        }
        return resetPassed ? .windowReset : nil
    }

    mutating func recordStart(at date: Date) {
        lastStartedAt = date
        pendingTrigger = nil
    }

    mutating func recordSuccess() {
        consecutiveAutomaticFailures = 0
        backoffUntil = nil
    }

    /// A failed automatic run starts a backoff window in which automatic runs are
    /// refused. It schedules no retry. A manual failure changes nothing: it
    /// neither counts nor clears the backoff. While automatic runs are off no
    /// failure does, so no backoff can exist while off, even for an automatic run
    /// that was in flight at turn-off.
    mutating func recordFailure(trigger: QuotaRefreshTrigger, at date: Date) {
        guard trigger != .manual, automaticRunsEnabled else { return }
        let step = Self.backoffSteps[min(consecutiveAutomaticFailures, Self.backoffSteps.count - 1)]
        consecutiveAutomaticFailures += 1
        backoffUntil = date.addingTimeInterval(step)
    }

    private func automaticRunIsAllowed(now: Date) -> Bool {
        guard automaticRunsEnabled else { return false }
        if let lastStartedAt {
            let age = now.timeIntervalSince(lastStartedAt)
            // A negative age means the clock was set back, not that a run just started.
            if age >= 0, age < Self.minimumInterval { return false }
        }
        if let backoffUntil {
            let remaining = backoffUntil.timeIntervalSince(now)
            if remaining > 0, remaining <= Self.backoffSteps[Self.backoffSteps.count - 1] { return false }
        }
        return true
    }
}
