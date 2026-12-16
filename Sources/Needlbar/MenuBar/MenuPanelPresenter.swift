import AppKit

@MainActor
public protocol MenuPanelPresenting: AnyObject {
    var isShown: Bool { get }
    var onDismiss: (@MainActor () -> Void)? { get set }

    @discardableResult
    func present(
        _ contentViewController: NSViewController,
        anchoredAt anchor: StatusItemPresentationAnchor
    ) -> Bool

    @discardableResult
    func resize(to contentSize: NSSize, anchoredAt anchor: StatusItemPresentationAnchor) -> Bool

    func dismiss()
}

@MainActor
public protocol MenuPanelWindowing: AnyObject {
    var frame: NSRect { get }
    var contentViewController: NSViewController? { get set }
    func setFrame(_ frame: NSRect, display: Bool)
    func orderFrontRegardless()
    /// Gives the panel key status so Esc, Tab and VoiceOver work at once. The panel is
    /// non-activating, so this does not activate the app.
    func makeKey()
    func orderOut(_ sender: Any?)
}

@MainActor
public protocol MenuPanelDismissalMonitoringToken: AnyObject {
    func cancel()
}

@MainActor
public protocol MenuPanelDismissalMonitoring: AnyObject {
    func start(
        panelFrame: @escaping @MainActor () -> NSRect,
        anchor: StatusItemPresentationAnchor,
        dismiss: @escaping @MainActor () -> Void
    ) -> any MenuPanelDismissalMonitoringToken
}

public enum MenuPanelEventPolicy {
    public static func shouldDismiss(mouseScreenPoint: NSPoint, panelFrame: NSRect) -> Bool {
        !panelFrame.contains(mouseScreenPoint)
    }

    /// A mouse-down on the status item the panel hangs from is that item's own
    /// click, and the item's action closes the panel. Dismissing here as well
    /// closes the panel before the action runs, and the action then opens it again.
    public static func shouldDismiss(
        mouseScreenPoint: NSPoint,
        panelFrame: NSRect,
        anchor: StatusItemPresentationAnchor
    ) -> Bool {
        shouldDismiss(mouseScreenPoint: mouseScreenPoint, panelFrame: panelFrame)
            && !isOnStatusItem(mouseScreenPoint, anchor: anchor)
    }

    /// Whether a screen point is on the status item: within the button's width,
    /// from the bottom of the menu bar upward. There is no upper bound, because
    /// the top of the bar cannot be derived from the button. The button is not
    /// always centred in the bar, and the pointer held against the top edge of
    /// the screen reports the screen's maxY itself, which a rectangle ending
    /// there does not contain. Only this app's own mouse-downs are tested with
    /// this, so a point above the screen is not another app's window.
    public static func isOnStatusItem(_ screenPoint: NSPoint, anchor: StatusItemPresentationAnchor) -> Bool {
        let button = anchor.buttonFrameInScreen
        guard button.width > 0, button.height > 0 else { return false }
        let menuBarBottom = min(button.minY, anchor.visibleFrameInScreen.maxY)
        return screenPoint.x >= button.minX
            && screenPoint.x < button.maxX
            && screenPoint.y >= menuBarBottom
    }

    public static func shouldDismiss(keyCode: UInt16) -> Bool {
        keyCode == 53
    }
}

@MainActor
public final class AppKitMenuPanelPresenter: MenuPanelPresenting {
    private let window: any MenuPanelWindowing
    private let dismissalMonitor: any MenuPanelDismissalMonitoring
    private var dismissalMonitoringToken: (any MenuPanelDismissalMonitoringToken)?
    private var shown = false
    private var presentationGeneration: UInt = 0

    public var isShown: Bool { shown }
    public var onDismiss: (@MainActor () -> Void)?

    public convenience init() {
        self.init(window: AppKitMenuPanelWindow(), dismissalMonitor: AppKitMenuPanelDismissalMonitor())
    }

    init(
        window: any MenuPanelWindowing,
        dismissalMonitor: any MenuPanelDismissalMonitoring
    ) {
        self.window = window
        self.dismissalMonitor = dismissalMonitor
        if let panel = window as? AppKitMenuPanelWindow {
            panel.onCancelOperation = { [weak self] in self?.dismiss() }
        }
    }

    @discardableResult
    public func present(
        _ contentViewController: NSViewController,
        anchoredAt anchor: StatusItemPresentationAnchor
    ) -> Bool {
        let wrappedViewController = MenuPanelContentViewController(contentViewController: contentViewController)
        wrappedViewController.view.layoutSubtreeIfNeeded()
        let contentSize = wrappedViewController.view.fittingSize
        guard let frame = MenuPanelPlacement.frame(contentSize: contentSize, anchor: anchor) else {
            return false
        }

        presentationGeneration += 1
        let generation = presentationGeneration
        dismissalMonitoringToken?.cancel()
        dismissalMonitoringToken = nil
        window.contentViewController = wrappedViewController
        window.setFrame(frame, display: true)
        window.orderFrontRegardless()
        // After the order-front: the panel is created deferred and has no window server window before it.
        window.makeKey()
        shown = true
        dismissalMonitoringToken = dismissalMonitor.start(
            panelFrame: { [weak self] in self?.window.frame ?? .zero },
            anchor: anchor,
            dismiss: { [weak self] in
                guard let self, self.presentationGeneration == generation else { return }
                self.dismiss()
            }
        )
        return true
    }

    @discardableResult
    public func resize(to contentSize: NSSize, anchoredAt anchor: StatusItemPresentationAnchor) -> Bool {
        guard shown,
              let frame = MenuPanelPlacement.frame(contentSize: contentSize, anchor: anchor)
        else { return false }
        window.setFrame(frame, display: true)
        return true
    }

    public func dismiss() {
        guard shown else { return }
        presentationGeneration += 1
        shown = false
        let token = dismissalMonitoringToken
        dismissalMonitoringToken = nil
        token?.cancel()
        window.orderOut(nil)
        onDismiss?()
    }

}

@MainActor
final class AppKitMenuPanelWindow: NSPanel, MenuPanelWindowing {
    var onCancelOperation: (@MainActor () -> Void)?

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        level = .popUpMenu
        collectionBehavior = [.transient, .moveToActiveSpace, .fullScreenAuxiliary]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        // The panel opens without activating the app, and AppKit shows tooltips only in an active
        // app unless a window says otherwise.
        allowsToolTipsWhenApplicationIsInactive = true
        // A click on the panel re-keys it after the user returns from another app.
        becomesKeyOnlyIfNeeded = false
        isReleasedWhenClosed = false
        title = "Needlbar"
    }

    override var canBecomeKey: Bool { true }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        super.setFrame(frameRect, display: flag)
        invalidateShadow()   // not needed on macOS 27 (measured); kept for 14/15, where it could not be measured
    }

    override func cancelOperation(_ sender: Any?) {
        onCancelOperation?()
    }

    /// Keys nothing handles are dropped instead of beeping while the panel is key.
    override func noResponder(for eventSelector: Selector) {}

    /// File > Close Window (⌘W) dismisses the panel. A borderless panel is not closable, so
    /// the menu item would otherwise stay disabled.
    override func performClose(_ sender: Any?) {
        onCancelOperation?()
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(NSWindow.performClose(_:)) { return true }
        return super.validateMenuItem(menuItem)
    }
}

enum MenuPanelChrome {
    static let cornerRadius: CGFloat = 18

    /// A stretchable rounded rectangle for `NSVisualEffectView.maskImage`. Unlike a layer corner
    /// radius it gives the window itself a rounded shape, so the window shadow follows the corners.
    ///
    /// AppKit may run the drawing handler off the main thread, so it is `@Sendable` rather than
    /// isolated to the main actor (a Swift 6 runtime check would trap).
    @MainActor
    static func maskImage() -> NSImage {
        let radius = cornerRadius
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { @Sendable rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

@MainActor
final class MenuPanelContentViewController: NSViewController {
    init(contentViewController: NSViewController) {
        super.init(nibName: nil, bundle: nil)
        addChild(contentViewController)

        let effectView = NSVisualEffectView()
        effectView.material = .popover
        effectView.state = .active
        effectView.wantsLayer = true
        effectView.maskImage = MenuPanelChrome.maskImage()
        // AppKit turns masksToBounds on itself here; maskImage is what rounds the window and its shadow.
        effectView.layer?.cornerRadius = MenuPanelChrome.cornerRadius
        effectView.layer?.borderWidth = 1
        effectView.layer?.borderColor = NSColor.separatorColor.cgColor

        let hostedView = contentViewController.view
        hostedView.translatesAutoresizingMaskIntoConstraints = false
        effectView.addSubview(hostedView)
        NSLayoutConstraint.activate([
            hostedView.leadingAnchor.constraint(equalTo: effectView.leadingAnchor),
            hostedView.trailingAnchor.constraint(equalTo: effectView.trailingAnchor),
            hostedView.topAnchor.constraint(equalTo: effectView.topAnchor),
            hostedView.bottomAnchor.constraint(equalTo: effectView.bottomAnchor),
        ])
        view = effectView
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

@MainActor
public final class AppKitMenuPanelDismissalMonitor: MenuPanelDismissalMonitoring {
    public init() {}

    public func start(
        panelFrame: @escaping @MainActor () -> NSRect,
        anchor: StatusItemPresentationAnchor,
        dismiss: @escaping @MainActor () -> Void
    ) -> any MenuPanelDismissalMonitoringToken {
        let localMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]
        ) { event in
            if event.type == .keyDown, MenuPanelEventPolicy.shouldDismiss(keyCode: event.keyCode) {
                Task { @MainActor in dismiss() }
                return nil
            }

            let isMouseDown = event.type == .leftMouseDown
                || event.type == .rightMouseDown
                || event.type == .otherMouseDown
            if isMouseDown, MenuPanelEventPolicy.shouldDismiss(
                mouseScreenPoint: NSEvent.mouseLocation,
                panelFrame: panelFrame(),
                anchor: anchor
            ) {
                Task { @MainActor in dismiss() }
            }
            return event
        }

        let observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in dismiss() }
        }
        return Token(localMonitor: localMonitor, observer: observer)
    }

    @MainActor
    private final class Token: MenuPanelDismissalMonitoringToken {
        private var localMonitor: Any?
        private var observer: NSObjectProtocol?

        init(localMonitor: Any?, observer: NSObjectProtocol) {
            self.localMonitor = localMonitor
            self.observer = observer
        }

        func cancel() {
            guard localMonitor != nil || observer != nil else { return }
            if let localMonitor {
                NSEvent.removeMonitor(localMonitor)
                self.localMonitor = nil
            }
            if let observer {
                NotificationCenter.default.removeObserver(observer)
                self.observer = nil
            }
        }
    }
}
