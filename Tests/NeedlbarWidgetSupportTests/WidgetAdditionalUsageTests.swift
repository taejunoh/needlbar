import Foundation
import Testing
@testable import NeedlbarWidgetSupport

// The optional `additionalUsageRows` key, which carries Gemini beside the frozen three rows.
@Suite
struct WidgetAdditionalUsageTests {
    // 2027-01-15T08:00:00Z
    private static let now = Date(timeIntervalSince1970: 1_800_000_000)
    private static let good = row("gemini", tokens: "700")

    private static func row(
        _ provider: String, tokens: String, cost: String = "2", at: String = "2027-01-15T08:00:00Z",
        day: String = "2027-01-15"
    ) -> String {
        #"{"provider":"\#(provider)","stream":"fresh","localDayKey":"\#(day)","utcOffsetSeconds":0,"lastSuccessfulAt":"\#(at)","todayTokens":\#(tokens),"todayCostUSD":\#(cost)}"#
    }

    private static func file(additional: String?) -> Data {
        let usage = ["claude", "codex", "cursor"].map { row($0, tokens: "10", cost: "1") }.joined(separator: ",")
        let key = additional.map { #","additionalUsageRows":"# + $0 } ?? ""
        return Data((#"{"schemaVersion":1,"quotaRows":[{"provider":"claude","stream":"unavailable"},{"provider":"codex","stream":"unavailable"}],"usageRows":["#
            + usage + #"],"today":{"completeness":"complete","totalTokens":30,"estimatedCostUSD":3}"# + key + "}").utf8)
    }

    @Test func aGeminiRowIsReadAndWrittenBack() throws {
        let projection = try WidgetProjection.decode(Self.file(additional: "[\(Self.good)]"), referenceDate: Self.now)
        #expect(projection.additionalUsageRows?.map(\.provider) == [.gemini])
        #expect(projection.additionalUsageRows?.first?.todayTokens == 700)
        let again = try WidgetProjection.decode(WidgetProjection.encode(projection), referenceDate: Self.now)
        #expect(again == projection)
    }

    @Test func anAdditionalRowThatCannotBeUsedIsLeftOutAndNothingElseIs() throws {
        let base = try WidgetProjection.decode(Self.file(additional: nil), referenceDate: Self.now)
        for value in [
            "null", "[]", "7", #""text""#, "{}", "[null]", "[{}]",
            "[\(Self.row("later", tokens: "1"))]",
            // One of the frozen three may not be counted twice.
            "[\(Self.row("claude", tokens: "1"))]",
            "[\(Self.row("gemini", tokens: "-1"))]",
            "[\(Self.row("gemini", tokens: "null"))]",
            "[\(Self.row("gemini", tokens: "1", cost: "-1"))]",
            "[\(Self.row("gemini", tokens: "1", at: "2027-01-15T08:00:01Z"))]",
            "[\(Self.row("gemini", tokens: "1", day: "2027-02-30"))]",
        ] {
            let projection = try WidgetProjection.decode(Self.file(additional: value), referenceDate: Self.now)
            #expect(projection == base, "\(value)")
        }
        // A later provider or a second Gemini row does not cost the good one.
        for value in ["[\(Self.row("later", tokens: "1")),\(Self.good)]", "[\(Self.good),\(Self.good)]"] {
            let projection = try WidgetProjection.decode(Self.file(additional: value), referenceDate: Self.now)
            #expect(projection.additionalUsageRows?.map(\.todayTokens) == [700], "\(value)")
        }
    }

    @Test func geminiNeverTakesAQuotaRowOrOneOfTheThreeUsageRows() {
        #expect(throws: WidgetProjectionError.invalidQuotaRow) {
            try WidgetQuotaRow(provider: .gemini, stream: .unavailable, lastSuccessfulAt: nil, headline: nil)
        }
        let four = String(decoding: Self.file(additional: nil), as: UTF8.self)
            .replacingOccurrences(of: #"],"today""#, with: ",\(Self.good)],\"today\"")
        #expect(throws: WidgetProjectionError.invalidProviderOrder) {
            try WidgetProjection.decode(Data(four.utf8), referenceDate: Self.now)
        }
    }

    @Test func theTodayTotalIncludesGeminiWhileItsDayIsCurrent() throws {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: Self.now)
        let offset = TimeZone.current.secondsFromGMT(for: Self.now)
        func local(_ data: Data) -> Data {
            Data(String(decoding: data, as: UTF8.self)
                .replacingOccurrences(of: #""localDayKey":"2027-01-15","utcOffsetSeconds":0"#,
                                      with: "\"localDayKey\":\"\(today)\",\"utcOffsetSeconds\":\(offset)").utf8)
        }
        let with = try WidgetProjection.decode(local(Self.file(additional: "[\(Self.good)]")), referenceDate: Self.now)
        #expect(WidgetPresentation.todayFooter(with, now: Self.now)
            == WidgetTodayFooter(tokens: "Today 730 tokens", cost: "$5.00"))

        let old = Self.row("gemini", tokens: "700", day: "2027-01-12")
        let yesterday = try WidgetProjection.decode(local(Self.file(additional: "[\(old)]")), referenceDate: Self.now)
        #expect(yesterday.additionalUsageRows?.count == 1)
        #expect(WidgetPresentation.todayFooter(yesterday, now: Self.now)
            == WidgetTodayFooter(tokens: "Today 30 tokens", cost: "$3.00"))
    }
}
