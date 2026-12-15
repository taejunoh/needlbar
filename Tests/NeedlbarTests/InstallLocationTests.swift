import Foundation
import Testing
@testable import NeedlbarApp

// Where the app runs from: the classifier, the once-per-location rule, the copy
// and the controller, driven through a fake presenter. No window is built here and
// nothing touches the real filesystem or terminates the test process.
@Suite("InstallLocation", .serialized, .mainActorHangGuard)
@MainActor
struct InstallLocationTests {
    private static let home = URL(fileURLWithPath: "/Users/tester")

    private static func classify(_ path: String, installedCopyExists: Bool = false) -> InstallLocation {
        InstallLocation.classify(
            bundleURL: URL(fileURLWithPath: path),
            homeDirectory: home,
            fileExists: { _ in installedCopyExists }
        )
    }

    // MARK: - The classifier

    @Test func theClassifierSortsEachPathByItsRule() {
        struct Row {
            let path: String
            let expected: InstallLocation
        }
        let rows: [Row] = [
            Row(path: "/Applications/Needlbar.app", expected: .installed),
            Row(path: "/Applications/Utilities/Needlbar.app", expected: .installed),
            Row(path: "/Users/tester/Applications/x/Needlbar.app", expected: .installed),
            Row(path: "/Users/tester/Downloads/Needlbar.app", expected: .elsewhere(installedCopyExists: false)),
            Row(
                path: "/private/var/folders/ab/T/AppTranslocation/UUID/d/Needlbar.app",
                expected: .translocated),
            Row(path: "/ApplicationsOld/Needlbar.app", expected: .elsewhere(installedCopyExists: false)),
            Row(path: "/Users/tester/Developer/.build/debug/Needlbar", expected: .notAppBundle),
            Row(path: "/applications/Needlbar.app", expected: .installed),
        ]
        for row in rows {
            #expect(Self.classify(row.path) == row.expected, "\(row.path)")
        }
    }

    @Test func aCopyOutsideApplicationsKnowsWhetherAnInstalledCopyExists() {
        #expect(
            Self.classify("/Users/tester/Downloads/Needlbar.app", installedCopyExists: true)
                == .elsewhere(installedCopyExists: true))
        #expect(
            Self.classify("/Users/tester/Downloads/Needlbar.app", installedCopyExists: false)
                == .elsewhere(installedCopyExists: false))
        var asked: [String] = []
        _ = InstallLocation.classify(
            bundleURL: URL(fileURLWithPath: "/Users/tester/Downloads/Needlbar.app"),
            homeDirectory: Self.home,
            fileExists: { asked.append($0); return false }
        )
        #expect(asked.sorted() == ["/Applications/Needlbar.app", "/Users/tester/Applications/Needlbar.app"])
    }

    @Test func aSymlinkToThisBundleInApplicationsIsNotAnotherCopy() {
        let bundle = "/Users/tester/Downloads/Needlbar.app"
        func classify(linkTarget: String) -> InstallLocation {
            InstallLocation.classify(
                bundleURL: URL(fileURLWithPath: bundle),
                homeDirectory: Self.home,
                fileExists: { $0 == "/Applications/Needlbar.app" },
                resolve: { url in
                    url.path == "/Applications/Needlbar.app" ? URL(fileURLWithPath: linkTarget) : url
                }
            )
        }
        // /Applications/Needlbar.app is a link to the running bundle: the only copy.
        #expect(classify(linkTarget: bundle) == .elsewhere(installedCopyExists: false))
        // A link to some other bundle is a real second copy.
        #expect(classify(linkTarget: "/Users/tester/Other/Needlbar.app") == .elsewhere(installedCopyExists: true))
    }

    @Test func aTranslocatedPathWinsOverAnApplicationsPrefix() {
        #expect(Self.classify("/Applications/AppTranslocation/x/Needlbar.app") == .translocated)
        #expect(Self.classify("/Users/tester/Downloads/Needlbar") == .notAppBundle)
    }

    // MARK: - The once-per-location rule

    private static let downloads = URL(fileURLWithPath: "/Users/tester/Downloads/Needlbar.app")

    private static func shouldShow(
        _ location: InstallLocation, dismissed: String?, smokeRun: Bool = false
    ) -> Bool {
        InstallLocationNotice.shouldShow(
            location: location, bundleURL: downloads, dismissedLocation: dismissed, smokeRun: smokeRun)
    }

    @Test func theKeyNamesTheCaseAndThePath() {
        #expect(InstallLocationNotice.dismissedLocationKey == "needlbar.installLocation.noticeDismissedLocation")
        #expect(
            InstallLocationNotice.locationKey(location: .elsewhere(installedCopyExists: false), bundleURL: Self.downloads)
                == "elsewhere:/Users/tester/Downloads/Needlbar.app")
        #expect(
            InstallLocationNotice.locationKey(location: .elsewhere(installedCopyExists: true), bundleURL: Self.downloads)
                == "duplicate:/Users/tester/Downloads/Needlbar.app")
        #expect(InstallLocationNotice.locationKey(location: .translocated, bundleURL: Self.downloads) == "translocated")
        #expect(InstallLocationNotice.locationKey(location: .installed, bundleURL: Self.downloads) == nil)
        #expect(InstallLocationNotice.locationKey(location: .notAppBundle, bundleURL: Self.downloads) == nil)
    }

    @Test func theNoticeShowsOnlyWhenTheLocationIsNewAndNotASmokeRun() {
        let alone = InstallLocation.elsewhere(installedCopyExists: false)
        #expect(!Self.shouldShow(alone, dismissed: nil, smokeRun: true))
        #expect(!Self.shouldShow(.installed, dismissed: nil))
        #expect(!Self.shouldShow(.notAppBundle, dismissed: nil))
        #expect(Self.shouldShow(alone, dismissed: nil))
        #expect(!Self.shouldShow(alone, dismissed: "elsewhere:/Users/tester/Downloads/Needlbar.app"))
        #expect(Self.shouldShow(alone, dismissed: "elsewhere:/Users/tester/Desktop/Needlbar.app"))
        #expect(!Self.shouldShow(.translocated, dismissed: "translocated"))
        #expect(Self.shouldShow(.translocated, dismissed: nil))
        // Dismissed while alone, then another copy appears in Applications.
        #expect(
            Self.shouldShow(
                .elsewhere(installedCopyExists: true), dismissed: "elsewhere:/Users/tester/Downloads/Needlbar.app"))
    }

    // MARK: - The copy

    @Test func theCopyIsTheApprovedText() throws {
        let alone = try #require(InstallLocationNoticeCopy.content(for: .elsewhere(installedCopyExists: false)))
        #expect(alone.title == "Move Needlbar to Applications")
        #expect(alone.body == "Needlbar works best from the Applications folder. From here, Spotlight and the widget may not find it. Quit, drag Needlbar into Applications, and open it from there.")
        #expect(alone.quitTitle == "Quit and show in Finder")
        let duplicate = try #require(InstallLocationNoticeCopy.content(for: .elsewhere(installedCopyExists: true)))
        #expect(duplicate.title == "Another Needlbar is in Applications")
        #expect(duplicate.body == "Needlbar is also in your Applications folder. Quit, delete this copy, and open the one in Applications. Two copies can make the widget use the wrong one.")
        #expect(duplicate.quitTitle == "Quit and show in Finder")
        let translocated = try #require(InstallLocationNoticeCopy.content(for: .translocated))
        #expect(translocated.title == "Move Needlbar to Applications")
        #expect(translocated.body == "macOS is running a temporary copy of Needlbar. Quit, drag Needlbar into the Applications folder in Finder, and open it from there.")
        #expect(translocated.quitTitle == "Quit Needlbar")
        #expect(InstallLocationNoticeCopy.content(for: .installed) == nil)
        #expect(InstallLocationNoticeCopy.content(for: .notAppBundle) == nil)
        #expect(InstallLocationNoticeCopy.notNow == "Not now")
    }

    @Test func theSettingsLineShowsOnlyWhileTheLocationIsNotOK() {
        #expect(InstallLocationSettingsLine(location: .installed) == nil)
        #expect(InstallLocationSettingsLine(location: .notAppBundle) == nil)
        let elsewhere = InstallLocationSettingsLine(location: .elsewhere(installedCopyExists: false))
        #expect(elsewhere?.text == "Needlbar is not in the Applications folder, so Spotlight may not find it.")
        #expect(elsewhere?.showsReveal == true)
        #expect(InstallLocationSettingsLine(location: .elsewhere(installedCopyExists: true))?.showsReveal == true)
        let translocated = InstallLocationSettingsLine(location: .translocated)
        #expect(translocated?.text == elsewhere?.text)
        #expect(translocated?.showsReveal == false)
        #expect(InstallLocationSettingsLine.revealTitle == "Show in Finder")
    }

    // MARK: - The controller

    @Test func notNowRecordsTheKeyAndCompletesOnce() throws {
        let fixture = try Fixture()
        defer { fixture.tearDown() }
        fixture.present()
        #expect(fixture.presenter.presentCount == 1)
        #expect(fixture.presenter.locations == [.elsewhere(installedCopyExists: false)])
        #expect(fixture.completions == 0, "waits for the answer")
        #expect(fixture.recorded == nil, "appearing records nothing")

        fixture.presenter.answer(.notNow)
        fixture.presenter.answer(.notNow)
        #expect(fixture.recorded == "elsewhere:/Users/tester/Downloads/Needlbar.app")
        #expect(fixture.completions == 1)
        #expect(fixture.revealed.isEmpty && fixture.terminations == 0)

        // The next launch from the same place: not shown, completion runs at once.
        let nextLaunch = try Fixture(sharing: fixture)
        nextLaunch.present()
        #expect(nextLaunch.presenter.presentCount == 0)
        #expect(nextLaunch.completions == 1)
    }

    @Test func quitRevealsThisBundleThenTerminatesAndRecordsNothing() throws {
        let fixture = try Fixture()
        defer { fixture.tearDown() }
        fixture.present()
        fixture.presenter.answer(.quit)
        #expect(fixture.revealed == [Fixture.bundleURL])
        #expect(fixture.terminations == 1)
        #expect(fixture.events == ["reveal", "terminate"])
        #expect(fixture.recorded == nil)
        #expect(fixture.completions == 0, "the next launch asks again")
    }

    @Test func quitFromATranslocatedCopyOnlyTerminates() throws {
        let fixture = try Fixture(bundlePath: "/private/var/folders/ab/T/AppTranslocation/UUID/d/Needlbar.app")
        defer { fixture.tearDown() }
        fixture.present()
        #expect(fixture.presenter.locations == [.translocated])
        fixture.presenter.answer(.quit)
        #expect(fixture.revealed.isEmpty)
        #expect(fixture.terminations == 1)
        #expect(fixture.recorded == nil)
        #expect(fixture.completions == 0)
    }

    @Test func aDuplicateIsShownAgainAfterTheAloneCopyWasDismissed() throws {
        let fixture = try Fixture()
        defer { fixture.tearDown() }
        fixture.present()
        fixture.presenter.answer(.notNow)

        let duplicate = try Fixture(installedCopyExists: true, sharing: fixture)
        duplicate.present()
        #expect(duplicate.presenter.locations == [.elsewhere(installedCopyExists: true)])
        #expect(duplicate.completions == 0)
        duplicate.presenter.answer(.notNow)
        #expect(duplicate.recorded == "duplicate:/Users/tester/Downloads/Needlbar.app")
        #expect(duplicate.completions == 1)
    }

    @Test func itIsNotShownFromApplicationsOrOnASmokeRunAndCompletesImmediately() throws {
        let installed = try Fixture(bundlePath: "/Applications/Needlbar.app")
        defer { installed.tearDown() }
        installed.present()
        #expect(installed.presenter.presentCount == 0)
        #expect(installed.completions == 1)
        #expect(installed.recorded == nil)

        let smoke = try Fixture(smokeRun: true)
        defer { smoke.tearDown() }
        smoke.present()
        #expect(smoke.presenter.presentCount == 0)
        #expect(smoke.completions == 1)
        #expect(smoke.recorded == nil)

        let notApp = try Fixture(bundlePath: "/Users/tester/Developer/.build/debug/Needlbar")
        defer { notApp.tearDown() }
        notApp.present()
        #expect(notApp.presenter.presentCount == 0)
        #expect(notApp.completions == 1)
    }

    // MARK: - The order with the Claude question

    @Test func theClaudeQuestionWaitsForTheNoticeToComplete() throws {
        let fixture = try Fixture()
        defer { fixture.tearDown() }
        var claudePresentations = 0
        fixture.controller.presentIfNeeded { claudePresentations += 1 }
        #expect(fixture.presenter.presentCount == 1)
        #expect(claudePresentations == 0, "not before the notice is answered")
        fixture.presenter.answer(.notNow)
        #expect(claudePresentations == 1)

        // Quit: the Claude question waits for the next launch.
        let quitting = try Fixture()
        defer { quitting.tearDown() }
        var quitClaude = 0
        quitting.controller.presentIfNeeded { quitClaude += 1 }
        quitting.presenter.answer(.quit)
        #expect(quitClaude == 0)
    }
}

@MainActor
private final class FakePresenter: InstallLocationNoticePresenting {
    private(set) var presentCount = 0
    private(set) var locations: [InstallLocation] = []
    private var onAnswer: (@MainActor (InstallLocationNoticeAnswer) -> Void)?

    func present(location: InstallLocation, onAnswer: @escaping @MainActor (InstallLocationNoticeAnswer) -> Void) {
        presentCount += 1
        locations.append(location)
        self.onAnswer = onAnswer
    }

    func close() {}

    /// A button, or the user closing the window (which is "Not Now").
    func answer(_ answer: InstallLocationNoticeAnswer) { onAnswer?(answer) }
}

@MainActor
private final class Fixture {
    static let bundleURL = URL(fileURLWithPath: "/Users/tester/Downloads/Needlbar.app")

    let defaults: UserDefaults
    let presenter = FakePresenter()
    private(set) var completions = 0
    private(set) var revealed: [URL] = []
    private(set) var terminations = 0
    private(set) var events: [String] = []
    private(set) var controller: InstallLocationNoticeController!
    private let name: String

    /// `sharing` models the next launch: the same stored defaults, new objects.
    init(
        bundlePath: String = Fixture.bundleURL.path,
        installedCopyExists: Bool = false,
        smokeRun: Bool = false,
        sharing other: Fixture? = nil
    ) throws {
        if let other {
            name = other.name
            defaults = other.defaults
        } else {
            name = "InstallLocation.\(UUID().uuidString)"
            defaults = try #require(UserDefaults(suiteName: name))
        }
        controller = InstallLocationNoticeController(
            defaults: defaults,
            bundleURL: URL(fileURLWithPath: bundlePath),
            homeDirectory: URL(fileURLWithPath: "/Users/tester"),
            fileExists: { _ in installedCopyExists },
            presenter: presenter,
            smokeRun: { smokeRun },
            reveal: { [unowned self] url in
                self.revealed.append(url)
                self.events.append("reveal")
            },
            terminate: { [unowned self] in
                self.terminations += 1
                self.events.append("terminate")
            }
        )
    }

    var recorded: String? { defaults.string(forKey: "needlbar.installLocation.noticeDismissedLocation") }

    func present() { controller.presentIfNeeded { [unowned self] in self.completions += 1 } }

    func tearDown() { defaults.removePersistentDomain(forName: name) }
}
