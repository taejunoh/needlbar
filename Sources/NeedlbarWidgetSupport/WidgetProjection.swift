import Foundation

public enum WidgetProvider: String, Codable, CaseIterable, Sendable {
    case claude
    case codex
    case cursor
    case gemini
}

public enum WidgetStreamState: String, Codable, Sendable {
    case fresh
    case stale
    case unavailable
}

public enum WidgetQuotaWindowID: String, Codable, Sendable, CaseIterable {
    case claudeSession = "claude.session"
    case claudeWeekly = "claude.weekly"
    case codexPrimary = "codex.primary"
    case codexSecondary = "codex.secondary"

    public var provider: WidgetProvider {
        rawValue.hasPrefix("claude.") ? .claude : .codex
    }

    public var categoryLabel: String {
        switch self {
        case .claudeSession: "Session"
        case .claudeWeekly: "Weekly"
        case .codexPrimary: "Primary"
        case .codexSecondary: "Secondary"
        }
    }
}

public struct WidgetQuotaHeadline: Codable, Sendable, Equatable {
    public let id: WidgetQuotaWindowID
    public let remainingPercent: Double
    public let resetsAt: Date?

    public init(id: WidgetQuotaWindowID, remainingPercent: Double, resetsAt: Date?) {
        self.id = id
        self.remainingPercent = remainingPercent
        self.resetsAt = resetsAt
    }
}

/// The remaining Fable percent, shown as secondary text on the Claude column. It has no
/// window ID and no timestamp of its own: it comes from the same report as the Claude
/// headline, so the row's freshness and last successful time apply to it.
public struct WidgetFableReading: Codable, Sendable, Equatable {
    public let remainingPercent: Double
    public let resetsAt: Date?

    public init(remainingPercent: Double, resetsAt: Date?) {
        self.remainingPercent = remainingPercent
        self.resetsAt = resetsAt
    }

    /// Whether a quota row for `provider` with this last successful time may carry the
    /// reading. The row, the projection and the app's mapper all use this one rule.
    public func isValid(for provider: WidgetProvider, lastSuccessfulAt: Date?) -> Bool {
        provider == .claude
            && lastSuccessfulAt != nil
            && remainingPercent.isFinite
            && (0...100).contains(remainingPercent)
            && (resetsAt?.timeIntervalSinceReferenceDate.isFinite ?? true)
    }
}

/// Why the Claude reading stopped updating, when the widget can say so. Both decoders
/// read it as a string and drop a value they do not know, so a later case cannot
/// blank an older widget.
public enum WidgetQuotaStaleReason: String, Codable, Sendable, Equatable {
    /// Claude Code finished its usage check without plan usage.
    case planUsageUnavailable

    /// Whether a quota row with these values may carry the reason: only the Claude row,
    /// with a last successful time and a headline, while its stream is not fresh. The
    /// row, the projection and the app's mapper all use this one rule.
    public func isValid(
        for provider: WidgetProvider,
        stream: WidgetStreamState,
        lastSuccessfulAt: Date?,
        headline: WidgetQuotaHeadline?
    ) -> Bool {
        provider == .claude && lastSuccessfulAt != nil && headline != nil && stream != .fresh
    }
}

public struct WidgetQuotaRow: Codable, Sendable, Equatable {
    public let provider: WidgetProvider
    public let stream: WidgetStreamState
    public let lastSuccessfulAt: Date?
    public let headline: WidgetQuotaHeadline?
    /// Only on the Claude row. `nil` encodes as no key, as before the field existed.
    public let fable: WidgetFableReading?
    /// Only on a stopped Claude row. `nil` encodes as no key, as before the field existed.
    public let staleReason: WidgetQuotaStaleReason?

    public init(
        provider: WidgetProvider,
        stream: WidgetStreamState,
        lastSuccessfulAt: Date?,
        headline: WidgetQuotaHeadline?,
        fable: WidgetFableReading? = nil,
        staleReason: WidgetQuotaStaleReason? = nil
    ) throws {
        guard provider == .claude || provider == .codex,
              headline.map({ $0.id.provider == provider }) ?? true,
              fable.map({ $0.isValid(for: provider, lastSuccessfulAt: lastSuccessfulAt) }) ?? true,
              staleReason.map({
                  $0.isValid(for: provider, stream: stream, lastSuccessfulAt: lastSuccessfulAt, headline: headline)
              }) ?? true else {
            throw WidgetProjectionError.invalidQuotaRow
        }
        self.provider = provider
        self.stream = stream
        self.lastSuccessfulAt = lastSuccessfulAt
        self.headline = headline
        self.fable = fable
        self.staleReason = staleReason
    }

    private enum CodingKeys: String, CodingKey {
        case provider
        case stream
        case lastSuccessfulAt
        case headline
        case fable
        case staleReason
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let provider = WidgetProvider(rawValue: try container.decode(String.self, forKey: .provider)),
              let stream = WidgetStreamState(rawValue: try container.decode(String.self, forKey: .stream)) else {
            throw WidgetProjectionError.invalidQuotaRow
        }
        let headline = try container.decodeIfPresent(WidgetQuotaHeadline.self, forKey: .headline)
        try self.init(
            provider: provider,
            stream: stream,
            lastSuccessfulAt: try container.decodeIfPresent(Date.self, forKey: .lastSuccessfulAt),
            headline: headline,
            fable: try container.decodeIfPresent(WidgetFableReading.self, forKey: .fable),
            // A value that is not a string reads as no reason, like an unknown one.
            staleReason: ((try? container.decodeIfPresent(String.self, forKey: .staleReason)) ?? nil)
                .flatMap(WidgetQuotaStaleReason.init(rawValue:))
        )
    }
}

public struct WidgetUsageRow: Codable, Sendable, Equatable {
    public let provider: WidgetProvider
    public let stream: WidgetStreamState
    public let localDayKey: String?
    public let utcOffsetSeconds: Int?
    public let lastSuccessfulAt: Date?
    public let todayTokens: UInt64?
    public let todayCostUSD: Decimal?

    public init(
        provider: WidgetProvider,
        stream: WidgetStreamState,
        localDayKey: String?,
        utcOffsetSeconds: Int?,
        lastSuccessfulAt: Date?,
        todayTokens: UInt64?,
        todayCostUSD: Decimal?
    ) {
        self.provider = provider
        self.stream = stream
        self.localDayKey = localDayKey
        self.utcOffsetSeconds = utcOffsetSeconds
        self.lastSuccessfulAt = lastSuccessfulAt
        self.todayTokens = todayTokens
        self.todayCostUSD = todayCostUSD
    }

    private enum CodingKeys: String, CodingKey {
        case provider
        case stream
        case localDayKey
        case utcOffsetSeconds
        case lastSuccessfulAt
        case todayTokens
        case todayCostUSD
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let provider = WidgetProvider(rawValue: try container.decode(String.self, forKey: .provider)),
              let stream = WidgetStreamState(rawValue: try container.decode(String.self, forKey: .stream)) else {
            throw WidgetProjectionError.invalidUsageRow
        }
        self.init(
            provider: provider,
            stream: stream,
            localDayKey: try container.decodeIfPresent(String.self, forKey: .localDayKey),
            utcOffsetSeconds: try container.decodeIfPresent(Int.self, forKey: .utcOffsetSeconds),
            lastSuccessfulAt: try container.decodeIfPresent(Date.self, forKey: .lastSuccessfulAt),
            todayTokens: try container.decodeIfPresent(UInt64.self, forKey: .todayTokens),
            todayCostUSD: try container.decodeIfPresent(Decimal.self, forKey: .todayCostUSD)
        )
    }
}

public struct WidgetTodaySummary: Codable, Sendable, Equatable {
    public enum Completeness: String, Codable, Sendable {
        case unavailable
        case partial
        case complete
    }

    public let completeness: Completeness
    public let totalTokens: UInt64?
    public let estimatedCostUSD: Decimal?

    public init(completeness: Completeness, totalTokens: UInt64?, estimatedCostUSD: Decimal?) {
        self.completeness = completeness
        self.totalTokens = totalTokens
        self.estimatedCostUSD = estimatedCostUSD
    }
}

public enum WidgetProjectionError: Error, Equatable, Sendable {
    case unsupportedSchema
    case tooLarge
    case invalidProviderOrder
    case invalidQuotaRow
    case invalidUsageRow
    case invalidTimestamp
    case invalidDay
    case invalidTodaySummary
}

private enum WidgetProjectionDateCodec {
    private static func wholeSecondFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withDashSeparatorInDate, .withColonSeparatorInTime, .withColonSeparatorInTimeZone]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }

    static func encode(_ date: Date) -> String {
        let interval = date.timeIntervalSince1970
        var seconds = floor(interval)
        var nanoseconds = Int64(((interval - seconds) * 1_000_000_000).rounded())
        if nanoseconds == 1_000_000_000 {
            seconds += 1
            nanoseconds = 0
        }

        let wholeSecond = wholeSecondFormatter().string(from: Date(timeIntervalSince1970: seconds))
        guard nanoseconds != 0 else { return wholeSecond }
        let digits = String(nanoseconds)
        let padded = String(repeating: "0", count: 9 - digits.count) + digits
        var end = padded.endIndex
        while padded[padded.index(before: end)] == "0" {
            end = padded.index(before: end)
        }
        return "\(wholeSecond.dropLast()).\(padded[..<end])Z"
    }

    static func decode(_ string: String) -> Date? {
        guard let decimal = string.lastIndex(of: ".") else {
            return wholeSecondFormatter().date(from: string)
        }

        let suffixStart = string.index(after: decimal)
        let fractionalAndZone = string[suffixStart...]
        guard let zoneStart = fractionalAndZone.firstIndex(where: { $0 == "Z" || $0 == "+" || $0 == "-" }) else {
            return nil
        }
        let fraction = fractionalAndZone[..<zoneStart]
        guard (1...9).contains(fraction.count), fraction.allSatisfy(\.isNumber) else {
            return nil
        }

        let base = String(string[..<decimal]) + String(fractionalAndZone[zoneStart...])
        guard let seconds = wholeSecondFormatter().date(from: base),
              let subsecond = Double("0.\(fraction)"),
              subsecond.isFinite else {
            return nil
        }
        return seconds.addingTimeInterval(subsecond)
    }
}

public struct WidgetProjection: Codable, Sendable, Equatable {
    public static let schemaVersion = 1
    public static let maximumEncodedBytes = 64 * 1024
    private static let usageRowProviders: [WidgetProvider] = [.claude, .codex, .cursor]

    public let schemaVersion: Int
    public let quotaRows: [WidgetQuotaRow]
    public let usageRows: [WidgetUsageRow]
    public let today: WidgetTodaySummary
    /// Usage of providers added after version 1. They are kept out of `usageRows` and `today`
    /// because an older widget accepts exactly three rows and checks their sum.
    /// `nil` encodes as no key, as before the field existed.
    public let additionalUsageRows: [WidgetUsageRow]?

    public init(
        quotaRows: [WidgetQuotaRow],
        usageRows: [WidgetUsageRow],
        today: WidgetTodaySummary,
        additionalUsageRows: [WidgetUsageRow]? = nil
    ) throws {
        self.schemaVersion = Self.schemaVersion
        self.quotaRows = quotaRows
        self.usageRows = usageRows
        self.today = today
        self.additionalUsageRows = Self.usableAdditionalRows(additionalUsageRows, referenceDate: nil)
        try Self.validate(self, referenceDate: nil)
    }

    /// The rows that can be shown, at most one for each provider. An additional row is
    /// secondary, so anything wrong with one drops it and never the rest of the file.
    private static func usableAdditionalRows(_ rows: [WidgetUsageRow]?, referenceDate: Date?) -> [WidgetUsageRow]? {
        var seen = Set(usageRowProviders)
        let usable = (rows ?? []).filter { row in
            row.todayTokens != nil
                && (try? validateUsageRow(row, referenceDate: referenceDate)) != nil
                && seen.insert(row.provider).inserted
        }
        return usable.isEmpty ? nil : usable
    }

    public static func encode(_ value: WidgetProjection) throws -> Data {
        try validate(value, referenceDate: nil)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(WidgetProjectionDateCodec.encode(date))
        }
        encoder.outputFormatting = [.sortedKeys]
        let bytes = try encoder.encode(value)
        guard bytes.count <= maximumEncodedBytes else {
            throw WidgetProjectionError.tooLarge
        }
        return bytes
    }

    public static func decode(_ bytes: Data, referenceDate: Date) throws -> WidgetProjection {
        guard bytes.count <= maximumEncodedBytes else {
            throw WidgetProjectionError.tooLarge
        }

        struct Header: Decodable {
            let schemaVersion: Int
        }

        let headerDecoder = JSONDecoder()
        guard try headerDecoder.decode(Header.self, from: bytes).schemaVersion == schemaVersion else {
            throw WidgetProjectionError.unsupportedSchema
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            guard let date = WidgetProjectionDateCodec.decode(value) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected an RFC3339 date.")
            }
            return date
        }
        do {
            let value = try decoder.decode(WidgetProjection.self, from: bytes)
            try validate(value, referenceDate: referenceDate)
            return try WidgetProjection(
                quotaRows: value.quotaRows,
                usageRows: value.usageRows,
                today: value.today,
                additionalUsageRows: usableAdditionalRows(value.additionalUsageRows, referenceDate: referenceDate)
            )
        } catch let error as WidgetProjectionError {
            throw error
        } catch {
            throw WidgetProjectionError.invalidProviderOrder
        }
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case quotaRows
        case usageRows
        case today
        case additionalUsageRows
    }

    /// One element of `additionalUsageRows`, or nothing when it does not decode, for example
    /// because its provider is newer than this widget.
    private struct LenientUsageRow: Decodable {
        let row: WidgetUsageRow?

        init(from decoder: Decoder) throws {
            row = try? WidgetUsageRow(from: decoder)
        }
    }

    private struct RawQuotaHeadline: Decodable {
        let id: String
        let remainingPercent: Double
        let resetsAt: Date?
    }

    private struct RawQuotaRow: Decodable {
        let provider: String
        let stream: String
        let lastSuccessfulAt: Date?
        let headline: RawQuotaHeadline?
        let fable: WidgetFableReading?
        let staleReason: String?

        private enum CodingKeys: String, CodingKey {
            case provider, stream, lastSuccessfulAt, headline, fable, staleReason
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            provider = try container.decode(String.self, forKey: .provider)
            stream = try container.decode(String.self, forKey: .stream)
            lastSuccessfulAt = try container.decodeIfPresent(Date.self, forKey: .lastSuccessfulAt)
            headline = try container.decodeIfPresent(RawQuotaHeadline.self, forKey: .headline)
            fable = try container.decodeIfPresent(WidgetFableReading.self, forKey: .fable)
            // A value that is not a string reads as no reason, like an unknown one.
            staleReason = (try? container.decodeIfPresent(String.self, forKey: .staleReason)) ?? nil
        }
    }

    private struct RawUsageRow: Decodable {
        let provider: String
        let stream: String
        let localDayKey: String?
        let utcOffsetSeconds: Int?
        let lastSuccessfulAt: Date?
        let todayTokens: UInt64?
        let todayCostUSD: Decimal?
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard try container.decode(Int.self, forKey: .schemaVersion) == Self.schemaVersion else {
            throw WidgetProjectionError.unsupportedSchema
        }

        let rawQuotaRows = try container.decode([RawQuotaRow].self, forKey: .quotaRows)
        let rawUsageRows = try container.decode([RawUsageRow].self, forKey: .usageRows)
        let today = try container.decode(WidgetTodaySummary.self, forKey: .today)

        let quotaRows = try rawQuotaRows.map { row in
            guard let provider = WidgetProvider(rawValue: row.provider),
                  let stream = WidgetStreamState(rawValue: row.stream) else {
                throw WidgetProjectionError.invalidQuotaRow
            }
            let headline = try row.headline.map { raw in
                guard let id = WidgetQuotaWindowID(rawValue: raw.id) else {
                    throw WidgetProjectionError.invalidQuotaRow
                }
                return WidgetQuotaHeadline(id: id, remainingPercent: raw.remainingPercent, resetsAt: raw.resetsAt)
            }
            return try WidgetQuotaRow(
                provider: provider,
                stream: stream,
                lastSuccessfulAt: row.lastSuccessfulAt,
                headline: headline,
                fable: row.fable,
                staleReason: row.staleReason.flatMap(WidgetQuotaStaleReason.init(rawValue:))
            )
        }

        let usageRows = try rawUsageRows.map { row in
            guard let provider = WidgetProvider(rawValue: row.provider),
                  let stream = WidgetStreamState(rawValue: row.stream) else {
                throw WidgetProjectionError.invalidUsageRow
            }
            return WidgetUsageRow(
                provider: provider,
                stream: stream,
                localDayKey: row.localDayKey,
                utcOffsetSeconds: row.utcOffsetSeconds,
                lastSuccessfulAt: row.lastSuccessfulAt,
                todayTokens: row.todayTokens,
                todayCostUSD: row.todayCostUSD
            )
        }

        let additionalUsageRows = (try? container.decodeIfPresent([LenientUsageRow].self, forKey: .additionalUsageRows)) ?? nil

        try self.init(
            quotaRows: quotaRows,
            usageRows: usageRows,
            today: today,
            additionalUsageRows: additionalUsageRows?.compactMap(\.row)
        )
    }

    private static func validate(_ value: WidgetProjection, referenceDate: Date?) throws {
        guard value.schemaVersion == schemaVersion,
              value.quotaRows.map(\.provider) == [.claude, .codex],
              value.usageRows.map(\.provider) == usageRowProviders else {
            throw WidgetProjectionError.invalidProviderOrder
        }

        for row in value.quotaRows {
            guard row.provider == .claude || row.provider == .codex,
                  row.headline.map({
                      $0.id.provider == row.provider
                          && $0.remainingPercent.isFinite
                          && (0...100).contains($0.remainingPercent)
                  }) ?? true,
                  row.headline == nil || row.lastSuccessfulAt != nil,
                  row.fable.map({ $0.isValid(for: row.provider, lastSuccessfulAt: row.lastSuccessfulAt) }) ?? true,
                  row.staleReason.map({
                      $0.isValid(for: row.provider, stream: row.stream, lastSuccessfulAt: row.lastSuccessfulAt, headline: row.headline)
                  }) ?? true else {
                throw WidgetProjectionError.invalidQuotaRow
            }
            try validateTimestamp(row.lastSuccessfulAt, referenceDate)
            if let reset = row.headline?.resetsAt, !reset.timeIntervalSinceReferenceDate.isFinite {
                throw WidgetProjectionError.invalidQuotaRow
            }
        }

        var tokens: UInt64 = 0
        var cost = Decimal.zero
        var contributors = 0
        for row in value.usageRows {
            try validateUsageRow(row, referenceDate: referenceDate)
            if let rowTokens = row.todayTokens, let rowCost = row.todayCostUSD {
                let (next, overflow) = tokens.addingReportingOverflow(rowTokens)
                guard !overflow else {
                    throw WidgetProjectionError.invalidTodaySummary
                }
                tokens = next
                cost = try decimalAdd(cost, rowCost)
                contributors += 1
            }
        }

        let expected: WidgetTodaySummary.Completeness = contributors == 0
            ? .unavailable
            : (contributors == 3 ? .complete : .partial)
        guard value.today.completeness == expected else {
            throw WidgetProjectionError.invalidTodaySummary
        }
        guard (contributors == 0 && value.today.totalTokens == nil && value.today.estimatedCostUSD == nil)
            || (contributors > 0
                && value.today.totalTokens == tokens
                && value.today.estimatedCostUSD == cost) else {
            throw WidgetProjectionError.invalidTodaySummary
        }
    }

    private static func validateUsageRow(_ row: WidgetUsageRow, referenceDate: Date?) throws {
        try validateTimestamp(row.lastSuccessfulAt, referenceDate)
        guard (row.todayTokens == nil) == (row.todayCostUSD == nil),
              row.utcOffsetSeconds.map({ (-50_400...50_400).contains($0) }) ?? true else {
            throw WidgetProjectionError.invalidUsageRow
        }
        if let day = row.localDayKey {
            try validateDay(day)
        }
        if let cost = row.todayCostUSD {
            guard row.localDayKey != nil,
                  row.utcOffsetSeconds != nil,
                  row.lastSuccessfulAt != nil,
                  !cost.isNaN,
                  cost >= .zero else {
                throw WidgetProjectionError.invalidUsageRow
            }
        }
    }

    private static func validateTimestamp(_ value: Date?, _ reference: Date?) throws {
        guard let value else { return }
        guard value.timeIntervalSinceReferenceDate.isFinite,
              reference.map({ value <= $0 }) ?? true else {
            throw WidgetProjectionError.invalidTimestamp
        }
    }

    private static func validateDay(_ value: String) throws {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        guard let date = formatter.date(from: value), formatter.string(from: date) == value else {
            throw WidgetProjectionError.invalidDay
        }
    }

    private static func decimalAdd(_ lhs: Decimal, _ rhs: Decimal) throws -> Decimal {
        var left = lhs
        var right = rhs
        var result = Decimal()
        guard NSDecimalAdd(&result, &left, &right, .plain) == .noError,
              !result.isNaN,
              result >= .zero else {
            throw WidgetProjectionError.invalidTodaySummary
        }
        return result
    }
}
