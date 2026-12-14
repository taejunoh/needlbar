import Foundation

/// Whether a Claude quota check is in flight, derived from attempt events.
///
/// The ledger holds one active attempt, so this keeps one slot and matches by
/// attempt id instead of counting events: a stale completion or invalidation for
/// an earlier attempt must not clear a newer one, and a newer start replaces it.
public struct ClaudeQuotaCheckActivity: Equatable, Sendable {
    public private(set) var activeAttemptID: UUID?
    public var isInFlight: Bool { activeAttemptID != nil }

    public init() {}

    public mutating func record(_ event: QuotaAttemptEvent) {
        switch event.phase {
        case .started:
            activeAttemptID = event.id
        case .completed, .invalidated:
            if activeAttemptID == event.id { activeAttemptID = nil }
        }
    }

    public mutating func reset() { activeAttemptID = nil }
}
