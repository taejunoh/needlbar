import AppKit

/// How a window controller's window reaches the screen. The windows that tests build take this
/// as a parameter, so a test passes a recorder and no window is ordered front or activated.
public enum WindowPresentation {
    public typealias Show = @MainActor (NSWindowController) -> Void

    /// What the app does: show the window, make it key, and activate the app for it.
    @MainActor
    public static func onScreen(_ controller: NSWindowController) {
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
        NSApp?.activate(ignoringOtherApps: true)
    }
}
