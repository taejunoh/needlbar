import AppKit
import Foundation

/// Where this copy of Needlbar runs from (spec 2026-12-09). Guide only: Needlbar
/// never moves, copies or deletes its own bundle.
enum InstallLocation: Equatable, Sendable {
    /// The executable is not inside an `.app` (for example `swift run`).
    case notAppBundle
    /// macOS runs a temporary copy, for example straight from Downloads.
    case translocated
    /// In `/Applications` or `~/Applications`, subfolders included.
    case installed
    /// Anywhere else. The flag says whether `Needlbar.app` also sits in an Applications folder.
    case elsewhere(installedCopyExists: Bool)

    /// The first matching rule wins. Symlinks are resolved and components compare
    /// case-insensitively, so `/ApplicationsOld/Needlbar.app` is not `.installed`.
    static func classify(
        bundleURL: URL,
        homeDirectory: URL,
        fileExists: (String) -> Bool,
        resolve: (URL) -> URL = InstallLocation.resolved
    ) -> InstallLocation {
        let bundle = resolved(bundleURL)
        guard bundle.lastPathComponent.lowercased().hasSuffix(".app") else { return .notAppBundle }
        let bundleComponents = lowercasedComponents(bundle)
        if bundleComponents.contains("apptranslocation") { return .translocated }
        let systemApplications = ["/", "applications"]
        let homeApplications = lowercasedComponents(resolved(homeDirectory)) + ["applications"]
        if bundleComponents.starts(with: systemApplications) || bundleComponents.starts(with: homeApplications) {
            return .installed
        }
        // A candidate that resolves to this very bundle (a symlink to it) is not another copy.
        let ownPath = bundle.path.lowercased()
        let candidates: [String] = installedCopyPaths(homeDirectory: homeDirectory)
        let otherCopyExists = candidates.contains { candidate in
            fileExists(candidate) && resolve(URL(fileURLWithPath: candidate)).path.lowercased() != ownPath
        }
        return .elsewhere(installedCopyExists: otherCopyExists)
    }

    /// This process, as the Settings line and the notice see it. `swift run` and
    /// `swift test` have no `.app`, so they classify as `.notAppBundle`.
    static func current() -> InstallLocation {
        classify(
            bundleURL: Bundle.main.bundleURL,
            homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
            fileExists: { FileManager.default.fileExists(atPath: $0) }
        )
    }

    /// Symlinks resolved and the path standardized.
    static func resolved(_ url: URL) -> URL {
        url.resolvingSymlinksInPath().standardizedFileURL
    }

    private static func lowercasedComponents(_ url: URL) -> [String] {
        url.pathComponents.map { $0.lowercased() }
    }

    private static func installedCopyPaths(homeDirectory: URL) -> [String] {
        let system = "/Applications/Needlbar.app"
        let user = resolved(homeDirectory).appendingPathComponent("Applications/Needlbar.app").path
        return [system, user]
    }
}

/// The once-per-location rule (spec 2026-12-09, "Showing the notice").
enum InstallLocationNotice {
    static let dismissedLocationKey = "needlbar.installLocation.noticeDismissedLocation"

    /// `nil` for the locations that never show the notice. The translocated path
    /// is random per launch, so it is one constant. Including the case means a
    /// copy dismissed while alone shows the duplicate notice once another copy
    /// appears in Applications.
    static func locationKey(location: InstallLocation, bundleURL: URL) -> String? {
        switch location {
        case .installed, .notAppBundle:
            return nil
        case .translocated:
            return "translocated"
        case let .elsewhere(installedCopyExists):
            let path = InstallLocation.resolved(bundleURL).path
            return (installedCopyExists ? "duplicate:" : "elsewhere:") + path
        }
    }

    static func shouldShow(
        location: InstallLocation,
        bundleURL: URL,
        dismissedLocation: String?,
        smokeRun: Bool
    ) -> Bool {
        guard !smokeRun, let key = locationKey(location: location, bundleURL: bundleURL) else { return false }
        return dismissedLocation != key
    }
}

/// The window's copy, one text per case.
enum InstallLocationNoticeCopy {
    struct Content: Equatable {
        let title: String
        let body: String
        let quitTitle: String
    }

    static let notNow = "Not now"

    static func content(for location: InstallLocation) -> Content? {
        switch location {
        case .installed, .notAppBundle:
            return nil
        case .translocated:
            return Content(
                title: "Move Needlbar to Applications",
                body: "macOS is running a temporary copy of Needlbar. Quit, drag Needlbar into the Applications folder in Finder, and open it from there.",
                quitTitle: "Quit Needlbar")
        case .elsewhere(installedCopyExists: false):
            return Content(
                title: "Move Needlbar to Applications",
                body: "Needlbar works best from the Applications folder. From here, Spotlight and the widget may not find it. Quit, drag Needlbar into Applications, and open it from there.",
                quitTitle: "Quit and show in Finder")
        case .elsewhere(installedCopyExists: true):
            return Content(
                title: "Another Needlbar is in Applications",
                body: "Needlbar is also in your Applications folder. Quit, delete this copy, and open the one in Applications. Two copies can make the widget use the wrong one.",
                quitTitle: "Quit and show in Finder")
        }
    }
}

/// The quiet line on the Layout page of Settings, shown while the location is
/// not OK, whether or not the notice was dismissed.
struct InstallLocationSettingsLine: Equatable {
    static let revealTitle = "Show in Finder"

    let text = "Needlbar is not in the Applications folder, so Spotlight may not find it."
    /// A translocated bundle sits on a read-only mount, so there is nothing to reveal.
    let showsReveal: Bool

    init?(location: InstallLocation) {
        switch location {
        case .installed, .notAppBundle: return nil
        case .translocated: showsReveal = false
        case .elsewhere: showsReveal = true
        }
    }
}

enum InstallLocationNoticeAnswer: Equatable, Sendable {
    case quit
    case notNow
}

@MainActor
protocol InstallLocationNoticePresenting: AnyObject {
    /// Shows the window. `onAnswer` is called at most once: for a button, or for
    /// the user closing the window, which counts as `.notNow`.
    func present(location: InstallLocation, onAnswer: @escaping @MainActor (InstallLocationNoticeAnswer) -> Void)
    /// Closes the window without calling `onAnswer`.
    func close()
}

/// Shows the notice once per location. The dismissal is recorded on `Not Now` or
/// closing the window, not when the window appears and not on Quit.
@MainActor
final class InstallLocationNoticeController {
    private let defaults: UserDefaults
    private let bundleURL: URL
    private let homeDirectory: URL
    private let fileExists: (String) -> Bool
    private let presenter: any InstallLocationNoticePresenting
    private let smokeRun: @MainActor () -> Bool
    private let reveal: @MainActor (URL) -> Void
    private let terminate: @MainActor () -> Void
    private var isPresented = false

    init(
        defaults: UserDefaults,
        bundleURL: URL,
        homeDirectory: URL,
        fileExists: @escaping (String) -> Bool,
        presenter: any InstallLocationNoticePresenting,
        smokeRun: @escaping @MainActor () -> Bool,
        reveal: @escaping @MainActor (URL) -> Void,
        terminate: @escaping @MainActor () -> Void
    ) {
        self.defaults = defaults
        self.bundleURL = bundleURL
        self.homeDirectory = homeDirectory
        self.fileExists = fileExists
        self.presenter = presenter
        self.smokeRun = smokeRun
        self.reveal = reveal
        self.terminate = terminate
    }

    /// `completion` runs exactly once: at once when no notice shows, or on `Not Now`
    /// or closing the window. On Quit it does not run.
    func presentIfNeeded(completion: @escaping @MainActor () -> Void) {
        guard !isPresented else { return }
        let location = InstallLocation.classify(
            bundleURL: bundleURL, homeDirectory: homeDirectory, fileExists: fileExists)
        let dismissed = defaults.string(forKey: InstallLocationNotice.dismissedLocationKey)
        guard InstallLocationNotice.shouldShow(
            location: location, bundleURL: bundleURL, dismissedLocation: dismissed, smokeRun: smokeRun()
        ) else {
            completion()
            return
        }
        isPresented = true
        presenter.present(location: location) { [weak self] answer in
            guard let self, self.isPresented else { return }
            self.isPresented = false
            switch answer {
            case .notNow:
                if let key = InstallLocationNotice.locationKey(location: location, bundleURL: self.bundleURL) {
                    self.defaults.set(key, forKey: InstallLocationNotice.dismissedLocationKey)
                }
                completion()
            case .quit:
                // Nothing is recorded: if termination is denied the notice shows again next launch.
                if case .elsewhere = location { self.reveal(self.bundleURL) }
                self.terminate()
            }
        }
    }
}
