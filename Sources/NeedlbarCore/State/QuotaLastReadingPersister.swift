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
