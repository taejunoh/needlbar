import AppKit
@testable import NeedlbarApp

/// Stands in for how the app puts a window on screen. A controller built with `show` records the
/// request, and no window is ordered front and the app is not activated.
@MainActor
final class WindowPresentationRecorder {
    private(set) var presented: [NSWindowController] = []

    var show: WindowPresentation.Show {
        { [self] controller in presented.append(controller) }
    }
}
