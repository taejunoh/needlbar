import Foundation

public enum DataStatus: Sendable, Equatable {
    case fresh
    case stale(lastSuccessfulAt: Date)
    case unavailable
    case requiresAuthentication
    case error(message: String, lastSuccessfulAt: Date?)
}

extension DataStatus {
    /// The message a stream reports when a sign-in failure arrives while it still
    /// holds a value. Written only by `ProviderSnapshotStore`; surfaces compare
    /// against it through `isAuthenticationRequired`.
    public static let authenticationRequiredMessage = "Authentication is required."

    /// True when the provider needs a sign-in, whether or not an earlier value is
    /// still kept: `.requiresAuthentication` without a value, or the `.error` the
    /// store builds when a value is kept.
    public var isAuthenticationRequired: Bool {
        switch self {
        case .requiresAuthentication:
            return true
        case .error(let message, _):
            return message == Self.authenticationRequiredMessage
        case .fresh, .stale, .unavailable:
            return false
        }
    }
}
