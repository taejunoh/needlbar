import Testing
@testable import NeedlbarApp

@Suite("MenuBarOverflowPolicyTests")
struct MenuBarOverflowPolicyTests {
    private let items = ["a", "b", "c", "d", "e", "ai"]

    private func shown(_ items: [String], count: Int, kept: String = "ai") -> [String] {
        MenuBarOverflowPolicy.shown(items, count: count) { $0 == kept }
    }

    @Test func aKeptItemSixthOfSixTakesTheLastShownPlace() {
        #expect(shown(items, count: 3) == ["a", "b", "ai"])
        #expect(shown(items, count: 2) == ["a", "ai"])
        #expect(shown(items, count: 1) == ["ai"])
    }

    @Test func aKeptItemWithinTheCountKeepsThePlainPrefixUntilOnePlaceIsLeft() {
        let second = ["a", "ai", "c", "d", "e", "f"]
        #expect(shown(second, count: 3) == ["a", "ai", "c"])
        #expect(shown(second, count: 2) == ["a", "ai"])
        // With one place left the kept item still takes it.
        #expect(shown(second, count: 1) == ["ai"])
    }

    @Test func nothingKeptGivesThePlainPrefix() {
        #expect(shown(["a", "b", "c", "d"], count: 3) == ["a", "b", "c"])
        #expect(shown(items, count: 3, kept: "none") == ["a", "b", "c"])
    }

    @Test func aCountOfZeroOrLessShowsNothing() {
        #expect(shown(items, count: 0) == [])
        #expect(shown(items, count: -1) == [])
    }

    @Test func aCountPastTheEndShowsEverything() {
        #expect(shown(items, count: 9) == items)
        #expect(shown([], count: 3) == [])
    }

    @Test func theResultIsAlwaysASubsequenceInConfiguredOrder() {
        for count in -1...8 {
            for keptIndex in items.indices {
                let result = MenuBarOverflowPolicy.shown(items, count: count) { $0 == items[keptIndex] }
                var cursor = items.startIndex
                for element in result {
                    guard let index = items[cursor...].firstIndex(of: element) else {
                        Issue.record("\(result) is not a subsequence of \(items)")
                        return
                    }
                    cursor = items.index(after: index)
                }
                #expect(result.count <= max(0, count))
            }
        }
    }
}
