import AppKit
import Foundation
import Testing
@testable import NeedlbarApp

// The notice window itself. It is built but never put on screen: the controller's
// `show` step is replaced, so nothing is ordered front or activated.
@Suite("InstallLocationNoticeWindow", .serialized, .timeLimit(.minutes(1)))
@MainActor
struct InstallLocationNoticeWindowTests {
    @Test func theWindowOffersQuitAndNotNowWithNotNowAsTheDefaultButton() throws {
        _ = NSApplication.shared
        var answers: [InstallLocationNoticeAnswer] = []
        let windows = InstallLocationNoticeWindowController(show: { _ in })
        windows.present(location: .elsewhere(installedCopyExists: false)) { answers.append($0) }
        let window = try #require(windows.window)
        let content = try #require(window.contentView)
        let buttons = Self.buttons(in: content)
        #expect(buttons.map(\.title) == ["Quit and Show in Finder", "Not Now"])
        #expect(buttons.filter { $0.keyEquivalent == "\r" }.map(\.title) == ["Not Now"], "Return must not quit")
        let notNow = try #require(buttons.first { $0.title == "Not Now" })
        #expect(window.initialFirstResponder === notNow, "Space with keyboard navigation must not quit")
        let copy = try #require(InstallLocationNoticeCopy.content(for: .elsewhere(installedCopyExists: false)))
        #expect(Self.labels(in: content) == [copy.title, copy.body])

        try #require(buttons.first { $0.title == "Quit and Show in Finder" }).performClick(nil)
        #expect(answers == [.quit], "closing for a quit is not counted as Not Now")
        #expect(windows.window == nil)

        windows.present(location: .elsewhere(installedCopyExists: false)) { answers.append($0) }
        let again = try #require(windows.window?.contentView)
        try #require(Self.buttons(in: again).first { $0.title == "Not Now" }).performClick(nil)
        #expect(answers == [.quit, .notNow])
    }

    @Test func theTranslocatedAndDuplicateVariantsUseTheirOwnCopy() throws {
        _ = NSApplication.shared
        let windows = InstallLocationNoticeWindowController(show: { _ in })
        windows.present(location: .translocated) { _ in }
        let translocated = try #require(windows.window?.contentView)
        #expect(Self.buttons(in: translocated).map(\.title) == ["Quit Needlbar", "Not Now"])
        windows.close()

        windows.present(location: .elsewhere(installedCopyExists: true)) { _ in }
        let duplicate = try #require(windows.window?.contentView)
        #expect(Self.labels(in: duplicate).first == "Another Needlbar is in Applications")
        #expect(Self.buttons(in: duplicate).map(\.title) == ["Quit and Show in Finder", "Not Now"])
    }

    @Test func theWindowReportsAUserCloseAsNotNowAndAnAppCloseAsNothing() throws {
        _ = NSApplication.shared
        var answers: [InstallLocationNoticeAnswer] = []
        var shown = 0
        let windows = InstallLocationNoticeWindowController(show: { _ in shown += 1 })
        windows.present(location: .translocated) { answers.append($0) }
        windows.present(location: .translocated) { answers.append($0) }
        #expect(shown == 1)
        let window = try #require(windows.window)
        #expect(window.styleMask.contains(.closable))
        #expect(!window.isReleasedWhenClosed)

        window.close()
        #expect(answers == [.notNow])
        #expect(windows.window == nil)

        windows.present(location: .translocated) { answers.append($0) }
        windows.close()
        #expect(answers == [.notNow])
        #expect(windows.window == nil)
        #expect(shown == 2)
    }

    private static func buttons(in view: NSView) -> [NSButton] {
        if let button = view as? NSButton { return [button] }
        return view.subviews.flatMap { buttons(in: $0) }
    }

    private static func labels(in view: NSView) -> [String] {
        if let field = view as? NSTextField { return [field.stringValue] }
        return view.subviews.flatMap { labels(in: $0) }
    }
}
