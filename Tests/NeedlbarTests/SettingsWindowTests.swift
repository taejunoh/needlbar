import AppKit
import Foundation
import NeedlbarCore
import SwiftUI
import Testing
@testable import NeedlbarApp

// The Settings window's shape: close only, a fixed width, a remembered frame, and a title that
// follows the page. Nothing here shows the window.
@Suite("SettingsWindow", .serialized, .mainActorHangGuard)
@MainActor
struct SettingsWindowTests {
    private func controller(
        autosaveName: String? = nil
    ) throws -> (SettingsWindowController, cleanup: () -> Void) {
        let name = "SettingsWindow.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        let controller = SettingsWindowController(
            configuration: ModuleConfiguration(defaults: defaults),
            actions: SettingsActions(),
            notificationPreferences: preferences,
            notificationService: QuotaNotificationService(store: ProviderSnapshotStore(), preferences: preferences),
            openCursorSpending: {},
            frameAutosaveName: autosaveName)
        return (controller, {
            defaults.removePersistentDomain(forName: name)
            if let autosaveName {
                UserDefaults.standard.removeObject(forKey: "NSWindow Frame \(autosaveName)")
            }
        })
    }

    @Test func theWindowIsCloseOnlyWithATransparentTitleBarAndAFullSizeContentView() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        let window = try #require(controller.window)
        #expect(window.styleMask.contains([.titled, .closable, .resizable, .fullSizeContentView]))
        #expect(!window.styleMask.contains(.miniaturizable))
        #expect(window.titlebarAppearsTransparent)
        #expect(window.standardWindowButton(.zoomButton)?.isEnabled == false)
        #expect(!window.isReleasedWhenClosed)
        #expect(window.contentRect(forFrameRect: window.frame).size == NSSize(width: 720, height: 560))
    }

    @Test func theWidthIsFixedAndTheHeightRunsFromFourFortyUp() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        let window = try #require(controller.window)
        #expect(window.contentMinSize == NSSize(width: 720, height: 440))
        #expect(window.contentMaxSize.width == 720)
        #expect(window.contentMaxSize.height > 440)
    }

    @Test func theFrameIsSavedUnderTheNamedAutosaveName() throws {
        let defaultName = SettingsWindowController.frameAutosaveName
        #expect(defaultName == "NeedlbarSettingsWindow")
        let name = "SettingsWindowTest.\(UUID().uuidString)"
        let (controller, cleanup) = try controller(autosaveName: name)
        defer { cleanup() }
        #expect(controller.windowFrameAutosaveName == name)
        let windowName = try #require(controller.window).frameAutosaveName
        #expect(windowName == name, "the window has \"\(windowName)\"")
    }

    @Test func theTitleIsThePageAndFollowsIt() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        let window = try #require(controller.window)
        #expect(controller.selectedPage == .layout)
        #expect(window.title == "Menu Bar & Dashboard")
        for page in SettingsStudioPage.sidebarPages {
            controller.selectedPage = page
            #expect(window.title == page.title, "\(page)")
        }
        controller.selectedPage = .provider(.cursor)
        #expect(window.title == "Grok")
        controller.selectedPage = .data
        #expect(window.title == "Data & Privacy")
    }

    @Test func theSelectionOutlivesAnUpdateAndTheView() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        controller.selectedPage = .provider(.codex)
        controller.update(
            snapshot: .init(system: nil, providers: [], capturedAt: .distantPast, systemAvailability: [:]),
            configuration: .init())
        #expect(controller.selectedPage == .provider(.codex))
        #expect(controller.window?.title == "Codex")
    }

    @Test func theFirstShowCentresAndLaterShowsKeepTheUsersPosition() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        let window = try #require(controller.window)
        window.setFrameOrigin(NSPoint(x: 5, y: 5))
        controller.centerOnFirstShow()
        let centred = window.frame.origin
        #expect(centred != NSPoint(x: 5, y: 5), "the first show centres a window with no saved frame")
        // The user moves it; showing it again, as many times as it takes, leaves it there.
        let moved = NSPoint(x: centred.x + 37, y: centred.y - 53)
        window.setFrameOrigin(moved)
        for _ in 0..<3 {
            controller.centerOnFirstShow()
            #expect(window.frame.origin == moved)
        }
    }

    @Test func theWindowIsCentredOnlyWhenNoSavedFrameCameBack() throws {
        // With no autosave name nothing comes back: the first show centres.
        let (without, cleanupWithout) = try controller()
        defer { cleanupWithout() }
        #expect(without.needsCentering)
        without.centerOnFirstShow()
        #expect(!without.needsCentering, "and the flag is spent by the first centring")

        // A frame that did come back is the user's: the controller starts with the flag clear. The
        // restore itself is AppKit's `setFrameUsingName`; whether it finds a frame depends on the
        // test process's defaults and screens, so it is not asserted here.
        let name = "SettingsWindowTest.saved.\(UUID().uuidString)"
        defer { UserDefaults.standard.removeObject(forKey: "NSWindow Frame \(name)") }
        let (named, cleanupNamed) = try controller(autosaveName: name)
        defer { cleanupNamed() }
        let window = try #require(named.window)
        let restored = !named.needsCentering
        let before = window.frame.origin
        named.centerOnFirstShow()
        if restored {
            #expect(window.frame.origin == before, "a restored frame is never centred")
        } else {
            #expect(!named.needsCentering)
        }
    }

    @Test func theLimitsUseTheWholeVisibleHeightBecauseTheContentIsFullSize() throws {
        let (controller, cleanup) = try controller()
        defer { cleanup() }
        let window = try #require(controller.window)
        controller.fit(toVisibleFrame: NSRect(x: 0, y: 0, width: 1440, height: 900))
        #expect(window.contentMaxSize == NSSize(width: 720, height: 884), "900 less 8 pt top and bottom, no title bar subtracted")
        #expect(window.contentMinSize == NSSize(width: 720, height: 440))
        #expect(window.contentRect(forFrameRect: window.frame).height == window.frame.height, "a full-size content view")
        // A screen shorter than the window pulls the window down to it.
        controller.fit(toVisibleFrame: NSRect(x: 0, y: 0, width: 1280, height: 600))
        #expect(window.contentMaxSize.height == 584)
        #expect(window.frame.height <= 584)
        #expect(window.contentMinSize.height == 440)
    }

    @Test func theFixedWidthDoesNotChangeFittedFrame() {
        let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)
        let frame = NSRect(x: 100, y: 100, width: 720, height: 560)
        let fitted = SettingsWindowController.fittedFrame(frame, in: screen)
        #expect(fitted == frame)
    }
}
