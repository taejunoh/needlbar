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
        #expect(try #require(controller.window).frameAutosaveName == name)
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

    @Test func theFixedWidthDoesNotChangeFittedFrame() {
        let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)
        let frame = NSRect(x: 100, y: 100, width: 720, height: 560)
        let fitted = SettingsWindowController.fittedFrame(frame, in: screen)
        #expect(fitted == frame)
    }
}
