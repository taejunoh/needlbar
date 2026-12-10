import AppKit

/// A small non-modal window, built like `ClaudeUsageOnboardingWindowController`.
/// Not `NSAlert.runModal`, which would block the main run loop at launch.
@MainActor
final class InstallLocationNoticeWindowController: NSObject, InstallLocationNoticePresenting, NSWindowDelegate {
    private static let textWidth: CGFloat = 420

    private let show: @MainActor (NSWindow) -> Void
    private(set) var window: NSWindow?
    private var onAnswer: (@MainActor (InstallLocationNoticeAnswer) -> Void)?

    init(show: @escaping @MainActor (NSWindow) -> Void = { window in
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }) {
        self.show = show
    }

    func present(location: InstallLocation, onAnswer: @escaping @MainActor (InstallLocationNoticeAnswer) -> Void) {
        guard window == nil, let copy = InstallLocationNoticeCopy.content(for: location) else { return }
        self.onAnswer = onAnswer
        let (content, notNow) = makeContent(copy: copy)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: content.fittingSize),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Needlbar"
        window.contentView = content
        // With keyboard navigation on, AppKit focuses the first key view (the quit
        // button), and Space would quit. Start on "Not Now" instead.
        window.initialFirstResponder = notNow
        window.isReleasedWhenClosed = false
        window.delegate = self
        self.window = window
        show(window)
    }

    func close() {
        onAnswer = nil
        closeWindow()
    }

    private func makeContent(copy: InstallLocationNoticeCopy.Content) -> (view: NSView, notNow: NSButton) {
        let title = NSTextField(labelWithString: copy.title)
        title.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        let body = NSTextField(wrappingLabelWithString: copy.body)
        body.preferredMaxLayoutWidth = Self.textWidth

        let quit = NSButton(title: copy.quitTitle, target: self, action: #selector(quitClicked))
        let notNow = NSButton(title: InstallLocationNoticeCopy.notNow, target: self, action: #selector(notNowClicked))
        // The default button: the window can appear at login, and Return must not quit.
        notNow.keyEquivalent = "\r"
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let buttons = NSStackView(views: [spacer, quit, notNow])
        buttons.orientation = .horizontal

        let stack = NSStackView(views: [title, body, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        NSLayoutConstraint.activate([
            body.widthAnchor.constraint(equalToConstant: Self.textWidth),
            buttons.widthAnchor.constraint(equalTo: body.widthAnchor),
        ])
        return (stack, notNow)
    }

    @objc private func quitClicked() { answer(.quit) }
    @objc private func notNowClicked() { answer(.notNow) }

    /// The callback is cleared before the window closes, so the close is not
    /// counted as `Not Now`.
    private func answer(_ answer: InstallLocationNoticeAnswer) {
        let onAnswer = self.onAnswer
        self.onAnswer = nil
        closeWindow()
        onAnswer?(answer)
    }

    private func closeWindow() {
        guard let window else { return }
        self.window = nil
        window.delegate = nil
        window.close()
    }

    /// The close button. A close this controller started has already removed
    /// the delegate, so this is the user closing the window: `Not Now`.
    func windowWillClose(_ notification: Notification) {
        window = nil
        let onAnswer = self.onAnswer
        self.onAnswer = nil
        onAnswer?(.notNow)
    }
}
