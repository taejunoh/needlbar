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
