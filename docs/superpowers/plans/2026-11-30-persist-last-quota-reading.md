# Keep the last quota reading across relaunches — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** After Needlbar quits and starts again, the app rows and the Overview widget keep each provider's last successful quota reading, shown as last known with its original time, until a new reading arrives, as approved in `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md`.

**Architecture:** `NeedlbarCore` gains three small pieces in `Sources/NeedlbarCore/State`: a codec for the saved readings together with the fixed window-title table, a file store for `~/Library/Application Support/Needlbar/quota-last-readings-v1.json`, and a `QuotaLastReadingPersister` actor that watches `ProviderSnapshotStore.updates()` and writes when the bytes change. `ProviderSnapshotStore` gains `restoreQuota`, which puts a saved reading back with its original time and the `.stale` status. The app adds one lifecycle step, `restoreProductionQuota`, ahead of everything that observes the store, and starts and stops the persister with the widget publisher. No reader of the store changes: the popover, dashboard, Settings, menu bar, snapshot export, alerts, Claude schedule and widget mapper already handle a stale value that has a time, and Task 6 pins that with tests.

**Tech Stack:** Swift 6 (CI: Xcode 16.2 with Swift 6.0), Swift Testing (`@Test`, `#expect`), Foundation `JSONEncoder` and `JSONDecoder`, the existing `POSIXSnapshotFileWriter`. No Rust, widget-extension or schema change.

## Global Constraints

Authoritative spec: `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md` (commit `17322cd`). Its decisions are final. Approval of this plan authorizes implementation on a branch only; merge, installation, tag and release each still need the user's separate request.

- **Swift 6.0 on CI.** The local toolchain is newer and more lenient. Use the code as written: every multi-statement `switch` uses explicit `return`, and no argument list ends with a comma.
- **Environment.** Run every command from the repository root after `export PATH="$HOME/.cargo/bin:$PATH" MACOSX_DEPLOYMENT_TARGET=14.0`.
- **Narrow tests.** Use `make swift-test SWIFT_TEST_FILTER=<name>`; bare `swift test` does not link, because the tests need the bridge built with its test feature. Each run rebuilds that bridge and cleans the Swift build, so it takes about five minutes: give it a timeout of at least ten and do not interrupt it. A filter with `|` is passed as `SWIFT_TEST_FILTER='"A|B"'`. Filters match type and function names, not `@Suite` display names.
- **Full gate.** `make test` at the end (Task 8). It needs `rg` on `PATH`; on the maintainer's Mac `$HOME/.cargo/bin` provides it. Never type a bare `rg` in an interactive shell: in the maintainer's zsh profile `rg` is a function that starts Claude Code. This plan's own searches use `/usr/bin/grep`.
- **Layers (AGENTS.md).** State, the file and the writer live in `NeedlbarCore`; launch wiring lives in the app target; nothing here touches Rust, the bridge or the widget extension.
- **No credential reads.** Never read `~/.claude/.credentials.json`, `~/.claude.json`, `auth.json`, Keychain items or cookies. Never read or print the real `~/Library/Application Support/Needlbar/quota-last-readings-v1.json`; every test uses a temporary directory or a fake writer.
- **Never run** `claude`, `codex`, `make package`, `make smoke`, or any built Needlbar app. Never install, push, merge, tag or release.
- **README contract.** New `README.md` text contains no version string such as `0.3.15`; `scripts/tests/notarize-app-tests.sh` aborts with `historical fixture: … text remains` otherwise. Say "prepared and not yet released".
- **STATUS contract.** New `docs/STATUS.md` text repeats no run ID, asset ID, commit hash, `releases/tag/` or `report 0.3.`; the decoys in `scripts/tests/notarize-app-tests.sh` rewrite the first occurrence.
- **Widget search guard.** `scripts/tests/widget-extension-search-guard-tests.sh` and `scripts/tests/widget-extension-tests.sh` reject `NeedlbarCore`, `CNeedlbar`, `Rust`, `Keychain` and `URLSession` in widget sources, comments included. This plan adds nothing under `WidgetExtension/` or `Sources/NeedlbarWidgetSupport/`; keep it that way.
- **File, exactly as the spec:** `~/Library/Application Support/Needlbar/quota-last-readings-v1.json`; folder mode 0700, file mode 0600; written atomically with `POSIXSnapshotFileWriter`; capped at 16 KiB; `{"schemaVersion":1,"providers":{"<providerID>":{"lastSuccessfulAt":<seconds since 1970>,"windows":[{"id":<string>,"usedPercent":<number>,"resetsAt":<seconds since 1970, optional>}]}}}` with sorted keys.
- **Commits.** Stage only the files each commit step lists. Never `git add -A` or `git add .`: untracked local notes such as `.superpowers/` stay out. Every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Line numbers** are from `17322cd`, the commit each task chain starts from. Every quoted "replace" text occurs exactly once in its file at that point.

---

## Decisions Settled From The Code

1. **A saved time is not always exact, and that is fine.** The spec says a time "round-trips exactly" through seconds since 1970. Measured while writing this plan: about half of sub-second `Date` values come back up to 0.12 microseconds away, because `Date` stores seconds since 2001. After that first trip the value is stable, so the first write after a launch carries the bytes already on disk, and nothing compares a restored time for equality (alerts never observe a stale value). The format stays as the spec has it. `aRestoredTimeEncodesToTheSameBytesAgain` (Task 1) pins the real behaviour, and the STATUS entry (Task 7) records it.
2. **A duplicated window ID drops every copy**, on save and on load. Two windows with one ID cannot be told apart; the Rust parser and the alert service already follow that rule.
3. **Saving applies the same window rules as loading.** A window that would not be restored (unknown ID, non-finite reset) is not written, so the file never holds an ID the table does not name.
4. **`updatedAt` never moves back.** `restoreQuota` sets it to the reading's time, as the spec says, unless usage already moved it later; then it keeps the later time. In production the restore runs first, so the spec's case is the only one that occurs.
5. **A durability warning counts as written.** `POSIXSnapshotFileWriter` returns `.committedWithDurabilityWarning` when the bytes are in place and only the folder sync was not confirmed. The widget publisher accepts that result and so does this file.
6. **The launch wiring is one small app type.** `QuotaLastReadingPersistence.make(for:)` returns `nil` for an acceptance launch, which makes "the acceptance launch builds neither" a tested fact instead of a reading of `AppDelegate`.
7. **The schedule tests work on `ClaudeUsageProbeSchedule`, in a new file.** The coordinator harness is private to `ClaudeUsageProbeCoordinatorTests.swift`, and a separate change that removes the timed 15-minute run edits that file. The new assertions use only `request`, `recordStart` and `dueTrigger`, whose signatures and results are the same with and without that change.
8. **Conflicts with the separate change** (timed Claude runs and the Claude logo removed) are textual and limited to `README.md`, `docs/HANDOFF.md` and `docs/STATUS.md`. Keep both texts, newest date first in STATUS.
9. **Verified while writing this plan.** Every task was applied in order to a scratch clone of `17322cd` and run there with the test bridge on Swift 6.4.2 (not CI's 6.0): each task's filter passed with the counts given in its steps, the whole Swift suite passed, the three suites named in Task 5 passed in the acceptance build, and `bash scripts/tests/notarize-app-tests.sh` passed with Task 7's documents. Removing the stale marker, the "touched" guard and the empty-write guard made the tests of Tasks 1, 3, 4, 5 and 6 fail, so they do test the behaviour. `make test` as a whole and `make swift-test` were not run; Task 8 does that.

---

## File Structure

| File | Role | Change |
|---|---|---|
| `Sources/NeedlbarCore/State/QuotaLastReading.swift` | `QuotaLastReading`, the window-title table, the codec with every keep and drop rule | New (Task 1) |
| `Sources/NeedlbarCore/State/QuotaLastReadingFileStore.swift` | Where the file is, bounded read, atomic private write | New (Task 2) |
| `Sources/NeedlbarCore/State/ProviderSnapshotStore.swift` | `restoreQuota(_:for:lastSuccessfulAt:)` | Modified (Task 3) |
| `Sources/NeedlbarCore/State/QuotaLastReadingPersister.swift` | Actor that saves when the readings change | New (Task 4) |
| `Sources/Needlbar/App/QuotaLastReadingPersistence.swift` | File and persister for a production launch only; `restore(into:)` | New (Task 5) |
| `Sources/Needlbar/App/AppDelegate.swift` | New first lifecycle step; persister starts and stops with the publisher | Modified (Task 5) |
| `Tests/NeedlbarCoreTests/QuotaLastReadingCodecTests.swift` | Format, round trip, drop rules, cap | New (Task 1) |
| `Tests/NeedlbarCoreTests/QuotaLastReadingFileStoreTests.swift` | File behaviour in a temporary folder | New (Task 2) |
| `Tests/NeedlbarCoreTests/ProviderSnapshotStoreRestoreTests.swift` | `restoreQuota` | New (Task 3) |
| `Tests/NeedlbarCoreTests/QuotaLastReadingPersisterTests.swift` | When the persister writes | New (Task 4) |
| `Tests/NeedlbarTests/QuotaLastReadingPersistenceTests.swift` | Save in one launch, restore in the next | New (Task 5) |
| `Tests/NeedlbarTests/AppDelegateLifecycleTests.swift` | Lifecycle order with the new first step | Modified (Task 5) |
| `Tests/NeedlbarTests/AcceptanceFixtureTests.swift` | The acceptance launch has no saved readings | Modified (Task 5) |
| `Tests/NeedlbarCoreTests/RestoredQuotaReadingConsumerTests.swift` | Selector, headline, export, widget, schedule | New (Task 6) |
| `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift` | Popover, Settings, dashboard, menu bar | New (Task 6) |
| `Tests/NeedlbarTests/QuotaNotificationServiceTests.swift` | A restored reading never alerts | Modified (Task 6) |
| `README.md`, `docs/privacy.md`, `docs/providers/claude.md`, `docs/providers/codex.md`, `docs/HANDOFF.md`, `docs/STATUS.md`, `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md`, `docs/superpowers/specs/2026-11-20-claude-plan-usage-unavailable-design.md` | Records | Modified (Task 7) |

Every task ends with a commit, and every commit leaves the tree building and its own tests passing. Tasks 1 to 4 touch only `NeedlbarCore` (Task 2 needs Task 1; Task 4 needs Tasks 1 to 3). Task 5 needs Tasks 1 to 4. Task 6 needs only Task 3 and changes no production code.

---

### Task 1: The saved format, the title table and every keep and drop rule

**Files:**
- Create: `Sources/NeedlbarCore/State/QuotaLastReading.swift`
- Test: `Tests/NeedlbarCoreTests/QuotaLastReadingCodecTests.swift`

**Interfaces:**
- Consumes: `QuotaSnapshot`, `QuotaWindow` (`Sources/NeedlbarCore/Models/QuotaSnapshot.swift:3-55`), `ProviderID` (`Sources/NeedlbarCore/Models/ProviderID.swift`).
- Produces:
  - `public struct QuotaLastReading: Sendable, Equatable { public let quota: QuotaSnapshot; public let lastSuccessfulAt: Date; public init(quota: QuotaSnapshot, lastSuccessfulAt: Date) }`
  - `public enum QuotaWindowTitles { public static func title(for windowID: String, provider: ProviderID) -> String? }`
  - `public enum QuotaLastReadingCodec { public static let schemaVersion = 1; public static let maximumBytes = 16 * 1024; public static func encode(_ readings: [ProviderID: QuotaLastReading]) -> Data?; public static func decode(_ bytes: Data, now: Date) -> [ProviderID: QuotaLastReading] }`

The titles are the ones the parsers assign: `crates/needlbar-quota/src/providers/claude_usage_report.rs:202-204` ("Session", "Weekly", "Fable weekly") and `crates/needlbar-quota/src/providers/codex.rs:258-261` ("Primary", "Secondary").

- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarCoreTests/QuotaLastReadingCodecTests.swift`:

```swift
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
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER=QuotaLastReadingCodecTests > "${TMPDIR:-/tmp}/needlbar-t1.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-t1.log" | head -n 5
```

Expected: `exit 2` and compile errors such as `error: cannot find 'QuotaLastReadingCodec' in scope`.

- [ ] **Step 3: Write the implementation**

Create `Sources/NeedlbarCore/State/QuotaLastReading.swift`:

```swift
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
```

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 13 tests in 1 suite passed`.

- [ ] **Step 5: Commit**

```bash
git add Sources/NeedlbarCore/State/QuotaLastReading.swift Tests/NeedlbarCoreTests/QuotaLastReadingCodecTests.swift
git commit -m "feat(quota): the saved format for a provider's last quota reading" \
  -m "A codec for the last successful reading of each provider: seconds since 1970, sorted keys, 16 KiB cap, no titles. Loading and saving apply the same window rules and neither throws. Titles come back from a fixed table of the names the parsers assign." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: The private file

**Files:**
- Create: `Sources/NeedlbarCore/State/QuotaLastReadingFileStore.swift`
- Test: `Tests/NeedlbarCoreTests/QuotaLastReadingFileStoreTests.swift`

**Interfaces:**
- Consumes: `QuotaLastReadingCodec` (Task 1); `SnapshotFileWriter`, `POSIXSnapshotFileWriter`, `AtomicWriteResult`, `SnapshotFileWriteError` (`Sources/NeedlbarCore/Export/SnapshotFileWriter.swift:4-17,35`). The folder set-up copies `QuotaAlertLedgerStore.init` (`Sources/NeedlbarCore/Notifications/QuotaAlertLedgerStore.swift:19-33`).
- Produces:
  - `public struct QuotaLastReadingFileStore: Sendable`
  - `public static let fileName = "quota-last-readings-v1.json"`
  - `public init(fileManager: FileManager = .default, writer: any SnapshotFileWriter = POSIXSnapshotFileWriter())` (the real location; creates the folder with mode 0700)
  - `init(url: URL, writer: any SnapshotFileWriter)` (internal, for tests)
  - `public func load(now: Date) -> [ProviderID: QuotaLastReading]`
  - `public func write(_ bytes: Data) -> Bool`

- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarCoreTests/QuotaLastReadingFileStoreTests.swift`:

```swift
import Darwin
import Foundation
import Testing
@testable import NeedlbarCore

// The file behind the saved last quota readings (spec 2026-11-30 §3). Every test
// uses its own temporary directory; none touches Application Support.
@Suite("QuotaLastReadingFileStore")
struct QuotaLastReadingFileStoreTests {
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { checkedAt.addingTimeInterval(3_600) }

    private func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("needlbar-last-reading-tests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func readings() throws -> [ProviderID: QuotaLastReading] {
        [
            .claude: QuotaLastReading(
                quota: QuotaSnapshot(windows: [
                    try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: checkedAt.addingTimeInterval(7_200)),
                    try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: nil),
                ]),
                lastSuccessfulAt: checkedAt
            ),
        ]
    }

    @Test func theFileNameIsTheOneInTheSpec() {
        #expect(QuotaLastReadingFileStore.fileName == "quota-last-readings-v1.json")
        #expect(QuotaLastReadingCodec.maximumBytes == 16 * 1024)
    }

    @Test func aMissingFileLoadsAsNothing() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = QuotaLastReadingFileStore(
            url: directory.appendingPathComponent(QuotaLastReadingFileStore.fileName), writer: POSIXSnapshotFileWriter())
        #expect(store.load(now: now).isEmpty)
    }

    @Test func writtenReadingsLoadAgainFromAPrivateFile() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(QuotaLastReadingFileStore.fileName)
        let store = QuotaLastReadingFileStore(url: url, writer: POSIXSnapshotFileWriter())
        let saved = try readings()
        let bytes = try #require(QuotaLastReadingCodec.encode(saved))

        #expect(store.write(bytes))
        #expect(try Data(contentsOf: url) == bytes)
        #expect(store.load(now: now) == saved)
        var metadata = stat()
        #expect(url.path.withCString { Darwin.lstat($0, &metadata) } == 0)
        #expect(Int(metadata.st_mode & 0o777) == 0o600)
        // A second store on the same file is what the next launch has.
        #expect(QuotaLastReadingFileStore(url: url, writer: POSIXSnapshotFileWriter()).load(now: now) == saved)
        // Read before the reading was taken, its time is in the future and it is dropped.
        #expect(store.load(now: checkedAt.addingTimeInterval(-1)).isEmpty)
    }

    @Test func aBrokenEmptyOrOversizedFileLoadsAsNothing() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(QuotaLastReadingFileStore.fileName)
        let store = QuotaLastReadingFileStore(url: url, writer: POSIXSnapshotFileWriter())
        let valid = try #require(QuotaLastReadingCodec.encode(try readings()))

        try Data().write(to: url)
        #expect(store.load(now: now).isEmpty)
        try Data("{broken".utf8).write(to: url)
        #expect(store.load(now: now).isEmpty)
        try (valid + Data(repeating: 0x20, count: QuotaLastReadingCodec.maximumBytes + 1 - valid.count)).write(to: url)
        #expect(store.load(now: now).isEmpty)
        try (valid + Data(repeating: 0x20, count: 4 * QuotaLastReadingCodec.maximumBytes)).write(to: url)
        #expect(store.load(now: now).isEmpty)
    }

    @Test func writeRefusesEmptyAndOversizedBytesAndLeavesTheFileAlone() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(QuotaLastReadingFileStore.fileName)
        let store = QuotaLastReadingFileStore(url: url, writer: POSIXSnapshotFileWriter())
        let valid = try #require(QuotaLastReadingCodec.encode(try readings()))
        #expect(store.write(valid))

        #expect(!store.write(Data()))
        #expect(!store.write(Data(repeating: 0x20, count: QuotaLastReadingCodec.maximumBytes + 1)))
        #expect(try Data(contentsOf: url) == valid)
    }

    @Test func aFailedWriteReportsFalseAndADurabilityWarningStillCounts() throws {
        let url = URL(fileURLWithPath: "/nonexistent-needlbar-directory/quota-last-readings-v1.json")
        let valid = try #require(QuotaLastReadingCodec.encode(try readings()))
        #expect(!QuotaLastReadingFileStore(url: url, writer: POSIXSnapshotFileWriter()).write(valid))
        #expect(!QuotaLastReadingFileStore(url: url, writer: FixedResultFileWriter(result: nil)).write(valid))
        // The bytes are in place; only the directory sync was not confirmed.
        #expect(QuotaLastReadingFileStore(url: url, writer: FixedResultFileWriter(result: .committedWithDurabilityWarning)).write(valid))
    }
}

private struct FixedResultFileWriter: SnapshotFileWriter {
    let result: AtomicWriteResult?

    func writeAtomically(_ bytes: Data, to destination: URL) throws -> AtomicWriteResult {
        guard let result else { throw SnapshotFileWriteError.writeFailed }
        return result
    }
}
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER=QuotaLastReadingFileStoreTests > "${TMPDIR:-/tmp}/needlbar-t2.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-t2.log" | head -n 5
```

Expected: `exit 2` and `error: cannot find 'QuotaLastReadingFileStore' in scope`.

- [ ] **Step 3: Write the implementation**

Create `Sources/NeedlbarCore/State/QuotaLastReadingFileStore.swift`:

```swift
import Foundation

/// The private file that keeps each provider's last successful quota reading across
/// launches. Loading never throws and writing only reports whether it happened, so
/// neither can stop a refresh or a widget update.
public struct QuotaLastReadingFileStore: Sendable {
    /// A later format uses a new name, so an older build never overwrites it.
    public static let fileName = "quota-last-readings-v1.json"

    private let url: URL
    private let writer: any SnapshotFileWriter

    public init(
        fileManager: FileManager = .default,
        writer: any SnapshotFileWriter = POSIXSnapshotFileWriter()
    ) {
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Needlbar", isDirectory: true)
        try? fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        url = directory.appendingPathComponent(Self.fileName)
        self.writer = writer
    }

    init(url: URL, writer: any SnapshotFileWriter) {
        self.url = url
        self.writer = writer
    }

    /// The saved readings that are still usable at `now`. Empty for a missing,
    /// unreadable, oversized or undecodable file.
    public func load(now: Date) -> [ProviderID: QuotaLastReading] {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return [:] }
        defer { try? handle.close() }
        guard let bytes = try? handle.read(upToCount: QuotaLastReadingCodec.maximumBytes + 1) else { return [:] }
        return QuotaLastReadingCodec.decode(bytes, now: now)
    }

    /// Replaces the file atomically with mode 0600. `false` when nothing was written.
    public func write(_ bytes: Data) -> Bool {
        guard !bytes.isEmpty, bytes.count <= QuotaLastReadingCodec.maximumBytes else { return false }
        return (try? writer.writeAtomically(bytes, to: url)) != nil
    }
}
```

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 6 tests in 1 suite passed`.

- [ ] **Step 5: Commit**

```bash
git add Sources/NeedlbarCore/State/QuotaLastReadingFileStore.swift Tests/NeedlbarCoreTests/QuotaLastReadingFileStoreTests.swift
git commit -m "feat(quota): a private file for the last quota readings" \
  -m "quota-last-readings-v1.json in Application Support/Needlbar, folder 0700 and file 0600, replaced atomically. A missing, broken or oversized file loads as nothing, and a failed write only reports false." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: `ProviderSnapshotStore.restoreQuota`

**Files:**
- Modify: `Sources/NeedlbarCore/State/ProviderSnapshotStore.swift:113-114` (a new method above `applyClaudeStatusLineQuota`)
- Test: `Tests/NeedlbarCoreTests/ProviderSnapshotStoreRestoreTests.swift`

**Interfaces:**
- Consumes: the store's private `State` and `StreamState` (`ProviderSnapshotStore.swift:27-42`), `publishUpdates()` (`:263-268`), `status(for:)` (`:302-326`), which returns `.stale(lastSuccessfulAt:)` for a `.stale` latest failure at `:312-313`.
- Produces: `public func restoreQuota(_ quota: QuotaSnapshot, for provider: ProviderID, lastSuccessfulAt: Date)` on `ProviderSnapshotStore`. After it: `snapshot(for:)` has the quota, `quotaLastSuccessfulAt == lastSuccessfulAt`, `quotaStatus == .stale(lastSuccessfulAt: lastSuccessfulAt)`; `currentQuotaAlertSample(for:).revision` is unchanged; `updates()` has yielded; `quotaAlertChangeSignals()` has not. It does nothing when the provider's quota value, last successful time or latest failure is already set.

- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarCoreTests/ProviderSnapshotStoreRestoreTests.swift`:

```swift
import Foundation
import Testing
@testable import NeedlbarCore

// `ProviderSnapshotStore.restoreQuota` (spec 2026-11-30 §4): a reading kept from an
// earlier launch comes back as last known and never replaces a live one.
@Suite("ProviderSnapshotStoreRestore", .timeLimit(.minutes(1)))
struct ProviderSnapshotStoreRestoreTests {
    private let restoredAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { restoredAt.addingTimeInterval(3_600) }

    private func quota(sessionUsed: Double) throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: sessionUsed, resetsAt: restoredAt.addingTimeInterval(7_200)),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: nil),
        ])
    }

    private func usage(total: UInt64) -> UsageSnapshot {
        let period = UsagePeriod(
            inputTokens: total, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
            totalTokens: total, estimatedCostUSD: Decimal(string: "1.00")!)
        return UsageSnapshot(
            inputTokens: total, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
            totalTokens: total, estimatedCostUSD: Decimal(string: "1.00")!,
            today: period, last7Days: period, last30Days: period)
    }

    @Test func aRestoredReadingKeepsItsTimeAndReadsAsStale() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)

        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        let claude = await store.snapshot(for: .claude)
        #expect(claude.quota == restored)
        #expect(claude.quotaLastSuccessfulAt == restoredAt)
        #expect(claude.quotaStatus == .stale(lastSuccessfulAt: restoredAt))
        #expect(claude.updatedAt == restoredAt)
        #expect(claude.claudeQuotaFailureReason == nil)
        #expect(claude.usage == nil)
        #expect(claude.usageStatus == .unavailable)
        let codex = await store.snapshot(for: .codex)
        #expect(codex.quota == nil)
        #expect(codex.quotaStatus == .unavailable)
    }

    @Test func theExportAndWidgetCapturesCarryTheRestoredReadingAsStale() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)
        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        let exported = try #require(await store.captureForExport(exportedAt: now).providers.first { $0.provider == .claude })
        #expect(exported.quota == restored)
        #expect(exported.quotaStatus == .stale(lastSuccessfulAt: restoredAt))
        #expect(exported.quotaLastSuccessfulAt == restoredAt)
        #expect(exported.everUpdated)
        #expect(exported.updatedAt == restoredAt, "not null beside a value")
        let widget = try #require(await store.captureForWidget(exportedAt: now).providers.first { $0.provider == .claude })
        #expect(widget.quota == restored)
        #expect(widget.quotaStatus == .stale(lastSuccessfulAt: restoredAt))
        #expect(widget.quotaLastSuccessfulAt == restoredAt)
        #expect(widget.claudeQuotaFailureReason == nil)
    }

    @Test func restoringMovesNoAlertRevisionAndSendsNoAlertSignal() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let signals = await store.quotaAlertChangeSignals()
        let received = SignalFlag()
        let listener = Task {
            for await _ in signals {
                received.set()
                return
            }
        }

        await store.restoreQuota(try quota(sessionUsed: 36), for: .claude, lastSuccessfulAt: restoredAt)
        // A signal would already be in the stream when the call returns; the yields
        // only give the listener time to take it. The revision below is the firm check.
        await settle(watchingFor: { received.isSet })
        #expect(!received.isSet, "a restore is not an alert change")
        let sample = await store.currentQuotaAlertSample(for: .claude)
        #expect(sample.revision == 0)
        #expect(sample.status == .stale(lastSuccessfulAt: restoredAt))
        #expect(sample.lastSuccessfulAt == restoredAt)

        // The listener was live all along: the first real reading reaches it.
        await store.applyQuota(try quota(sessionUsed: 40), for: .claude, at: now)
        await listener.value
        #expect(received.isSet)
        #expect(await store.currentQuotaAlertSample(for: .claude).revision == 1)
    }

    @Test func restoringPublishesAnUpdateToObservers() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)
        let updates = await store.updates()
        var iterator = updates.makeAsyncIterator()
        let initial = await iterator.next()
        #expect(initial?.first { $0.provider == .claude }?.quota == nil)

        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        let next = await iterator.next()
        #expect(next?.first { $0.provider == .claude }?.quota == restored)
    }

    @Test func restoreDoesNothingOnceTheQuotaStreamIsTouched() async throws {
        let live = try quota(sessionUsed: 40)
        let saved = try quota(sessionUsed: 36)

        let afterSuccess = ProviderSnapshotStore(now: { self.now })
        await afterSuccess.applyQuota(live, for: .claude, at: now)
        await afterSuccess.restoreQuota(saved, for: .claude, lastSuccessfulAt: restoredAt)
        var snapshot = await afterSuccess.snapshot(for: .claude)
        #expect(snapshot.quota == live)
        #expect(snapshot.quotaStatus == .fresh)
        #expect(snapshot.quotaLastSuccessfulAt == now)

        let afterFailure = ProviderSnapshotStore(now: { self.now })
        await afterFailure.markQuotaFailure(for: .claude, status: .requiresAuthentication, at: now)
        await afterFailure.restoreQuota(saved, for: .claude, lastSuccessfulAt: restoredAt)
        snapshot = await afterFailure.snapshot(for: .claude)
        #expect(snapshot.quota == nil)
        #expect(snapshot.quotaStatus == .requiresAuthentication)
        #expect(snapshot.quotaLastSuccessfulAt == nil)

        let afterRestore = ProviderSnapshotStore(now: { self.now })
        await afterRestore.restoreQuota(saved, for: .claude, lastSuccessfulAt: restoredAt)
        await afterRestore.restoreQuota(live, for: .claude, lastSuccessfulAt: now)
        snapshot = await afterRestore.snapshot(for: .claude)
        #expect(snapshot.quota == saved)
        #expect(snapshot.quotaLastSuccessfulAt == restoredAt)
    }

    @Test func usageAloneDoesNotBlockARestoreAndUpdatedAtDoesNotGoBack() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)
        await store.applyUsage(usage(total: 99), for: .claude, at: now)

        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        let snapshot = await store.snapshot(for: .claude)
        #expect(snapshot.quota == restored)
        #expect(snapshot.quotaStatus == .stale(lastSuccessfulAt: restoredAt))
        #expect(snapshot.usage == usage(total: 99))
        #expect(snapshot.usageStatus == .fresh)
        #expect(snapshot.updatedAt == now)
    }

    @Test func aFailureAfterRestoreKeepsTheValueAndTimeAsInSession() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let restored = try quota(sessionUsed: 36)
        await store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)

        await store.markQuotaFailure(
            for: .claude, status: .requiresAuthentication, claudeFailureReason: .planUsageUnavailable, at: now)

        let snapshot = await store.snapshot(for: .claude)
        #expect(snapshot.quota == restored)
        #expect(snapshot.quotaLastSuccessfulAt == restoredAt)
        #expect(snapshot.quotaStatus == .error(message: "Authentication is required.", lastSuccessfulAt: restoredAt))
        #expect(snapshot.claudeQuotaFailureReason == .planUsageUnavailable)
        #expect(await store.currentQuotaAlertSample(for: .claude).revision == 0)
    }

    @Test func aSuccessAfterRestoreReplacesEverything() async throws {
        let store = ProviderSnapshotStore(now: { self.now })
        let live = try quota(sessionUsed: 40)
        await store.restoreQuota(try quota(sessionUsed: 36), for: .claude, lastSuccessfulAt: restoredAt)

        await store.applyQuota(live, for: .claude, at: now)

        let snapshot = await store.snapshot(for: .claude)
        #expect(snapshot.quota == live)
        #expect(snapshot.quotaStatus == .fresh)
        #expect(snapshot.quotaLastSuccessfulAt == now)
        #expect(snapshot.updatedAt == now)
        #expect(await store.currentQuotaAlertSample(for: .claude).revision == 1)
    }
}

private final class SignalFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
}
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER=ProviderSnapshotStoreRestoreTests > "${TMPDIR:-/tmp}/needlbar-t3.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-t3.log" | head -n 5
```

Expected: `exit 2` and `error: value of type 'ProviderSnapshotStore' has no member 'restoreQuota'`.

- [ ] **Step 3: Write the implementation**

In `Sources/NeedlbarCore/State/ProviderSnapshotStore.swift`, replace

```swift
    /// Status-line observations do not change direct quota freshness, errors, alerts, widgets, or exports.
```

with

```swift
    /// Puts back a reading kept from an earlier launch (spec 2026-11-30 §4). It keeps
    /// its own time and reads as `.stale`, so every surface shows it as last known and
    /// no alert treats it as new: the revision does not move and no alert signal is
    /// sent. It does nothing once this provider's quota has a value, a time or a
    /// failure, so it can never replace a live reading.
    public func restoreQuota(_ quota: QuotaSnapshot, for provider: ProviderID, lastSuccessfulAt: Date) {
        var state = state(for: provider, timestamp: lastSuccessfulAt)
        guard state.quota.value == nil,
              state.quota.lastSuccessfulAt == nil,
              state.quota.latestFailure == nil else { return }
        state.quota.value = quota
        state.quota.lastSuccessfulAt = lastSuccessfulAt
        state.quota.latestFailure = .stale(lastSuccessfulAt: lastSuccessfulAt)
        // Usage may already have moved `updatedAt` on; it never goes back.
        state.updatedAt = state.everUpdated ? max(state.updatedAt, lastSuccessfulAt) : lastSuccessfulAt
        state.everUpdated = true
        states[provider] = state
        publishUpdates()
    }

    /// Status-line observations do not change direct quota freshness, errors, alerts, widgets, or exports.
```

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 8 tests in 1 suite passed`.

- [ ] **Step 5: Commit**

```bash
git add Sources/NeedlbarCore/State/ProviderSnapshotStore.swift Tests/NeedlbarCoreTests/ProviderSnapshotStoreRestoreTests.swift
git commit -m "feat(quota): restore a kept quota reading into the store as last known" \
  -m "restoreQuota sets the value, its original time and a stale status, publishes an update, and leaves the alert revision and signal alone. It does nothing once the provider's quota stream has a value, a time or a failure. A later failure keeps the value and a success replaces it, as in a running app." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: `QuotaLastReadingPersister`

**Files:**
- Create: `Sources/NeedlbarCore/State/QuotaLastReadingPersister.swift`
- Test: `Tests/NeedlbarCoreTests/QuotaLastReadingPersisterTests.swift`

**Interfaces:**
- Consumes: `QuotaLastReadingCodec.encode` (Task 1), `QuotaLastReadingFileStore.write` (Task 2), `ProviderSnapshotStore.updates() -> AsyncStream<[ProviderSnapshot]>` (`ProviderSnapshotStore.swift:246-257`, which yields the current state on subscribe), `ProviderSnapshot.quota` and `.quotaLastSuccessfulAt`. The observation loop copies `WidgetProjectionPublisher.start` and `stop` (`Sources/NeedlbarCore/Widget/WidgetProjectionPublisher.swift:53-71`).
- Produces:
  - `public actor QuotaLastReadingPersister`
  - `public init(file: QuotaLastReadingFileStore)`
  - `public func start(observing store: ProviderSnapshotStore)`
  - `public func stop() async`
  - `public func persist(_ snapshots: [ProviderSnapshot])`

- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarCoreTests/QuotaLastReadingPersisterTests.swift`:

```swift
import Foundation
import NeedlbarClaudeStatusLineSupport
import Testing
@testable import NeedlbarCore

// `QuotaLastReadingPersister` (spec 2026-11-30 §3, "Writes"). The writer is a fake:
// nothing here touches a file.
@Suite("QuotaLastReadingPersister", .timeLimit(.minutes(1)))
struct QuotaLastReadingPersisterTests {
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { checkedAt.addingTimeInterval(3_600) }

    private func makePersister() -> (QuotaLastReadingPersister, RecordingLastReadingWriter) {
        let writer = RecordingLastReadingWriter()
        let file = QuotaLastReadingFileStore(
            url: URL(fileURLWithPath: "/nonexistent-needlbar-directory/quota-last-readings-v1.json"), writer: writer)
        return (QuotaLastReadingPersister(file: file), writer)
    }

    private func claudeQuota(sessionUsed: Double = 36) throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: sessionUsed, resetsAt: checkedAt.addingTimeInterval(7_200)),
            try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: nil),
        ])
    }

    private func codexQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: nil),
        ])
    }

    private func usage(total: UInt64) -> UsageSnapshot {
        let period = UsagePeriod(
            inputTokens: total, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
            totalTokens: total, estimatedCostUSD: Decimal(string: "1.00")!)
        return UsageSnapshot(
            inputTokens: total, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
            totalTokens: total, estimatedCostUSD: Decimal(string: "1.00")!,
            today: period, last7Days: period, last30Days: period)
    }

    private func saved(_ bytes: Data?) -> [ProviderID: QuotaLastReading] {
        bytes.map { QuotaLastReadingCodec.decode($0, now: now) } ?? [:]
    }

    @Test func aSuccessfulQuotaUpdateIsWrittenAndAnUnchangedStateIsNotWrittenAgain() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })
        await store.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)

        await persister.persist(await store.snapshots())
        await persister.persist(await store.snapshots())

        #expect(writer.attempts == 1)
        let first: [ProviderID: QuotaLastReading] = [
            .claude: QuotaLastReading(quota: try claudeQuota(), lastSuccessfulAt: checkedAt),
        ]
        #expect(saved(writer.committed.last) == first)

        let changed = try claudeQuota(sessionUsed: 40)
        await store.applyQuota(changed, for: .claude, at: now)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 2)
        #expect(saved(writer.committed.last)[.claude] == QuotaLastReading(quota: changed, lastSuccessfulAt: now))
    }

    @Test func aFailureAUsageUpdateAndAStatusLineUpdateWriteNothing() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })
        await store.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 1)

        await store.markQuotaFailure(
            for: .claude, status: .requiresAuthentication, claudeFailureReason: .planUsageUnavailable, at: now)
        await persister.persist(await store.snapshots())
        await store.markQuotaFailure(for: .codex, status: .error(message: "offline", lastSuccessfulAt: nil), at: now)
        await persister.persist(await store.snapshots())
        await store.applyUsage(usage(total: 99), for: .claude, at: now)
        await persister.persist(await store.snapshots())
        await store.applyClaudeStatusLineQuota(StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: UUID(),
            fiveHour: .init(usedPercent: 85, resetsAt: nil, receivedAt: now), sevenDay: nil))
        await persister.persist(await store.snapshots())

        #expect(writer.attempts == 1)
    }

    @Test func aStoreWithNoReadingWritesNothing() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })

        await persister.persist(await store.snapshots())
        await store.markQuotaFailure(for: .claude, status: .requiresAuthentication, at: now)
        await store.applyUsage(usage(total: 99), for: .codex, at: now)
        await persister.persist(await store.snapshots())

        #expect(writer.attempts == 0, "an empty file never replaces a saved one")
    }

    @Test func aRestoredReadingStaysInTheFileWhenAnotherProviderSucceeds() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })
        await store.restoreQuota(try claudeQuota(), for: .claude, lastSuccessfulAt: checkedAt)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 1, "the first update after launch may rewrite the same content")

        await store.applyQuota(try codexQuota(), for: .codex, at: now)
        await persister.persist(await store.snapshots())

        #expect(writer.attempts == 2)
        let both: [ProviderID: QuotaLastReading] = [
            .claude: QuotaLastReading(quota: try claudeQuota(), lastSuccessfulAt: checkedAt),
            .codex: QuotaLastReading(quota: try codexQuota(), lastSuccessfulAt: now),
        ]
        #expect(saved(writer.committed.last) == both)
    }

    @Test func aWriteErrorIsIgnoredAndTheNextUpdateTriesAgain() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })
        await store.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)

        writer.setFailing(true)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 1)
        #expect(writer.committed.isEmpty)

        writer.setFailing(false)
        await persister.persist(await store.snapshots())
        #expect(writer.attempts == 2)
        let quota = try claudeQuota()
        #expect(saved(writer.committed.last)[.claude]?.quota == quota)
    }

    @Test func observingTheStoreWritesEachNewReadingUntilStopped() async throws {
        let (persister, writer) = makePersister()
        let store = ProviderSnapshotStore(now: { self.now })

        await persister.start(observing: store)
        await persister.start(observing: store)
        await store.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)
        await writer.changes.wait { writer.committed.count == 1 }
        await store.applyQuota(try codexQuota(), for: .codex, at: checkedAt)
        await writer.changes.wait { writer.committed.count == 2 }
        #expect(Set(saved(writer.committed.last).keys) == [.claude, .codex])

        // `stop()` returns only after the observation has ended, so nothing is left
        // to see this reading.
        await persister.stop()
        await store.applyQuota(try claudeQuota(sessionUsed: 40), for: .claude, at: now)
        #expect(writer.attempts == 2)
    }
}

private final class RecordingLastReadingWriter: SnapshotFileWriter, @unchecked Sendable {
    private let lock = NSLock()
    private var failing = false
    private var attemptCount = 0
    private var writes: [Data] = []
    let changes = ConditionWaiters()

    var attempts: Int { lock.withLock { attemptCount } }
    var committed: [Data] { lock.withLock { writes } }
    func setFailing(_ value: Bool) { lock.withLock { failing = value } }

    func writeAtomically(_ bytes: Data, to destination: URL) throws -> AtomicWriteResult {
        let failed = lock.withLock { () -> Bool in
            attemptCount += 1
            guard !failing else { return true }
            writes.append(bytes)
            return false
        }
        changes.signal()
        if failed { throw SnapshotFileWriteError.writeFailed }
        return .committed
    }
}
```

`aRestoredReadingStaysInTheFileWhenAnotherProviderSucceeds` uses `restoreQuota` from Task 3.

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER=QuotaLastReadingPersisterTests > "${TMPDIR:-/tmp}/needlbar-t4.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-t4.log" | head -n 5
```

Expected: `exit 2` and `error: cannot find 'QuotaLastReadingPersister' in scope`.

- [ ] **Step 3: Write the implementation**

Create `Sources/NeedlbarCore/State/QuotaLastReadingPersister.swift`:

```swift
import Foundation

/// Keeps the saved last quota readings current. It watches the store as the widget
/// publisher does and writes only when the bytes change, so in practice it writes
/// after each successful quota update and never after a failure.
public actor QuotaLastReadingPersister {
    private let file: QuotaLastReadingFileStore
    private var observation: Task<Void, Never>?
    private var lastWritten: Data?

    public init(file: QuotaLastReadingFileStore) {
        self.file = file
    }

    public func start(observing store: ProviderSnapshotStore) {
        guard observation == nil else { return }
        observation = Task { [weak self] in
            let updates = await store.updates()
            for await snapshots in updates {
                guard let self, !Task.isCancelled else { return }
                await self.persist(snapshots)
            }
        }
    }

    public func stop() async {
        let task = observation
        observation = nil
        task?.cancel()
        await task?.value
    }

    /// Saves every provider that has a quota value and a last successful time. With
    /// no such provider it writes nothing, so an empty or unreadable file at launch
    /// is never replaced by an empty one. A failed write is dropped; the next change
    /// tries again.
    public func persist(_ snapshots: [ProviderSnapshot]) {
        var readings: [ProviderID: QuotaLastReading] = [:]
        for snapshot in snapshots {
            guard let quota = snapshot.quota, let lastSuccessfulAt = snapshot.quotaLastSuccessfulAt else { continue }
            readings[snapshot.provider] = QuotaLastReading(quota: quota, lastSuccessfulAt: lastSuccessfulAt)
        }
        guard let bytes = QuotaLastReadingCodec.encode(readings),
              bytes != lastWritten,
              file.write(bytes) else { return }
        lastWritten = bytes
    }
}
```

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 6 tests in 1 suite passed`.

- [ ] **Step 5: Commit**

```bash
git add Sources/NeedlbarCore/State/QuotaLastReadingPersister.swift Tests/NeedlbarCoreTests/QuotaLastReadingPersisterTests.swift
git commit -m "feat(quota): save the last quota readings when they change" \
  -m "An actor that watches the store as the widget publisher does and writes only when at least one provider has a reading and the bytes differ. A failure, a usage update and a status-line update write nothing, an empty state never replaces a saved file, and a failed write is retried on the next change." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Restore at launch, save while running, never in an acceptance run

**Files:**
- Create: `Sources/Needlbar/App/QuotaLastReadingPersistence.swift`
- Modify: `Sources/Needlbar/App/AppDelegate.swift:6-7` (protocol), `:64-65` (lifecycle start), `:164` (property), `:202` (initializer), `:390` (termination), `:424-425` (new method), `:470-472` and `:488-490` (publisher start and stop)
- Test: `Tests/NeedlbarTests/QuotaLastReadingPersistenceTests.swift` (new)
- Test: `Tests/NeedlbarTests/AppDelegateLifecycleTests.swift:19-20,277`
- Test: `Tests/NeedlbarTests/AcceptanceFixtureTests.swift:122-123`

**Interfaces:**
- Consumes: `QuotaLastReadingFileStore` (Task 2), `QuotaLastReadingPersister` (Task 4), `ProviderSnapshotStore.restoreQuota` (Task 3), `AppLaunchConfiguration` (`Sources/Needlbar/App/AppLaunchConfiguration.swift:3-6`), `ProductionLifecycleServing` and `ProductionLifecycleController` (`AppDelegate.swift:5-96`).
- Produces:
  - `struct QuotaLastReadingPersistence: Sendable { let file: QuotaLastReadingFileStore; let persister: QuotaLastReadingPersister }`
  - `static func make(for launch: AppLaunchConfiguration, file makeFile: () -> QuotaLastReadingFileStore = { QuotaLastReadingFileStore() }) -> QuotaLastReadingPersistence?` (`nil` for an acceptance launch, and then `makeFile` is not called)
  - `func restore(into store: ProviderSnapshotStore, now: Date = Date()) async`
  - `ProductionLifecycleServing.restoreProductionQuota() async`, the first step of `ProductionLifecycleController.start()`

Why first: `startProductionSystem` is the first subscriber to `snapshotStore.updates()` (`AppDelegate.swift:436-444`), the widget publisher the next (`:470-472`), and `updates()` yields the current state on subscribe (`ProviderSnapshotStore.swift:250`). With the restore ahead of all of them, each first sees the restored state and the widget file is never blanked. `restoreProductionQuota` belongs to the production lifecycle only; `AcceptanceLifecycleController` (`AppDelegate.swift:111-140`) has no such step.

- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarTests/QuotaLastReadingPersistenceTests.swift`:

```swift
import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// The launch wiring for the saved last quota readings (spec 2026-11-30 §4). Each
// test uses its own temporary file; none touches Application Support.
@Suite("QuotaLastReadingPersistence", .timeLimit(.minutes(1)))
struct QuotaLastReadingPersistenceTests {
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { checkedAt.addingTimeInterval(3_600) }

    private func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("needlbar-last-reading-launch-tests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func persistence(at url: URL) throws -> QuotaLastReadingPersistence {
        try #require(QuotaLastReadingPersistence.make(
            for: .production,
            file: { QuotaLastReadingFileStore(url: url, writer: POSIXSnapshotFileWriter()) }
        ))
    }

    private func claudeQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: checkedAt.addingTimeInterval(7_200)),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: nil),
            try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: nil),
        ])
    }

    private func codexQuota(title: String) throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "codex.primary", title: title, usedPercent: 10, resetsAt: nil),
        ])
    }

    @Test func aProductionLaunchRestoresWhatTheLastLaunchSaved() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(QuotaLastReadingFileStore.fileName)

        // The last launch: readings arrive and are saved.
        let earlier = try persistence(at: url)
        let earlierStore = ProviderSnapshotStore(now: { self.checkedAt })
        await earlierStore.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)
        await earlierStore.applyQuota(try codexQuota(title: "Provider text"), for: .codex, at: checkedAt)
        await earlier.persister.persist(await earlierStore.snapshots())

        // This launch: a new store and the same file.
        let store = ProviderSnapshotStore(now: { self.now })
        try await persistence(at: url).restore(into: store, now: now)

        let claude = await store.snapshot(for: .claude)
        let expectedClaude = try claudeQuota()
        #expect(claude.quota == expectedClaude)
        #expect(claude.quotaStatus == .stale(lastSuccessfulAt: checkedAt))
        #expect(claude.quotaLastSuccessfulAt == checkedAt)
        let codex = await store.snapshot(for: .codex)
        let expectedCodex = try codexQuota(title: "Primary")
        #expect(codex.quota == expectedCodex, "the title comes from the table, not from the provider")
        #expect(codex.quotaStatus == .stale(lastSuccessfulAt: checkedAt))
        let cursor = await store.snapshot(for: .cursor)
        #expect(cursor.quota == nil)
        #expect(cursor.quotaStatus == .unavailable)
    }

    @Test func restoreLeavesTheStoreEmptyWhenNothingUsableWasSaved() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(QuotaLastReadingFileStore.fileName)
        let store = ProviderSnapshotStore(now: { self.now })

        // No file.
        try await persistence(at: url).restore(into: store, now: now)
        #expect(await store.snapshot(for: .claude).quotaStatus == .unavailable)

        // A broken file.
        try Data("{broken".utf8).write(to: url)
        try await persistence(at: url).restore(into: store, now: now)
        #expect(await store.snapshot(for: .claude).quotaStatus == .unavailable)

        // A reading from after the current clock time.
        let saved = try persistence(at: url)
        let savedStore = ProviderSnapshotStore(now: { self.now })
        await savedStore.applyQuota(try claudeQuota(), for: .claude, at: now)
        await saved.persister.persist(await savedStore.snapshots())
        try await persistence(at: url).restore(into: store, now: checkedAt)
        let claude = await store.snapshot(for: .claude)
        #expect(claude.quota == nil)
        #expect(claude.quotaStatus == .unavailable)
    }

    @Test func restoreNeverReplacesAReadingFromThisLaunch() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(QuotaLastReadingFileStore.fileName)
        let saved = try persistence(at: url)
        let savedStore = ProviderSnapshotStore(now: { self.checkedAt })
        await savedStore.applyQuota(try claudeQuota(), for: .claude, at: checkedAt)
        await saved.persister.persist(await savedStore.snapshots())

        let store = ProviderSnapshotStore(now: { self.now })
        let live = QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 90, resetsAt: nil),
        ])
        await store.applyQuota(live, for: .claude, at: now)
        try await persistence(at: url).restore(into: store, now: now)

        let claude = await store.snapshot(for: .claude)
        #expect(claude.quota == live)
        #expect(claude.quotaStatus == .fresh)
    }
}
```

In `Tests/NeedlbarTests/AppDelegateLifecycleTests.swift`, replace

```swift
    #expect(await services.events == [
        "menu.start", "onboarding.present", "system.start", "notifications.start", "publisher.start",
        "refresh.start", "recovery.start",
```

with

```swift
    #expect(await services.events == [
        "quota.restore",
        "menu.start", "onboarding.present", "system.start", "notifications.start", "publisher.start",
        "refresh.start", "recovery.start",
```

and replace

```swift
    func startProductionMenu() async { events.append("menu.start") }
    func presentProductionOnboarding() async { events.append("onboarding.present") }
```

with

```swift
    func restoreProductionQuota() async { events.append("quota.restore") }
    func startProductionMenu() async { events.append("menu.start") }
    func presentProductionOnboarding() async { events.append("onboarding.present") }
```

In `Tests/NeedlbarTests/AcceptanceFixtureTests.swift`, replace

```swift
    @Test @MainActor func inertSettingsActionsNeverStartsExcludedActions() {
```

with

```swift
    // Spec 2026-11-30 §4: an acceptance launch builds neither the restorer nor the
    // persister, so a fixture never inherits a reading and never leaves one.
    @Test func anAcceptanceLaunchHasNoSavedQuotaReadings() throws {
        let fixture = try AcceptanceFixtureParser.parse(data: validFixtureData())
        var fileWasMade = false
        let persistence = QuotaLastReadingPersistence.make(for: .acceptance(fixture), file: {
            fileWasMade = true
            return QuotaLastReadingFileStore(
                url: URL(fileURLWithPath: "/nonexistent-needlbar-directory/unused.json"),
                writer: POSIXSnapshotFileWriter()
            )
        })
        #expect(persistence == nil)
        #expect(!fileWasMade)
    }

    @Test @MainActor func inertSettingsActionsNeverStartsExcludedActions() {
```

That file is compiled only in the acceptance build (`#if NEEDLBAR_ACCEPTANCE_DRIVER`, line 6), so Step 5 runs it.

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"QuotaLastReadingPersistenceTests|AppDelegateLifecycleTests"' > "${TMPDIR:-/tmp}/needlbar-t5.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-t5.log" | head -n 5
```

Expected: `exit 2` and `error: cannot find 'QuotaLastReadingPersistence' in scope`.

- [ ] **Step 3: Write the implementation**

Create `Sources/Needlbar/App/QuotaLastReadingPersistence.swift`:

```swift
import Foundation
import NeedlbarCore

/// The saved last quota readings and the writer that keeps them current (spec
/// 2026-11-30 §4). Only a production launch has them: an acceptance run neither
/// restores a reading nor leaves one for the next fixture.
struct QuotaLastReadingPersistence: Sendable {
    let file: QuotaLastReadingFileStore
    let persister: QuotaLastReadingPersister

    /// `makeFile` runs only for a production launch, so no other launch creates the
    /// Application Support folder or opens the file.
    static func make(
        for launch: AppLaunchConfiguration,
        file makeFile: () -> QuotaLastReadingFileStore = { QuotaLastReadingFileStore() }
    ) -> QuotaLastReadingPersistence? {
        switch launch {
        case .production:
            let file = makeFile()
            return QuotaLastReadingPersistence(file: file, persister: QuotaLastReadingPersister(file: file))
#if NEEDLBAR_ACCEPTANCE_DRIVER
        case .acceptance:
            return nil
#endif
        }
    }

    /// Puts each saved reading back as last known. It runs before anything observes
    /// the store, so the menu, the widget publisher and refresh all first see it.
    func restore(into store: ProviderSnapshotStore, now: Date = Date()) async {
        let readings = file.load(now: now)
        for provider in ProviderID.allCases {
            guard let reading = readings[provider] else { continue }
            await store.restoreQuota(reading.quota, for: provider, lastSuccessfulAt: reading.lastSuccessfulAt)
        }
    }
}
```

Then make eight replacements in `Sources/Needlbar/App/AppDelegate.swift`.

1. The protocol. Replace

```swift
protocol ProductionLifecycleServing: AnyObject {
    func startProductionMenu() async
```

with

```swift
protocol ProductionLifecycleServing: AnyObject {
    /// Puts the saved last quota readings back before anything observes the store.
    /// The acceptance lifecycle has no such step, so fixtures never inherit a reading.
    func restoreProductionQuota() async
    func startProductionMenu() async
```

2. The lifecycle order. Replace

```swift
        let generation = generation
        await services.startProductionMenu()
        guard running, generation == self.generation else { return }
        await services.presentProductionOnboarding()
```

with

```swift
        let generation = generation
        await services.restoreProductionQuota()
        guard running, generation == self.generation else { return }
        await services.startProductionMenu()
        guard running, generation == self.generation else { return }
        await services.presentProductionOnboarding()
```

3. The property. Replace

```swift
    private let widgetPublisher: WidgetProjectionPublisher?
    private let systemMetricsService: SystemMetricsService?
```

with

```swift
    private let widgetPublisher: WidgetProjectionPublisher?
    private let quotaLastReadings: QuotaLastReadingPersistence?
    private let systemMetricsService: SystemMetricsService?
```

4. The initializer. Replace

```swift
        self.widgetPublisher = makeWidgetPublisher()
        self.launch = launch
```

with

```swift
        self.widgetPublisher = makeWidgetPublisher()
        self.quotaLastReadings = QuotaLastReadingPersistence.make(for: launch)
        self.launch = launch
```

5. Termination. Replace

```swift
                self.stopProductionRecovery()
                await self.widgetPublisher?.stop()
                await self.refreshCoordinator?.stop()
```

with

```swift
                self.stopProductionRecovery()
                await self.widgetPublisher?.stop()
                await self.quotaLastReadings?.persister.stop()
                await self.refreshCoordinator?.stop()
```

6. The new step. Replace

```swift
extension AppDelegate: ProductionLifecycleServing {
    func startProductionMenu() async {
```

with

```swift
extension AppDelegate: ProductionLifecycleServing {
    func restoreProductionQuota() async {
        await quotaLastReadings?.restore(into: snapshotStore)
    }

    func startProductionMenu() async {
```

7. Start with the publisher. Replace

```swift
    func startProductionPublisher() async {
        await widgetPublisher?.start(observing: snapshotStore)
    }
```

with

```swift
    func startProductionPublisher() async {
        await widgetPublisher?.start(observing: snapshotStore)
        await quotaLastReadings?.persister.start(observing: snapshotStore)
    }
```

8. Stop with the publisher. Replace

```swift
    func stopProductionPublisher() async {
        await widgetPublisher?.stop()
    }
```

with

```swift
    func stopProductionPublisher() async {
        await widgetPublisher?.stop()
        await quotaLastReadings?.persister.stop()
    }
```

The acceptance extension's `startPublisher()` and `stopPublisher()` (`AppDelegate.swift:527-529` and `:539-541`) stay as they are: they start and stop the widget publisher only.

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 8 tests in 2 suites passed`.

- [ ] **Step 5: Run the acceptance build's tests**

Run:

```bash
make acceptance-test ACCEPTANCE_TEST_FILTER='"AcceptanceFixtureTests|AppDelegateLifecycleTests|QuotaLastReadingPersistenceTests"' > "${TMPDIR:-/tmp}/needlbar-t5-acceptance.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-t5-acceptance.log" | head -n 5
```

Expected: `exit 0` and `✔ Test run with 16 tests in 3 suites passed`. This is the build in which `.acceptance` exists, so it is the run that proves `anAcceptanceLaunchHasNoSavedQuotaReadings`.

- [ ] **Step 6: Commit**

```bash
git add Sources/Needlbar/App/QuotaLastReadingPersistence.swift Sources/Needlbar/App/AppDelegate.swift \
  Tests/NeedlbarTests/QuotaLastReadingPersistenceTests.swift Tests/NeedlbarTests/AppDelegateLifecycleTests.swift \
  Tests/NeedlbarTests/AcceptanceFixtureTests.swift
git commit -m "feat(app): keep the last quota reading across relaunches" \
  -m "The production lifecycle's first step restores each provider's saved reading before anything observes the store, so the app rows show it as last known and the widget file is no longer blanked at launch. The writer starts and stops with the widget publisher. An acceptance launch has neither the file nor the writer." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Tests that pin what each reader does with a restored reading

No production code changes in this task. Spec §5 says every reader already does the right thing; these tests make that a checked fact. They pass on their first run. If one fails, a reader contradicts the spec: stop and report it. Do not change a reader, and do not weaken the assertion.

**Files:**
- Test: `Tests/NeedlbarCoreTests/RestoredQuotaReadingConsumerTests.swift` (new)
- Test: `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift` (new)
- Test: `Tests/NeedlbarTests/QuotaNotificationServiceTests.swift:344-345` (one new test above the 2026-10-22 amendment test; the fixture types are private to that file)

**Interfaces:**
- Consumes: `ProviderSnapshotStore.restoreQuota` (Task 3) and, unchanged:
  - `ClaudeQuotaPresentationSelector.select(snapshot:now:)` (`Sources/NeedlbarCore/Presentation/ClaudeQuotaPresentationSelector.swift:41-54`), where `isLastKnown` is true whenever the status is not `.fresh` (`:99`)
  - `HeadlineQuotaSelector.mostConstrained(_:now:)`
  - `SnapshotExporter().encode(_:)` (state `stale` at `Sources/NeedlbarCore/Export/SnapshotExporter.swift:348-349`)
  - `WidgetProjectionMapper(now:).map(_:)`, `WidgetPresentation.quotaStatus(_:now:)`, `WidgetPresentation.quotaColumn(for:in:now:calendar:locale:)`, `WidgetProjectionPublisher`
  - `ClaudeUsageProbeSchedule.request(_:now:inFlight:)`, `.recordStart(at:)`, `.dueTrigger(resetTimes:now:inFlight:)`
  - `ProviderPopoverPresentation(snapshot:now:)`, `SettingsClaudeQuotaPresentation(snapshot:now:)`, `SystemDashboardPresentation(snapshot:configuration:now:)`, `MenuBarTitleRenderer.render(module:snapshot:allSnapshots:configuration:)`
  - `QuotaNotificationService`, which needs a `.fresh` sample (`Sources/Needlbar/Notifications/QuotaNotificationService.swift:354`)
- Produces: tests only.

- [ ] **Step 1: Write the core tests**

Create `Tests/NeedlbarCoreTests/RestoredQuotaReadingConsumerTests.swift`:

```swift
import Foundation
import NeedlbarClaudeStatusLineSupport
import NeedlbarWidgetSupport
import Testing
@testable import NeedlbarCore

// What each reader in the core module makes of a reading restored from the last
// launch (spec 2026-11-30 §5). None of these readers changes; the tests pin the
// behaviour the spec relies on. Everything is synthetic.
@Suite("RestoredQuotaReadingConsumers", .timeLimit(.minutes(1)))
struct RestoredQuotaReadingConsumerTests {
    /// 2027-01-15T08:00:00Z.
    private let restoredAt = Date(timeIntervalSince1970: 1_800_000_000)
    /// A minute after the reading: a running app would still call it current.
    private var now: Date { restoredAt.addingTimeInterval(60) }
    private var sessionReset: Date { restoredAt.addingTimeInterval(2 * 3_600) }
    private var weeklyReset: Date { restoredAt.addingTimeInterval(3 * 86_400) }

    private func claudeQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: sessionReset),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: weeklyReset),
            try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: weeklyReset),
        ])
    }

    private func codexQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: sessionReset),
            try QuotaWindow(id: "codex.secondary", title: "Secondary", usedPercent: 30, resetsAt: weeklyReset),
        ])
    }

    private func restoredStore(now: Date) async throws -> ProviderSnapshotStore {
        let store = ProviderSnapshotStore(now: { now })
        await store.restoreQuota(try claudeQuota(), for: .claude, lastSuccessfulAt: restoredAt)
        await store.restoreQuota(try codexQuota(), for: .codex, lastSuccessfulAt: restoredAt)
        return store
    }

    private func statusLine(fiveHourUsed: Double, receivedAt: Date) -> StatusLineQuotaRecord {
        StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: UUID(),
            fiveHour: .init(usedPercent: fiveHourUsed, resetsAt: sessionReset, receivedAt: receivedAt),
            sevenDay: nil)
    }

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    // MARK: - Claude selection and the status line

    @Test func aRestoredReadingIsLastKnownEvenAMinuteAfterItWasTaken() async throws {
        let store = try await restoredStore(now: now)
        let selected = ClaudeQuotaPresentationSelector.select(snapshot: await store.snapshot(for: .claude), now: now)

        #expect(selected.fiveHour == DisplayedClaudeWindow(
            remainingPercent: 64, source: .direct, observedAt: restoredAt, resetsAt: sessionReset, isLastKnown: true))
        #expect(selected.sevenDay?.isLastKnown == true)
        #expect(selected.sevenDay?.observedAt == restoredAt)
        #expect(selected.fable?.isLastKnown == true)
        #expect(selected.fable?.remainingPercent == 50)
    }

    @Test func aNewerStatusLineReadingWinsAndAnOlderOneLoses() async throws {
        let newer = try await restoredStore(now: now)
        await newer.applyClaudeStatusLineQuota(statusLine(fiveHourUsed: 85, receivedAt: restoredAt.addingTimeInterval(30)))
        var selected = ClaudeQuotaPresentationSelector.select(snapshot: await newer.snapshot(for: .claude), now: now)
        #expect(selected.fiveHour?.source == .claudeCodeStatusLine)
        #expect(selected.fiveHour?.remainingPercent == 15)
        #expect(selected.fiveHour?.isLastKnown == false)
        #expect(selected.sevenDay?.source == .direct, "the status line had no weekly value")
        #expect(selected.fable?.source == .direct, "Fable comes only from the usage report")
        #expect(selected.fable?.isLastKnown == true)

        let older = try await restoredStore(now: now)
        await older.applyClaudeStatusLineQuota(statusLine(fiveHourUsed: 85, receivedAt: restoredAt.addingTimeInterval(-600)))
        selected = ClaudeQuotaPresentationSelector.select(snapshot: await older.snapshot(for: .claude), now: now)
        #expect(selected.fiveHour?.source == .direct, "the restored reading keeps its true time")
        #expect(selected.fiveHour?.remainingPercent == 64)
        #expect(selected.fiveHour?.observedAt == restoredAt)
    }

    // MARK: - Menu bar headline (spec §2: unchanged)

    @Test func theHeadlineUsesTheRestoredPercentAsItDoesAnAgedInSessionOne() async throws {
        let store = try await restoredStore(now: now)
        let headline = HeadlineQuotaSelector.mostConstrained(await store.snapshots(), now: now)
        #expect(headline?.id == "claude.session")
        #expect(headline?.remainingPercent == 64)
    }

    // MARK: - Snapshot export

    @Test func theExportMarksTheRestoredReadingStaleWithItsOriginalTime() async throws {
        let store = try await restoredStore(now: now)
        let bytes = try SnapshotExporter().encode(await store.captureForExport(exportedAt: now))
        let document = try #require(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        let providers = try #require(document["providers"] as? [[String: Any]])
        let claude = try #require(providers.first { $0["provider"] as? String == "claude" })
        let quota = try #require(claude["quota"] as? [String: Any])
        let status = try #require(quota["status"] as? [String: Any])

        #expect(status["state"] as? String == "stale")
        #expect(status["lastSuccessfulAt"] as? String == "2027-01-15T08:00:00.000Z")
        #expect(status["errorCode"] is NSNull)
        #expect(quota["data"] is [String: Any])
        #expect(claude["updatedAt"] as? String == "2027-01-15T08:00:00.000Z")
        let cursor = try #require(providers.first { $0["provider"] as? String == "cursor" })
        #expect(cursor["updatedAt"] is NSNull)
    }

    // MARK: - Widget

    @Test func theWidgetShowsLastCheckedAndThenAwaitsAFreshReadingAfterTheReset() async throws {
        let store = try await restoredStore(now: now)
        let projection = try WidgetProjectionMapper(now: now).map(await store.captureForWidget(exportedAt: now))
        let claude = projection.quotaRows[0]
        let headline = WidgetQuotaHeadline(id: .claudeSession, remainingPercent: 64, resetsAt: sessionReset)

        #expect(claude.stream == .stale)
        #expect(claude.lastSuccessfulAt == restoredAt)
        #expect(claude.headline == headline)
        #expect(claude.fable == WidgetFableReading(remainingPercent: 50, resetsAt: weeklyReset))
        #expect(claude.staleReason == nil)
        #expect(projection.quotaRows[1].stream == .stale)
        #expect(projection.quotaRows[1].headline?.id == .codexSecondary)
        #expect(projection.quotaRows[1].headline?.remainingPercent == 70)

        #expect(WidgetPresentation.quotaStatus(claude, now: now) == .stale(headline, lastCheckedAt: restoredAt))
        let column = WidgetPresentation.quotaColumn(
            for: .claude, in: projection, now: now, calendar: utcCalendar, locale: Locale(identifier: "en_US_POSIX"))
        #expect(column.figure == "64%")
        #expect(column.detail.hasPrefix("Last checked "))
        #expect(column.fable?.text == "Fable 50%")

        let afterReset = sessionReset.addingTimeInterval(1)
        #expect(WidgetPresentation.quotaStatus(claude, now: afterReset) == .awaitingFreshReading(headline))
        let later = WidgetPresentation.quotaColumn(
            for: .claude, in: projection, now: afterReset, calendar: utcCalendar, locale: Locale(identifier: "en_US_POSIX"))
        #expect(later.detail == "Awaiting fresh reading")
        #expect(later.isDimmed)
    }

    // The amendment to the 2026-11-20 spec §10: once a reading has been stored, a
    // signed-out check after a relaunch gives the widget its reason.
    @Test func aSignedOutCheckAfterARelaunchGivesTheWidgetItsSignInCaption() async throws {
        let store = try await restoredStore(now: now)
        await store.markQuotaFailure(
            for: .claude, status: .requiresAuthentication, claudeFailureReason: .planUsageUnavailable, at: now)
        let projection = try WidgetProjectionMapper(now: now).map(await store.captureForWidget(exportedAt: now))

        #expect(projection.quotaRows[0].stream == .stale)
        #expect(projection.quotaRows[0].lastSuccessfulAt == restoredAt)
        #expect(projection.quotaRows[0].headline?.id == .claudeSession)
        #expect(projection.quotaRows[0].staleReason == .planUsageUnavailable)
        #expect(projection.quotaRows[1].staleReason == nil)
        let column = WidgetPresentation.quotaColumn(
            for: .claude, in: projection, now: now, calendar: utcCalendar, locale: Locale(identifier: "en_US_POSIX"))
        #expect(column.detail.hasPrefix("Sign in to Claude Code · "))
        #expect(column.compactDetail == "Sign in to Claude Code")
        #expect(column.figure == "64%")
    }

    @Test func thePublishersFirstWriteAfterARestoreIsNotBlank() async throws {
        let store = try await restoredStore(now: now)
        let writer = RecordingProjectionWriter()
        let publisher = WidgetProjectionPublisher(
            writer: writer,
            reloader: CountingProjectionReloader(),
            destination: URL(fileURLWithPath: "/nonexistent-needlbar-directory/NeedlbarWidgetProjection.json"),
            now: { self.now })

        await publisher.start(observing: store)
        await writer.changes.wait { !writer.committed.isEmpty }
        await publisher.stop()

        let first = try WidgetProjection.decode(try #require(writer.committed.first), referenceDate: now)
        #expect(first.quotaRows.map(\.stream) == [.stale, .stale])
        #expect(first.quotaRows[0].headline?.remainingPercent == 64)
        #expect(first.quotaRows[0].lastSuccessfulAt == restoredAt)
        #expect(first.quotaRows[0].fable?.remainingPercent == 50)
        #expect(first.quotaRows[1].headline?.id == .codexSecondary)
    }

    // MARK: - Claude schedule

    /// The reset times the coordinator hands the schedule, taken the way
    /// `RefreshCoordinator.evaluateClaudeUsageProbeTriggers` takes them.
    private func resetTimes(_ store: ProviderSnapshotStore, now: Date) async -> [Date] {
        let selection = ClaudeQuotaPresentationSelector.select(snapshot: await store.snapshot(for: .claude), now: now)
        return [selection.fiveHour, selection.sevenDay, selection.fable].compactMap { $0?.resetsAt }
    }

    @Test func withAutomaticRunsOffARestoredResetNeverStartsARun() async throws {
        let afterEveryReset = weeklyReset.addingTimeInterval(60)
        let store = try await restoredStore(now: afterEveryReset)
        let resets = await resetTimes(store, now: afterEveryReset)
        #expect(resets == [sessionReset, weeklyReset, weeklyReset], "a restored reset does reach the schedule")

        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: false)
        #expect(schedule.request(.startup, now: afterEveryReset, inFlight: false) == .none)
        #expect(schedule.dueTrigger(resetTimes: resets, now: afterEveryReset, inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: resets, now: afterEveryReset.addingTimeInterval(86_400), inFlight: false) == nil)
    }

    @Test func withAutomaticRunsOnTheStartupRunCoversAResetThatAlreadyPassed() async throws {
        let launch = weeklyReset.addingTimeInterval(60)
        let store = try await restoredStore(now: launch)
        let resets = await resetTimes(store, now: launch)

        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        #expect(schedule.request(.startup, now: launch, inFlight: false) == .start)
        schedule.recordStart(at: launch)
        // Past the five-minute floor, with the reading still the restored one.
        let later = launch.addingTimeInterval(6 * 60)
        #expect(schedule.dueTrigger(resetTimes: resets, now: later, inFlight: false) == nil, "no extra run")
    }

    @Test func withAutomaticRunsOnARestoredResetStillAheadStartsOneResetRunWhenItPasses() async throws {
        let store = try await restoredStore(now: now)
        let resets = await resetTimes(store, now: now)

        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        #expect(schedule.request(.startup, now: now, inFlight: false) == .start)
        schedule.recordStart(at: now)
        // The startup run did not replace the reading, so its resets still stand.
        #expect(schedule.dueTrigger(resetTimes: resets, now: now.addingTimeInterval(6 * 60), inFlight: false) == nil)
        let afterSessionReset = sessionReset.addingTimeInterval(1)
        #expect(schedule.dueTrigger(resetTimes: resets, now: afterSessionReset, inFlight: false) == .windowReset)
        schedule.recordStart(at: afterSessionReset)
        #expect(
            schedule.dueTrigger(resetTimes: resets, now: afterSessionReset.addingTimeInterval(6 * 60), inFlight: false) == nil,
            "one run per reset")
    }
}

private final class RecordingProjectionWriter: WidgetProjectionWriting, @unchecked Sendable {
    private let lock = NSLock()
    private var writes: [Data] = []
    let changes = ConditionWaiters()

    var committed: [Data] { lock.withLock { writes } }

    func write(_ bytes: Data, to destination: URL) throws -> AtomicWriteResult {
        lock.withLock { writes.append(bytes) }
        changes.signal()
        return .committed
    }
}

private actor CountingProjectionReloader: WidgetTimelineReloading {
    private(set) var reloadCount = 0
    func reloadOverview() { reloadCount += 1 }
}
```

- [ ] **Step 2: Write the app tests**

Create `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift`:

```swift
import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// How the app's own surfaces show a reading restored from the last launch (spec
// 2026-11-30 §5). No view or model changes for it; these tests pin what the spec
// relies on, including the first use of the `.stale` quota status (§6).
@Suite("RestoredQuotaReadingPresentation")
@MainActor
struct RestoredQuotaReadingPresentationTests {
    private let restoredAt = Date(timeIntervalSince1970: 1_800_000_000)
    /// A minute after the reading: a running app would still call it current.
    private var now: Date { restoredAt.addingTimeInterval(60) }

    private func claudeQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: restoredAt.addingTimeInterval(2 * 3_600)),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: restoredAt.addingTimeInterval(3 * 86_400)),
            try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 50, resetsAt: restoredAt.addingTimeInterval(3 * 86_400)),
        ])
    }

    private func codexQuota() throws -> QuotaSnapshot {
        QuotaSnapshot(windows: [
            try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: restoredAt.addingTimeInterval(2 * 3_600)),
            try QuotaWindow(id: "codex.secondary", title: "Secondary", usedPercent: 30, resetsAt: restoredAt.addingTimeInterval(3 * 86_400)),
        ])
    }

    private func restored(_ provider: ProviderID, _ quota: QuotaSnapshot) async -> ProviderSnapshot {
        let clock = now
        let store = ProviderSnapshotStore(now: { clock })
        await store.restoreQuota(quota, for: provider, lastSuccessfulAt: restoredAt)
        return await store.snapshot(for: provider)
    }

    private func combined(_ snapshot: ProviderSnapshot, at date: Date) -> CombinedUsageSnapshot {
        CombinedUsageSnapshot(system: nil, providers: [snapshot], capturedAt: date, systemAvailability: [:])
    }

    private func freshDefaults() throws -> UserDefaults {
        let suiteName = "RestoredQuotaReadingPresentationTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    @Test func claudeShowsTheRestoredReadingAsLastKnownOnEverySurface() async throws {
        let snapshot = await restored(.claude, try claudeQuota())
        #expect(snapshot.quotaStatus == .stale(lastSuccessfulAt: restoredAt))

        let popover = ProviderPopoverPresentation(snapshot: snapshot, now: now)
        #expect(popover.quotaIsLastKnown)
        #expect(!popover.hasRecentClaudeQuota)
        #expect(popover.headlineQuotaRemaining == nil)
        #expect(popover.lastKnownQuotaRemaining == "64%")
        #expect(popover.quotaFreshness == .stale)
        #expect(!popover.quotaUnavailable)
        #expect(popover.quotaFailureReasonText == nil)
        #expect(popover.quotaSourceText == "Claude usage")
        #expect(popover.quotaObservationLabel == "Last checked")
        #expect(popover.quotaLastCheckedText != nil)
        #expect(popover.claudeFiveHour?.remaining == "64%")
        #expect(popover.claudeFiveHour?.isLastKnown == true)
        #expect(popover.claudeFiveHour?.observedAt == restoredAt)
        #expect(popover.fableIsLastKnown)
        #expect(popover.fableLastCheckedText != nil)

        let settings = SettingsClaudeQuotaPresentation(snapshot: combined(snapshot, at: now), now: now)
        #expect(settings.value == popover)

        let dashboard = SystemDashboardPresentation(snapshot: combined(snapshot, at: now), configuration: .init(), now: now)
        let row = try #require(dashboard.ai.first { $0.provider == .claude })
        #expect(row.quotaIsLastKnown)
        #expect(row.quotaStatus == .stale)
        #expect(row.statusText == "Stale")
        #expect(row.compactQuotaValue == "64%")
        #expect(row.compactQuotaLabel == "Last known")
        #expect(row.quotaLastCheckedText != nil)
        #expect(row.fable?.isLastKnown == true)
        #expect(row.fable?.remaining == "50%")
    }

    // "As it would in an app that never quit" (spec §2): once an in-session reading
    // has aged past its 20 minutes, the restored one looks exactly the same.
    @Test func aRestoredClaudeReadingLooksLikeAnAgedInSessionOne() async throws {
        let aged = restoredAt.addingTimeInterval(21 * 60)
        let restoredSnapshot = await restored(.claude, try claudeQuota())
        let inSession = ProviderSnapshotStore(now: { aged })
        await inSession.applyQuota(try claudeQuota(), for: .claude, at: restoredAt)
        let inSessionSnapshot = await inSession.snapshot(for: .claude)
        #expect(inSessionSnapshot.quotaStatus == .fresh)

        #expect(ProviderPopoverPresentation(snapshot: restoredSnapshot, now: aged)
            == ProviderPopoverPresentation(snapshot: inSessionSnapshot, now: aged))
        let restoredRow = SystemDashboardPresentation(
            snapshot: combined(restoredSnapshot, at: aged), configuration: .init(), now: aged).ai.first { $0.provider == .claude }
        let inSessionRow = SystemDashboardPresentation(
            snapshot: combined(inSessionSnapshot, at: aged), configuration: .init(), now: aged).ai.first { $0.provider == .claude }
        #expect(restoredRow != nil)
        #expect(restoredRow == inSessionRow)
    }

    @Test func codexShowsTheRestoredReadingWithTheStaleLabelAndNoLastKnownText() async throws {
        let snapshot = await restored(.codex, try codexQuota())
        #expect(snapshot.quotaStatus == .stale(lastSuccessfulAt: restoredAt))

        let popover = ProviderPopoverPresentation(snapshot: snapshot, now: now)
        #expect(popover.quotaFreshness == .stale)
        #expect(popover.freshnessSummary == "Usage: Unavailable · Quota: Stale")
        #expect(!popover.quotaIsLastKnown)
        #expect(popover.lastKnownQuotaRemaining == nil)
        #expect(popover.headlineQuotaRemaining == "70%")
        #expect(popover.quotaWindows.map(\.title) == ["Primary", "Secondary"])
        #expect(!popover.requiresProviderSignIn)
        #expect(popover.authenticationAction == nil)

        let dashboard = SystemDashboardPresentation(snapshot: combined(snapshot, at: now), configuration: .init(), now: now)
        let row = try #require(dashboard.ai.first { $0.provider == .codex })
        #expect(row.value == "70%")
        #expect(row.quotaStatus == .stale)
        #expect(row.statusText == "Stale")
        #expect(!row.quotaIsLastKnown)
        #expect(row.compactQuotaLabel == "Quota remaining")
    }

    // Spec §2: the menu bar is unchanged. It shows the restored percent with no
    // label, as it already shows an aged in-session value.
    @Test func theMenuBarShowsTheRestoredPercentUnlabelled() async throws {
        let claude = await restored(.claude, try claudeQuota())
        let codex = await restored(.codex, try codexQuota())
        let configuration = ModuleConfiguration(defaults: try freshDefaults())
        configuration.claude = ModuleSettings(isEnabled: true, metric: .quotaRemaining)
        configuration.codex = ModuleSettings(isEnabled: true, metric: .quotaRemaining)

        #expect(MenuBarTitleRenderer.render(
            module: .claude, snapshot: claude, allSnapshots: [claude, codex], configuration: configuration) == "Claude 64%")
        #expect(MenuBarTitleRenderer.render(
            module: .codex, snapshot: codex, allSnapshots: [claude, codex], configuration: configuration) == "Codex 70%")
        #expect(MenuBarTitleRenderer.render(
            module: .overview, snapshot: nil, allSnapshots: [claude, codex], configuration: configuration) == "AI 64%")
    }
}
```

- [ ] **Step 3: Add the alert test**

In `Tests/NeedlbarTests/QuotaNotificationServiceTests.swift`, replace

```swift
    // Amendment of 2026-10-22: alerts observe only current direct quota, so a
    // status-line value of any age, including one older than 24 hours, is
    // never an alert observation, baseline or crossing.
```

with

```swift
    // Spec 2026-11-30 §5: a reading restored from the last launch is stale, so it is
    // never an alert observation or baseline, and the first live reading after it
    // only sets the baseline, as on any launch.
    @MainActor @Test func aRestoredQuotaReadingNeverAlertsAndTheFirstLiveReadingOnlySetsTheBaseline() async throws {
        let fixture = try NotificationFixture(status: .authorized)
        let restoredAt = fixture.clock.now.addingTimeInterval(-60)
        let restored = QuotaSnapshot(windows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 20, resetsAt: restoredAt.addingTimeInterval(3_600)),
        ])
        await fixture.store.restoreQuota(restored, for: .claude, lastSuccessfulAt: restoredAt)
        await fixture.service.start()
        await fixture.service.setEnabledFromSettings(true)
        await fixture.service.reconcileLatestForTesting()
        await fixture.service.waitUntilIdle()

        #expect(await fixture.store.currentQuotaAlertSample(for: .claude).revision == 0)
        #expect(await fixture.ledger.saveCount == 0)
        #expect(await fixture.client.submissionCount == 0)

        // 15% is below the 20% stage and far below the restored 80%: no alert.
        await fixture.applyQuota(remaining: 15, for: .claude)
        await fixture.service.reconcileLatestForTesting()
        await fixture.service.waitUntilIdle()

        #expect(await fixture.ledger.saveCount == 1)
        #expect(await fixture.client.submissionCount == 0)
    }

    // Amendment of 2026-10-22: alerts observe only current direct quota, so a
    // status-line value of any age, including one older than 24 hours, is
    // never an alert observation, baseline or crossing.
```

- [ ] **Step 4: Run the tests and see them pass**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"RestoredQuotaReading|aRestoredQuotaReadingNeverAlertsAndTheFirstLiveReadingOnlySetsTheBaseline"' > "${TMPDIR:-/tmp}/needlbar-t6.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-t6.log"
```

Expected: `exit 0` and two lines, one per test target: `✔ Test run with 5 tests in 2 suites passed` (the app target: four presentation tests and the alert test) and `✔ Test run with 10 tests in 1 suite passed` (the core target).

What the tests cover, against spec §5 and §7:

| Spec row | Test |
|---|---|
| Popover, dashboard, Settings (Claude) | `claudeShowsTheRestoredReadingAsLastKnownOnEverySurface`, `aRestoredClaudeReadingLooksLikeAnAgedInSessionOne` |
| Popover, dashboard (Codex "Stale"; first use of `.stale`, §6) | `codexShowsTheRestoredReadingWithTheStaleLabelAndNoLastKnownText` |
| Menu bar | `theMenuBarShowsTheRestoredPercentUnlabelled`, `theHeadlineUsesTheRestoredPercentAsItDoesAnAgedInSessionOne` |
| Snapshot export | `theExportMarksTheRestoredReadingStaleWithItsOriginalTime` |
| Quota alerts | `aRestoredQuotaReadingNeverAlertsAndTheFirstLiveReadingOnlySetsTheBaseline` |
| Claude schedule | `withAutomaticRunsOffARestoredResetNeverStartsARun`, `withAutomaticRunsOnTheStartupRunCoversAResetThatAlreadyPassed`, `withAutomaticRunsOnARestoredResetStillAheadStartsOneResetRunWhenItPasses` |
| Status line | `aNewerStatusLineReadingWinsAndAnOlderOneLoses` |
| Widget, and the §10 amendment | `theWidgetShowsLastCheckedAndThenAwaitsAFreshReadingAfterTheReset`, `aSignedOutCheckAfterARelaunchGivesTheWidgetItsSignInCaption`, `thePublishersFirstWriteAfterARestoreIsNotBlank` |
| Selector | `aRestoredReadingIsLastKnownEvenAMinuteAfterItWasTaken` |

The diagnostics log row has no test: the reporter prints the store's last successful time unchanged (`Sources/Needlbar/Diagnostics/QuotaRefreshDiagnosticsReporter.swift:47`), and spec §7 lists none.

- [ ] **Step 5: Commit**

```bash
git add Tests/NeedlbarCoreTests/RestoredQuotaReadingConsumerTests.swift \
  Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift Tests/NeedlbarTests/QuotaNotificationServiceTests.swift
git commit -m "test: what each surface makes of a restored quota reading" \
  -m "Claude shows it as last known, exactly like an aged in-session reading; Codex shows the Stale label; the menu bar shows the percent unlabelled; the export says stale; alerts ignore it; the widget says Last checked, then awaits a fresh reading, and after a signed-out check asks to sign in; the Claude schedule starts nothing while automatic runs are off." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Documentation and records

**Files:**
- Modify: `docs/privacy.md:36` (a new paragraph after it) and `:122` (a clause inside the line)
- Modify: `README.md:260` (a new paragraph after the first paragraph of "Usage and quota monitoring")
- Modify: `docs/providers/claude.md:67-68` (a new bullet after "Freshness")
- Modify: `docs/providers/codex.md:43` (a new paragraph after it)
- Modify: `docs/HANDOFF.md:204` (a note inside the line) and `:269` (a new section above "CI runners")
- Modify: `docs/STATUS.md:1-2` (a new entry at the top)
- Modify: `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md:40`
- Modify: `docs/superpowers/specs/2026-11-20-claude-plan-usage-unavailable-design.md:170-171`

**Interfaces:**
- Consumes: the behaviour as built in Tasks 1 to 6.
- Produces: documents only.

The three README lines "Direct last-known values are kept only in memory" (`README.md:153`, `:173`, `:194`) sit in versioned sections; they are history and stay. `docs/HANDOFF.md:104` is the same kind of history and stays. Several "replace" texts below are part of a longer line; replace only the quoted text.

- [ ] **Step 1: Update `docs/privacy.md`**

In `docs/privacy.md`, replace

```markdown
The App Group projection and notification ledger are local, private, and credential-free; projection bytes are bounded and written with private file permissions.
```

with

```markdown
The App Group projection and notification ledger are local, private, and credential-free; projection bytes are bounded and written with private file permissions.

Since the change prepared on 2026-11-30 (not yet released), the last successful quota reading of each provider is kept across restarts in `~/Library/Application Support/Needlbar/quota-last-readings-v1.json`. The file is local and private (folder mode 0700, file mode 0600), at most 16 KiB, and replaced atomically after each successful quota update. For each provider it holds the time of the reading and, for each quota window, a fixed category label (`claude.session`, `claude.weekly`, `claude.fable.weekly`, `codex.primary`, `codex.secondary`), the used percent and the reset time. It holds no credentials, account or organization identifiers, quota window titles, failure reasons or messages, status-line values, token usage, cost, paths, or provider output. At the next start Needlbar shows that reading as last known with its original time until a new reading arrives, with no maximum age. The same percentages and reset times were already in the App Group projection. Cursor has no quota reading, so it has no entry.
```

In `docs/privacy.md`, replace

```markdown
never kept. It discards the rest without logging or storing it. It reads no Claude Keychain item
```

with

```markdown
never kept. It discards the rest without logging or storing it; of the report, only each window's used percent and reset time are kept on disk, in the last-readings file described above (prepared 2026-11-30, not yet released). It reads no Claude Keychain item
```

- [ ] **Step 2: Update `README.md`**

In `README.md`, replace

```markdown
Usage and quota are independent refresh streams; a failure in one does not replace a previously valid value with zero.
```

with

```markdown
Usage and quota are independent refresh streams; a failure in one does not replace a previously valid value with zero.

Prepared and not yet released: the last successful Claude and Codex quota reading is kept in a private local file and shown again after Needlbar restarts, with its original checked time, until a new reading arrives. Claude shows it as **Last known**, Codex with the **Stale** label, and the widget with "Last checked" and then "Awaiting fresh reading" once the shown limit has reset. There is no maximum age. The menu bar shows the restored percent without a label, as it does for any last-known value. With automatic Claude checks off, the Claude value stays as last known until **Check now**. The released build still starts with no quota value. See [docs/privacy.md](docs/privacy.md) for what the file holds.
```

- [ ] **Step 3: Update the provider documents**

In `docs/providers/claude.md`, replace

```markdown
- **Freshness:** a reading is current for 20 minutes, then **Last known**. A failed run shows **Last
  known** at once. Status-line readings keep their own 15-minute recency and 24-hour maximum age.
```

with

```markdown
- **Freshness:** a reading is current for 20 minutes, then **Last known**. A failed run shows **Last
  known** at once. Status-line readings keep their own 15-minute recency and 24-hour maximum age.
- **After a restart (prepared 2026-11-30, not released):** the last successful reading is kept in a
  private local file and shown at once as **Last known** with its original checked time, however
  recent it is, until the next run succeeds. It has no maximum age. A newer status-line reading
  still wins for Session and Weekly. In the table below, "Last known or none" is therefore "none"
  only before the first successful run on this Mac; after a relaunch it is "Last known". The widget
  shows "Last checked" with that time, and after a run that reports no plan usage, "Sign in to
  Claude Code" with it. `docs/privacy.md` lists what the file holds.
```

In `docs/providers/codex.md`, replace

```markdown
and discoverable. A quota verification failure does not erase a previous valid snapshot.
```

with

```markdown
and discoverable. A quota verification failure does not erase a previous valid snapshot.

After a restart (prepared 2026-11-30, not released), Needlbar shows the last successful Codex quota
reading from its private last-readings file, with the **Stale** label, until the quota check at
startup replaces it, normally within seconds. If that check fails, the reading stays as the last
valid snapshot, as in a running app: "Last known or none" is "none" only before the first successful
check on this Mac. The file keeps each window's used percent and reset time and no title, so a
restored window shows its default title (**Primary**, **Secondary**) until the next successful
check. `docs/privacy.md` lists what the file holds.
```

- [ ] **Step 4: Update `docs/HANDOFF.md`**

In `docs/HANDOFF.md`, replace

```markdown
each launch starts with no Claude value until **Check now**, and Claude quota alerts fire only from
```

with

```markdown
each launch starts with no Claude value until **Check now** (*superseded 2026-11-30, prepared, not released:* it starts with the last reading shown as last known; see "Last quota reading kept across relaunches" below), and Claude quota alerts fire only from
```

In `docs/HANDOFF.md`, replace

```markdown
## CI runners
```

with

```markdown
## Last quota reading kept across relaunches (2026-11-30, prepared, not released)

Design: `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md`. Plan:
`docs/superpowers/plans/2026-11-30-persist-last-quota-reading.md`. Before this change every launch
started with no quota value, and the widget publisher's first write blanked the widget's last
reading within milliseconds.

- **Saved.** `QuotaLastReadingPersister` (`Sources/NeedlbarCore/State`) watches the store as the
  widget publisher does and writes each provider's last successful quota reading to
  `~/Library/Application Support/Needlbar/quota-last-readings-v1.json` (folder 0700, file 0600,
  16 KiB cap, atomic). It holds the reading's time and each window's ID, used percent and reset
  time; no titles, reasons, status or status-line values. It writes only when a provider has a
  reading and the bytes changed, so a failure never writes and an empty file never replaces a
  saved one.
- **Restored.** The production lifecycle's first step, `restoreProductionQuota`, loads the file and
  calls `ProviderSnapshotStore.restoreQuota` before anything observes the store. The value keeps its
  time and reads as `.stale`; the alert revision does not move. A later failure keeps it and a
  success replaces it. Loading never throws: a missing, broken, oversized or other-version file, an
  unknown provider or window, and a time in the future are dropped.
- **Shown.** Claude: **Last known** in the popover, dashboard and Settings, even for a reading a
  minute old. Codex: the **Stale** label until its startup check. Widget: "Last checked", then
  "Awaiting fresh reading" after the reset, and "Sign in to Claude Code" after a signed-out check.
  Export: state `stale`. Alerts ignore it. The Claude schedule treats a restored reset like any
  shown reset, and while automatic checks are off nothing runs. No age limit (user decision,
  2026-11-30).
- **Not included.** The acceptance launch has neither the file nor the writer. Window titles are
  not saved, so a restored Codex window shows its default title until the next check.
- **Next change (user decision, 2026-11-30).** The open item above, "the menu bar and Overview show
  last-known values unlabelled", which now also covers a restored value: with automatic checks off
  the menu bar can show an old Claude percent until **Check now**.
- **Not yet seen on an installed build:** a quit and relaunch with the widget and the Claude row
  keeping the reading; Codex's **Stale** label before its startup check lands. After installing,
  stop the old widget process by its process ID first (STATUS, 2026-11-13). `.stale` is a quota
  status no production path produced before, so its rendering is first exercised here.

## CI runners
```

- [ ] **Step 5: Add the STATUS entry**

In `docs/STATUS.md`, replace

```markdown
# Needlbar Development Status

```

with

```markdown
# Needlbar Development Status

## 2026-11-30 Last quota reading kept across relaunches (prepared, not released)

- **Problem.** Quota readings lived only in memory. At launch the widget publisher wrote an empty
  projection before any check ran, so the widget showed "Quota unavailable" and the app's Claude row
  started empty. With automatic Claude checks off, the default, both stayed empty until **Check now**.
- **Decisions (user, 2026-11-30).** Keep the reading for the app rows and the widget, not the widget
  alone. No age limit: a restored reading behaves as in an app that never quit. Claude and Codex now,
  in a format keyed by provider. The menu bar stays as it is and shows a restored percent unlabelled;
  labelling last-known values in the menu bar and Overview is the next change.
- **Change.** A private file, `~/Library/Application Support/Needlbar/quota-last-readings-v1.json`
  (0600, 16 KiB cap), holds each provider's last successful reading: its time and each window's ID,
  used percent and reset time, and nothing else. A new first lifecycle step restores it into the
  store as a stale value with its original time before anything observes the store; a writer that
  starts and stops with the widget publisher saves each new successful reading. Claude shows **Last
  known**, Codex **Stale**, the widget "Last checked"; the export says `stale`; alerts ignore it.
  Design: `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md`; plan:
  `docs/superpowers/plans/2026-11-30-persist-last-quota-reading.md`.
- **Found while planning.** A time does not always survive seconds since 1970 exactly: about half
  of sub-second times come back less than a microsecond away. It is stable after that first trip,
  so the bytes on disk do not churn, and nothing compares the restored time for equality.
- **Not checked.** On an installed build: a quit and relaunch with the widget and the Claude row
  keeping the reading, and Codex's **Stale** label before its startup check. Nothing was installed,
  tagged or released.

```

- [ ] **Step 6: Update the roadmap backlog and the earlier spec**

In `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md`, replace

```markdown
- The widget loses its last value when the app restarts, because readings are kept in memory only.
```

with

```markdown
- The widget loses its last value when the app restarts, because readings are kept in memory only.
  *Done 2026-11-30 (prepared, not released):* the last reading is kept in a private file and
  restored at launch for the app rows and the widget
  (`docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md`).
- Next change (user decision, 2026-11-30): label last-known values in the menu bar and Overview,
  which show them unlabelled, including a value restored after a relaunch.
```

In `docs/superpowers/specs/2026-11-20-claude-plan-usage-unavailable-design.md`, replace

```markdown
- With no `/usage` success since launch (the store is in memory only), the widget shows "Quota
  unavailable" with no reason, even after a relaunch while signed out; the app row shows the reason.
```

with

```markdown
- With no `/usage` success since launch (the store is in memory only), the widget shows "Quota
  unavailable" with no reason, even after a relaunch while signed out; the app row shows the reason.
  *Amended 2026-11-30 (prepared, not released):* resolved once a reading has been stored. The last
  reading is restored at launch (`2026-11-30-persist-last-quota-reading-design.md`), so after a
  relaunch and a signed-out check the widget says "Sign in to Claude Code · <time>". Before any
  reading has ever been stored it still shows "Quota unavailable".
```

- [ ] **Step 7: Check the documentation contracts**

Run:

```bash
git diff -U0 -- README.md | /usr/bin/grep '^+' | /usr/bin/grep -c -e '0\.3\.1[0-9]'
git diff -- docs/STATUS.md | /usr/bin/grep '^+' | /usr/bin/grep -c -e 'releases/tag/' -e 'report 0\.3\.'
bash scripts/tests/notarize-app-tests.sh 2>&1 | tail -n 1
```

Expected: `0`, `0`, then `notarize-app shell contracts passed`. That script uses fake tools throughout; it signs, notarizes and launches nothing.

- [ ] **Step 8: Commit**

```bash
git add README.md docs/privacy.md docs/providers/claude.md docs/providers/codex.md docs/HANDOFF.md docs/STATUS.md \
  docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md \
  docs/superpowers/specs/2026-11-20-claude-plan-usage-unavailable-design.md
git commit -m "docs: record the last quota reading kept across relaunches" \
  -m "Privacy names the new file, what it holds and what it leaves out. README, the provider documents, HANDOFF and a STATUS entry describe the behaviour as prepared, not released. The roadmap backlog line is marked done and labelling last-known values in the menu bar and Overview is recorded as the next change. The 2026-11-20 spec's relaunch risk carries a dated amendment." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Verification

**Files:** none changed.

**Interfaces:** consumes the branch after Task 7; produces logs and a list for the user.

- [ ] **Step 1: Run the full project gate**

Run:

```bash
bash -c 'command -v rg' || { echo "no rg on PATH: the search guard cannot run; stop and ask"; exit 1; }
make test > "${TMPDIR:-/tmp}/needlbar-make-test.log" 2>&1; echo "make exit $?"
tail -n 1 "${TMPDIR:-/tmp}/needlbar-make-test.log"
/usr/bin/grep -c '✘' "${TMPDIR:-/tmp}/needlbar-make-test.log"
```

Expected: a path to `rg`; `make exit 0`; the last line `notarize-app shell contracts passed`; a count of `0`. The run takes well over ten minutes; give it a timeout of at least thirty. It includes the Rust tests, the whole Swift suite, the widget search guard, `package-test` and `notarize-test`, which are script tests with fake tools. It does not run `make package` or `make smoke`, and this plan runs neither.

- [ ] **Step 2: Run the acceptance build's tests**

Run:

```bash
make acceptance-test ACCEPTANCE_TEST_FILTER='"AcceptanceFixtureTests|AppDelegateLifecycleTests|QuotaLastReadingPersistenceTests"' > "${TMPDIR:-/tmp}/needlbar-acceptance.log" 2>&1; echo "acceptance exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-acceptance.log"
```

Expected: `acceptance exit 0` and `✔ Test run with 16 tests in 3 suites passed`.

- [ ] **Step 3: Check that nothing outside the plan changed**

Run:

```bash
git status --short
git diff --stat 17322cd -- WidgetExtension Sources/NeedlbarWidgetSupport crates Sources/CNeedlbar | tail -n 1
/usr/bin/grep -rn 'quota-last-readings' Sources | /usr/bin/grep -v 'QuotaLastReadingFileStore.swift'
ls dist 2>/dev/null; echo "dist exit $?"
```

Expected: `git status` shows no modified tracked file, only untracked paths that were there before Task 1, if any; the `git diff --stat` prints nothing (no widget, widget-support, Rust or bridge-header change); the `grep` prints nothing (the file name is written in one place); `dist exit 1` or `dist exit 2` (no `dist/` folder, because nothing was packaged). If `dist/` exists, it predates this plan: tell the user and do not open it.

- [ ] **Step 4: Report, and hand the user the manual checks**

Report the exact diff (`git log --oneline 17322cd..HEAD` and `git diff --stat 17322cd`) and the outputs of Steps 1 to 3. Nothing was installed. Installing a build to try this needs the user's separate request, and after any packaging the repository copy must be unregistered and `dist/` deleted (AGENTS.md).

Manual checks for the user, on an installed build of this branch:

1. **A reading exists.** Choose **Check now** for Claude and let Codex refresh. In Terminal, `ls -l ~/Library/Application\ Support/Needlbar/quota-last-readings-v1.json` shows `-rw-------`. Opening the file shows only `schemaVersion`, provider names, window IDs, percentages and times.
2. **Quit and relaunch.** The widget keeps its figures; the Claude column says "Last checked" with the earlier time instead of "Quota unavailable". The dashboard's Claude row and Settings show **Last known** with that time. The menu bar shows the percent with no label (the next change).
3. **Automatic checks off.** The Claude value stays as last known until **Check now**; after it, the value is current again.
4. **Codex, by eye.** Right after launch the Codex row may show **Stale** for a moment before its startup check lands. To hold it there, relaunch with Wi-Fi off: the row keeps the last value; turn Wi-Fi on and it refreshes. Its window titles read "Primary" and "Secondary" until then.
5. **After the shown reset passes** with no new reading, the widget column dims and says "Awaiting fresh reading".
6. **If the widget looks unchanged,** the old widget process is still running: stop it by its process ID and check its executable before judging (STATUS, 2026-11-13).

---

## Self-Review

**Spec coverage.**

| Spec | Where |
|---|---|
| §2 app and widget | Tasks 3 to 5; Task 6 widget and app tests |
| §2 no age limit | No age check anywhere; `theWidgetShowsLastCheckedAndThenAwaitsAFreshReadingAfterTheReset` |
| §2 providers, format keyed by provider | Task 1 (`anUnknownProviderKeyIsSkippedAndTheOthersAreKept`) |
| §2 menu bar unchanged | Task 6 (`theMenuBarShowsTheRestoredPercentUnlabelled`); Task 7 records the next change |
| §3 file, permissions, atomic write, cap | Task 2 |
| §3 format, sorted keys, seconds since 1970, new name for a later format | Task 1 (`theBytesAreTheDocumentedFormatWithSortedKeysAndNoTitle`), Task 2 (`fileName`) |
| §3 stored and not stored, titles from a table | Task 1 |
| §3 Cursor not excluded by code | Task 1 (`nothingToSaveGivesNoBytes`: no table rows, so no entry); Task 5 (`cursor.quota == nil`) |
| §3 writes | Task 4 |
| §3 loading never throws, every drop rule | Tasks 1 and 2 |
| §4 when, lifecycle order | Task 5 (`productionLifecycleStartsAndStopsSystemMetricsBeforeMenuTeardown` with `quota.restore` first) |
| §4 store semantics | Task 3 |
| §4 persister starts and stops with the publisher, both stop paths | Task 5, replacements 5, 7 and 8 |
| §4 afterwards | Task 3 (`aFailureAfterRestoreKeepsTheValueAndTimeAsInSession`, `aSuccessAfterRestoreReplacesEverything`) |
| §4 acceptance launch | Task 5 (`anAcceptanceLaunchHasNoSavedQuotaReadings`) |
| §5 every row | Task 6 table |
| §5 amendment to the 2026-11-20 spec | Task 6 (`aSignedOutCheckAfterARelaunchGivesTheWidgetItsSignInCaption`), Task 7 Step 6 |
| §6 trade-offs | Task 6 (`aRestoredReadingIsLastKnownEvenAMinuteAfterItWasTaken`, the Codex test); Task 7; Task 8 manual check 4 |
| §7 testing | Tasks 1 to 6; Task 8 manual checks |
| §8 documentation | Task 7 |

**Where this plan differs from the spec's wording.**

- "A time round-trips exactly" is not exactly true (Decisions 1). The format is unchanged and the difference has no effect.
- §7 says "schedule (off: no run)". The tests are at the schedule value, not the coordinator (Decisions 7); the existing `withAutomaticRunsOffNothingRunsOverManyTicks` already covers the coordinator's tick with runs off.
- The spec does not say what a duplicated ID drops; this plan drops every copy (Decisions 2).

**Placeholders.** None: every step has its full code, text and command.

**Names and types.** `QuotaLastReading`, `QuotaWindowTitles.title(for:provider:)`, `QuotaLastReadingCodec.encode(_:)` and `.decode(_:now:)`, `QuotaLastReadingFileStore.load(now:)` and `.write(_:)`, `QuotaLastReadingPersister.start(observing:)`, `.stop()` and `.persist(_:)`, `ProviderSnapshotStore.restoreQuota(_:for:lastSuccessfulAt:)`, `QuotaLastReadingPersistence.make(for:file:)` and `.restore(into:now:)`, and `restoreProductionQuota()` are spelled the same in every task that defines or uses them.
