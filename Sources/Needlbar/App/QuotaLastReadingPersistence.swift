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
