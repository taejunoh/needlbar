import Foundation

/// The words for a provider sign-in, in one place for Settings and the dashboard
/// row, so the two never describe the same state differently.
public enum ProviderLoginCopy {
    /// Whether a sign-in is running, so its button is disabled.
    public static func isInProgress(_ state: ProviderLoginState) -> Bool {
        switch state {
        case .launching, .awaitingBrowser, .refreshingQuota: true
        case .idle, .connected, .failed: false
        }
    }

    /// The caption under a sign-in row in Settings.
    public static func statusLine(for state: ProviderLoginState) -> String {
        switch state {
        case .idle: "Sign in opens the provider's browser flow."
        case .launching: "Starting sign-in…"
        case .awaitingBrowser: "Continue sign-in in your browser."
        case .refreshingQuota: "Verifying quota…"
        case .connected: "Connected."
        case let .failed(failure): failureLine(for: failure)
        }
    }

    public static func failureLine(for failure: ProviderLoginFailure) -> String {
        switch failure {
        case .cliNotInstalled: "CLI not found."
        case .launchFailed: "Login could not start."
        case .cancelled: "Login cancelled."
        case .timedOut: "Login timed out."
        case .providerRejected, .unsupportedProvider: "Login incomplete."
        case .verificationFailed: "Could not verify the connection."
        }
    }

    /// The title of a dashboard row's sign-in button while a sign-in runs, or nil
    /// when none does. The button is disabled with this title.
    public static func progressButtonTitle(for state: ProviderLoginState) -> String? {
        switch state {
        case .launching, .awaitingBrowser: "Continue in browser…"
        case .refreshingQuota: "Verifying…"
        case .idle, .connected, .failed: nil
        }
    }

    /// The failure a dashboard row shows under its caption. Cancelling is the
    /// user's own choice, so it shows nothing there.
    public static func dashboardFailureLine(for state: ProviderLoginState) -> String? {
        guard case let .failed(failure) = state, failure != .cancelled else { return nil }
        return failureLine(for: failure)
    }
}
