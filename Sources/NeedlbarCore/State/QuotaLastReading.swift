import Foundation

/// One provider's last successful quota reading, as kept across launches.
public struct QuotaLastReading: Sendable, Equatable {
    public let quota: QuotaSnapshot
    public let lastSuccessfulAt: Date

    public init(quota: QuotaSnapshot, lastSuccessfulAt: Date) {
        self.quota = quota
        self.lastSuccessfulAt = lastSuccessfulAt
    }
}

/// The titles the quota parsers give each window. The saved file holds no titles, so
/// a restored window takes its title from here, and a window that is not listed is
/// neither saved nor restored. A new provider adds rows here, not a file format.
public enum QuotaWindowTitles {
    private static let titles: [ProviderID: [String: String]] = [
        .claude: [
            "claude.session": "Session",
            "claude.weekly": "Weekly",
            QuotaWindow.claudeFableWeeklyID: "Fable weekly",
        ],
        .codex: [
            "codex.primary": "Primary",
            "codex.secondary": "Secondary",
        ],
    ]

    public static func title(for windowID: String, provider: ProviderID) -> String? {
        titles[provider]?[windowID]
    }
}

/// The bytes of the saved readings. Encoding and decoding apply the same window
/// rules, and neither throws: anything that cannot be kept is left out.
public enum QuotaLastReadingCodec {
    public static let schemaVersion = 1
    public static let maximumBytes = 16 * 1024

    private struct Document: Codable {
        let schemaVersion: Int
        let providers: [String: Provider]
    }

    private struct Provider: Codable {
        let lastSuccessfulAt: Date
        let windows: [Window]
    }

    private struct Window: Codable {
        let id: String
        let usedPercent: Double
        let resetsAt: Date?
    }

    /// `nil` when no provider has a window to save, or when the bytes pass the cap.
    public static func encode(_ readings: [ProviderID: QuotaLastReading]) -> Data? {
        var providers: [String: Provider] = [:]
        for (provider, reading) in readings {
            let windows = validWindows(
                reading.quota.windows.map { Window(id: $0.id, usedPercent: $0.usedPercent, resetsAt: $0.resetsAt) },
                provider: provider
            )
            guard !windows.isEmpty, reading.lastSuccessfulAt.timeIntervalSince1970.isFinite else { continue }
            providers[provider.rawValue] = Provider(lastSuccessfulAt: reading.lastSuccessfulAt, windows: windows)
        }
        guard !providers.isEmpty else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .secondsSince1970
        guard let bytes = try? encoder.encode(Document(schemaVersion: schemaVersion, providers: providers)),
              bytes.count <= maximumBytes else { return nil }
        return bytes
    }

    /// Empty for bytes that pass the cap, do not decode, or carry another version.
    /// A provider whose time is in the future is dropped: the widget mapper throws
    /// on a future time, and a throw would stop every widget update.
    public static func decode(_ bytes: Data, now: Date) -> [ProviderID: QuotaLastReading] {
        guard bytes.count <= maximumBytes else { return [:] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let document = try? decoder.decode(Document.self, from: bytes),
              document.schemaVersion == schemaVersion else { return [:] }
        var readings: [ProviderID: QuotaLastReading] = [:]
        for (key, saved) in document.providers {
            guard let provider = ProviderID(rawValue: key),
                  saved.lastSuccessfulAt.timeIntervalSince1970.isFinite,
                  saved.lastSuccessfulAt <= now else { continue }
            let windows = validWindows(saved.windows, provider: provider).compactMap { window -> QuotaWindow? in
                guard let title = QuotaWindowTitles.title(for: window.id, provider: provider) else { return nil }
                return try? QuotaWindow(
                    id: window.id, title: title, usedPercent: window.usedPercent, resetsAt: window.resetsAt)
            }
            guard !windows.isEmpty else { continue }
            readings[provider] = QuotaLastReading(
                quota: QuotaSnapshot(windows: windows), lastSuccessfulAt: saved.lastSuccessfulAt)
        }
        return readings
    }

    /// Windows the table names, with a usable percent and reset. Two windows with one
    /// ID cannot be told apart, so neither is kept.
    private static func validWindows(_ windows: [Window], provider: ProviderID) -> [Window] {
        let counts = Dictionary(grouping: windows, by: \.id).mapValues(\.count)
        return windows.filter { window in
            QuotaWindowTitles.title(for: window.id, provider: provider) != nil
                && counts[window.id] == 1
                && window.usedPercent.isFinite
                && (0 ... 100).contains(window.usedPercent)
                && (window.resetsAt?.timeIntervalSince1970.isFinite ?? true)
        }
    }
}
