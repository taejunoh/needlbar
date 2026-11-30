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
