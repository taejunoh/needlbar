public enum ProviderID: String, Codable, CaseIterable, Sendable {
    case claude
    case codex
    /// Shown as "Grok": Cursor was renamed Grok Build on 2026-11-30. The raw value stays,
    /// because saved settings, the widget projection, exports and the bridge all use it.
    case cursor
}
