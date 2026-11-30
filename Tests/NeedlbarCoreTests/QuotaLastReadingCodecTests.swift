import Foundation
import Testing
@testable import NeedlbarCore

// The saved last quota readings (spec 2026-11-30 §3): what is kept, what is dropped,
// and that equal content gives equal bytes. Everything is synthetic.
@Suite("QuotaLastReadingCodec")
struct QuotaLastReadingCodecTests {
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { checkedAt.addingTimeInterval(3_600) }
    private var reset: Date { checkedAt.addingTimeInterval(7_200) }

    private func claude() throws -> QuotaLastReading {
        QuotaLastReading(
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: reset),
                try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20.5, resetsAt: nil),
                try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: reset),
            ]),
            lastSuccessfulAt: checkedAt
        )
    }

    private func codex(title: String = "Primary") throws -> QuotaLastReading {
        QuotaLastReading(
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "codex.primary", title: title, usedPercent: 10, resetsAt: reset),
                try QuotaWindow(id: "codex.secondary", title: "Secondary", usedPercent: 0, resetsAt: nil),
            ]),
            lastSuccessfulAt: checkedAt.addingTimeInterval(60)
        )
    }

    private func decode(_ json: String) -> [ProviderID: QuotaLastReading] {
        QuotaLastReadingCodec.decode(Data(json.utf8), now: now)
    }

    @Test func theTitleTableNamesTheWindowsTheParsersAssign() {
        #expect(QuotaWindowTitles.title(for: "claude.session", provider: .claude) == "Session")
        #expect(QuotaWindowTitles.title(for: "claude.weekly", provider: .claude) == "Weekly")
        #expect(QuotaWindowTitles.title(for: "claude.fable.weekly", provider: .claude) == "Fable weekly")
        #expect(QuotaWindowTitles.title(for: "codex.primary", provider: .codex) == "Primary")
        #expect(QuotaWindowTitles.title(for: "codex.secondary", provider: .codex) == "Secondary")
        #expect(QuotaWindowTitles.title(for: "codex.primary", provider: .claude) == nil)
        #expect(QuotaWindowTitles.title(for: "claude.legacy", provider: .claude) == nil)
        #expect(QuotaWindowTitles.title(for: "codex.primary", provider: .cursor) == nil)
    }

    @Test func aReadingRoundTripsForEachProvider() throws {
        let readings: [ProviderID: QuotaLastReading] = [.claude: try claude(), .codex: try codex()]
        let bytes = try #require(QuotaLastReadingCodec.encode(readings))
        #expect(QuotaLastReadingCodec.decode(bytes, now: now) == readings)
    }

    @Test func theBytesAreTheDocumentedFormatWithSortedKeysAndNoTitle() throws {
        let bytes = try #require(QuotaLastReadingCodec.encode([.codex: try codex(title: "Provider text")]))
        #expect(String(decoding: bytes, as: UTF8.self) == #"{"providers":{"codex":{"lastSuccessfulAt":1800000060,"windows":[{"id":"codex.primary","resetsAt":1800007200,"usedPercent":10},{"id":"codex.secondary","usedPercent":0}]}},"schemaVersion":1}"#)
        // The provider's own title is not kept: the restored window takes the table's.
        #expect(QuotaLastReadingCodec.decode(bytes, now: now)[.codex]?.quota.windows.map(\.title) == ["Primary", "Secondary"])
    }

    @Test func equalContentGivesEqualBytesWhateverTheInsertionOrder() throws {
        var first: [ProviderID: QuotaLastReading] = [:]
        first[.claude] = try claude()
        first[.codex] = try codex()
        var second: [ProviderID: QuotaLastReading] = [:]
        second[.codex] = try codex()
        second[.claude] = try claude()
        #expect(QuotaLastReadingCodec.encode(first) == QuotaLastReadingCodec.encode(second))
    }

    @Test func aRestoredTimeEncodesToTheSameBytesAgain() throws {
        // A time with a fraction can move by less than a microsecond on the way
        // through seconds since 1970; after that it is stable, so the first write
        // after a launch carries the bytes already on disk.
        let fractional = Date(timeIntervalSinceReferenceDate: 786_000_000.123_456_789)
        let reading = QuotaLastReading(quota: try claude().quota, lastSuccessfulAt: fractional)
        let bytes = try #require(QuotaLastReadingCodec.encode([.claude: reading]))
        let restored = try #require(QuotaLastReadingCodec.decode(bytes, now: fractional.addingTimeInterval(60))[.claude])
        #expect(abs(restored.lastSuccessfulAt.timeIntervalSince(fractional)) < 0.000_001)
        #expect(QuotaLastReadingCodec.encode([.claude: restored]) == bytes)
    }

    @Test func nothingToSaveGivesNoBytes() throws {
        #expect(QuotaLastReadingCodec.encode([:]) == nil)
        let unknownOnly = QuotaLastReading(
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "claude.legacy", title: "Legacy", usedPercent: 10, resetsAt: nil),
            ]),
            lastSuccessfulAt: checkedAt
        )
        #expect(QuotaLastReadingCodec.encode([.claude: unknownOnly]) == nil)
        let cursor = QuotaLastReading(
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: nil),
            ]),
            lastSuccessfulAt: checkedAt
        )
        #expect(QuotaLastReadingCodec.encode([.cursor: cursor]) == nil)
        let undated = QuotaLastReading(quota: try claude().quota, lastSuccessfulAt: Date(timeIntervalSince1970: .nan))
        #expect(QuotaLastReadingCodec.encode([.claude: undated]) == nil)
    }

    @Test func encodingDropsWindowsItWouldNotRestore() throws {
        let reading = QuotaLastReading(
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: Date(timeIntervalSince1970: .infinity)),
                try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: nil),
                try QuotaWindow(id: "claude.legacy", title: "Legacy", usedPercent: 10, resetsAt: nil),
                try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: nil),
                try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 60, resetsAt: nil),
            ]),
            lastSuccessfulAt: checkedAt
        )
        let bytes = try #require(QuotaLastReadingCodec.encode([.claude: reading]))
        #expect(QuotaLastReadingCodec.decode(bytes, now: now)[.claude]?.quota.windows.map(\.id) == ["claude.weekly"])
    }

    @Test(arguments: [
        "",
        "{broken",
        "[]",
        #"{"schemaVersion":2,"providers":{"claude":{"lastSuccessfulAt":1800000000,"windows":[{"id":"claude.session","usedPercent":36}]}}}"#,
        #"{"providers":{"claude":{"lastSuccessfulAt":1800000000,"windows":[{"id":"claude.session","usedPercent":36}]}}}"#,
        #"{"schemaVersion":1,"providers":{"claude":{"windows":[{"id":"claude.session","usedPercent":36}]}}}"#,
        #"{"schemaVersion":1,"providers":{"claude":{"lastSuccessfulAt":"2027-01-15T08:00:00Z","windows":[{"id":"claude.session","usedPercent":36}]}}}"#,
        #"{"schemaVersion":1,"providers":{"claude":{"lastSuccessfulAt":1800000000,"windows":[{"id":"claude.session","usedPercent":1e999}]}}}"#,
    ])
    func anUndecodableOrOtherVersionDocumentGivesNothing(json: String) {
        #expect(decode(json).isEmpty)
    }

    @Test func bytesPastTheCapGiveNothing() throws {
        let valid = try #require(QuotaLastReadingCodec.encode([.claude: try claude()]))
        let padded = valid + Data(repeating: 0x20, count: QuotaLastReadingCodec.maximumBytes + 1 - valid.count)
        #expect(padded.count == QuotaLastReadingCodec.maximumBytes + 1)
        #expect(QuotaLastReadingCodec.decode(padded, now: now).isEmpty)
        // One byte less is still read: trailing spaces are valid JSON.
        let expected: [ProviderID: QuotaLastReading] = [.claude: try claude()]
        #expect(QuotaLastReadingCodec.decode(padded.dropLast(), now: now) == expected)
    }

    @Test func anUnknownProviderKeyIsSkippedAndTheOthersAreKept() {
        let readings = decode(#"{"schemaVersion":1,"providers":{"gemini":{"lastSuccessfulAt":1800000000,"windows":[{"id":"gemini.daily","usedPercent":5}]},"codex":{"lastSuccessfulAt":1800000000,"windows":[{"id":"codex.primary","usedPercent":10}]}}}"#)
        #expect(Array(readings.keys) == [.codex])
    }

    @Test func invalidWindowsAreDroppedAndTheRestKept() {
        let readings = decode(#"""
        {"schemaVersion":1,"providers":{"claude":{"lastSuccessfulAt":1800000000,"windows":[
          {"id":"claude.unknown","usedPercent":10},
          {"id":"codex.primary","usedPercent":10},
          {"id":"claude.session","usedPercent":100.5},
          {"id":"claude.weekly","usedPercent":-1},
          {"id":"claude.fable.weekly","usedPercent":50,"resetsAt":1800007200}
        ]}}}
        """#)
        #expect(readings[.claude]?.quota.windows.map(\.id) == ["claude.fable.weekly"])
        #expect(readings[.claude]?.quota.windows.first?.resetsAt == reset)
        #expect(readings[.claude]?.lastSuccessfulAt == checkedAt)
    }

    @Test func aDuplicatedWindowIDDropsEveryCopy() {
        let readings = decode(#"""
        {"schemaVersion":1,"providers":{"claude":{"lastSuccessfulAt":1800000000,"windows":[
          {"id":"claude.session","usedPercent":10},
          {"id":"claude.session","usedPercent":20},
          {"id":"claude.weekly","usedPercent":30}
        ]}}}
        """#)
        #expect(readings[.claude]?.quota.windows.map(\.id) == ["claude.weekly"])
    }

    @Test func aProviderWithNoValidWindowOrAFutureTimeIsDropped() {
        // `now` is 1800003600.
        let readings = decode(#"""
        {"schemaVersion":1,"providers":{
          "claude":{"lastSuccessfulAt":1800003601,"windows":[{"id":"claude.session","usedPercent":10}]},
          "codex":{"lastSuccessfulAt":1800000000,"windows":[{"id":"codex.tertiary","usedPercent":10}]},
          "cursor":{"lastSuccessfulAt":1800000000,"windows":[{"id":"codex.primary","usedPercent":10}]}
        }}
        """#)
        #expect(readings.isEmpty)
        let atNow = decode(#"{"schemaVersion":1,"providers":{"claude":{"lastSuccessfulAt":1800003600,"windows":[{"id":"claude.session","usedPercent":10}]}}}"#)
        #expect(atNow[.claude]?.lastSuccessfulAt == now)
    }
}
