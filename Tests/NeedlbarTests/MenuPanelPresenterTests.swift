import AppKit
import Foundation
import Testing
@testable import NeedlbarApp

@Suite("MenuPanelPresenterTests")
@MainActor
struct MenuPanelPresenterTests {
    @Test func screenPointInsidePanelDoesNotRequestDismissal() {
        #expect(!MenuPanelEventPolicy.shouldDismiss(
            mouseScreenPoint: NSPoint(x: 150, y: 150),
            panelFrame: NSRect(x: 100, y: 100, width: 100, height: 100)
        ))
    }

    @Test func screenPointOutsidePanelRequestsDismissal() {
        #expect(MenuPanelEventPolicy.shouldDismiss(
            mouseScreenPoint: NSPoint(x: 99, y: 150),
            panelFrame: NSRect(x: 100, y: 100, width: 100, height: 100)
        ))
    }

    @Test func escapeKeyRequestsDismissal() {
        #expect(MenuPanelEventPolicy.shouldDismiss(keyCode: 53))
    }

    @Test func nonEscapeKeyDoesNotRequestDismissal() {
        #expect(!MenuPanelEventPolicy.shouldDismiss(keyCode: 36))
    }

    // MARK: - A click on the status item belongs to the item (2026-12-01)

    @Test func mouseDownOnTheStatusItemDoesNotRequestDismissal() {
        // A 22-point button centred in a 33-point menu bar whose bottom is y 949.
        let anchor = testAnchor()
        let panelFrame = NSRect(x: 400.5, y: 599, width: 300, height: 350)
        let onTheItem = [
            NSPoint(x: 550, y: 965),      // the button
            NSPoint(x: 531, y: 949),      // its left edge, at the bottom of the menu bar
            NSPoint(x: 569.5, y: 981.5),  // its right edge, at the top edge of the screen
        ]

        for point in onTheItem {
            #expect(MenuPanelEventPolicy.isOnStatusItem(point, anchor: anchor))
            #expect(!MenuPanelEventPolicy.shouldDismiss(
                mouseScreenPoint: point, panelFrame: panelFrame, anchor: anchor
            ))
        }
    }

    @Test func mouseDownAroundTheStatusItemStillRequestsDismissal() {
        let anchor = testAnchor()
        let panelFrame = NSRect(x: 400.5, y: 599, width: 300, height: 350)
        let elsewhere = [
            NSPoint(x: 530.5, y: 965),  // the menu bar item to the left
            NSPoint(x: 570, y: 965),    // the menu bar item to the right
            NSPoint(x: 900, y: 500),    // the desktop
        ]

        for point in elsewhere {
            #expect(!MenuPanelEventPolicy.isOnStatusItem(point, anchor: anchor))
            #expect(MenuPanelEventPolicy.shouldDismiss(
                mouseScreenPoint: point, panelFrame: panelFrame, anchor: anchor
            ))
        }
        // Just below the menu bar is the panel, not the item.
        let inThePanel = NSPoint(x: 550, y: 948.5)
        #expect(!MenuPanelEventPolicy.isOnStatusItem(inThePanel, anchor: anchor))
        #expect(!MenuPanelEventPolicy.shouldDismiss(
            mouseScreenPoint: inThePanel, panelFrame: panelFrame, anchor: anchor
        ))
    }

    @Test func aButtonAsTallAsAnOverlaidMenuBarIsTheWholeStatusItem() {
        // The menu bar hides itself, so the visible frame reaches the top of the screen.
        let anchor = StatusItemPresentationAnchor(
            buttonFrameInScreen: NSRect(x: 1_200, y: 2_248, width: 40, height: 30),
            visibleFrameInScreen: NSRect(x: -503, y: 982, width: 2_304, height: 1_296)
        )

        #expect(MenuPanelEventPolicy.isOnStatusItem(NSPoint(x: 1_220, y: 2_277.5), anchor: anchor))
        #expect(MenuPanelEventPolicy.isOnStatusItem(NSPoint(x: 1_220, y: 2_248), anchor: anchor))
        #expect(!MenuPanelEventPolicy.isOnStatusItem(NSPoint(x: 1_220, y: 2_247.5), anchor: anchor))
    }

    @Test func thePointerAgainstTheTopEdgeOfTheScreenIsOnTheStatusItem() {
        // Measured on macOS 27.2.1: a 24-point button 2.5 points above the bottom
        // of a 30-point menu bar, on a display whose top edge is y 2278. The
        // pointer held against that edge reports y 2278 itself.
        let anchor = StatusItemPresentationAnchor(
            buttonFrameInScreen: NSRect(x: 1_083, y: 2_250.5, width: 160, height: 24),
            visibleFrameInScreen: NSRect(x: -503, y: 982, width: 2_304, height: 1_266)
        )

        #expect(MenuPanelEventPolicy.isOnStatusItem(NSPoint(x: 1_148.43359375, y: 2_278), anchor: anchor))
        #expect(MenuPanelEventPolicy.isOnStatusItem(NSPoint(x: 1_083, y: 2_248), anchor: anchor))
        #expect(!MenuPanelEventPolicy.isOnStatusItem(NSPoint(x: 1_148, y: 2_247.5), anchor: anchor))
        #expect(!MenuPanelEventPolicy.isOnStatusItem(NSPoint(x: 1_243, y: 2_278), anchor: anchor))
    }

    @Test func aMouseDownOnTheStatusItemLeavesThePanelForTheItemsActionToClose() {
        let window = FakeMenuPanelWindow()
        let monitor = FakeMenuPanelDismissalMonitor()
        let presenter = AppKitMenuPanelPresenter(window: window, dismissalMonitor: monitor)
        var dismissCallbackCount = 0
        presenter.onDismiss = { dismissCallbackCount += 1 }
        #expect(presenter.present(
            FixedSizeViewController(size: NSSize(width: 300, height: 350)),
            anchoredAt: testAnchor()
        ))

        // The status item, with the pointer against the top edge of the screen.
        monitor.sendMouseDown(at: NSPoint(x: 550, y: 981.5))

        #expect(presenter.isShown)
        #expect(dismissCallbackCount == 0)
        #expect(window.orderOutCallCount == 0)

        // Anywhere else is still an outside click.
        monitor.sendMouseDown(at: NSPoint(x: 900, y: 500))

        #expect(!presenter.isShown)
        #expect(dismissCallbackCount == 1)
        #expect(window.orderOutCallCount == 1)
    }

    @Test func successfulPresentationUsesPlacementAndStartsOneMonitor() {
        let window = FakeMenuPanelWindow()
        let monitor = FakeMenuPanelDismissalMonitor()
        let presenter = AppKitMenuPanelPresenter(window: window, dismissalMonitor: monitor)
        let anchor = StatusItemPresentationAnchor(
            buttonFrameInScreen: NSRect(x: 531, y: 954.5, width: 39, height: 22),
            visibleFrameInScreen: NSRect(x: 0, y: 0, width: 1512, height: 949)
        )
        let contentViewController = FixedSizeViewController(size: NSSize(width: 300, height: 350))

        let presented = presenter.present(contentViewController, anchoredAt: anchor)

        #expect(presented)
        #expect(window.contentViewController != nil)
        #expect(window.frame == NSRect(x: 400.5, y: 599, width: 300, height: 350))
        #expect(window.setFrameCalls == [NSRect(x: 400.5, y: 599, width: 300, height: 350)])
        #expect(window.orderFrontRegardlessCallCount == 1)
        #expect(monitor.startCallCount == 1)
        #expect(presenter.isShown)
    }

    @Test func presentationOrdersFrontThenMakesTheWindowKeyOnce() {
        let window = FakeMenuPanelWindow()
        let monitor = FakeMenuPanelDismissalMonitor()
        let presenter = AppKitMenuPanelPresenter(window: window, dismissalMonitor: monitor)

        #expect(presenter.present(
            FixedSizeViewController(size: NSSize(width: 300, height: 350)),
            anchoredAt: testAnchor()
        ))

        #expect(window.calls == ["setFrame", "orderFrontRegardless", "makeKey"])
        #expect(window.makeKeyCallCount == 1)
        #expect(monitor.startCallCount == 1)
    }

    @Test func resizeChangesOnlyTheShownPanelFrame() throws {
        let window = FakeMenuPanelWindow()
        let monitor = FakeMenuPanelDismissalMonitor()
        let presenter = AppKitMenuPanelPresenter(window: window, dismissalMonitor: monitor)
        let anchor = testAnchor()
        var dismissCallbackCount = 0
        presenter.onDismiss = { dismissCallbackCount += 1 }

        #expect(presenter.present(
            FixedSizeViewController(size: NSSize(width: 340, height: 500)),
            anchoredAt: anchor
        ))
        let installedController = try #require(window.contentViewController)
        let currentDismiss = try #require(monitor.dismissHandlers.first)
        let expectedFrame = try #require(MenuPanelPlacement.frame(
            contentSize: NSSize(width: 340, height: 740),
            anchor: anchor
        ))

        #expect(presenter.resize(
            to: NSSize(width: 340, height: 740),
            anchoredAt: anchor
        ))
        #expect(window.frame == expectedFrame)
        #expect(window.contentViewController === installedController)
        #expect(window.orderFrontRegardlessCallCount == 1)
        #expect(window.makeKeyCallCount == 1)
        #expect(monitor.startCallCount == 1)
        #expect(monitor.token.cancelCallCount == 0)
        #expect(presenter.isShown)

        currentDismiss()

        #expect(!presenter.isShown)
        #expect(dismissCallbackCount == 1)
        #expect(window.orderOutCallCount == 1)
        #expect(monitor.token.cancelCallCount == 1)
    }

    @Test func resizeRejectsHiddenOrUnplaceablePanelsWithoutMutation() {
        let window = FakeMenuPanelWindow()
        let monitor = FakeMenuPanelDismissalMonitor()
        let presenter = AppKitMenuPanelPresenter(window: window, dismissalMonitor: monitor)
        let anchor = testAnchor()

        #expect(!presenter.resize(to: NSSize(width: 340, height: 500), anchoredAt: anchor))
        #expect(window.setFrameCalls.isEmpty)

        #expect(presenter.present(
            FixedSizeViewController(size: NSSize(width: 340, height: 500)),
            anchoredAt: anchor
        ))
        let originalFrame = window.frame
        #expect(!presenter.resize(to: NSSize(width: 2_000, height: 2_000), anchoredAt: anchor))
        #expect(window.frame == originalFrame)
        #expect(window.setFrameCalls.count == 1)
    }

    @Test func repeatedPresentationCancelsPreviousTokenBeforeStartingNextSession() throws {
        let window = FakeMenuPanelWindow()
        let monitor = FakeMenuPanelDismissalMonitor()
        let presenter = AppKitMenuPanelPresenter(window: window, dismissalMonitor: monitor)

        #expect(presenter.present(FixedSizeViewController(size: NSSize(width: 300, height: 350)), anchoredAt: testAnchor()))
        let tokenA = try #require(monitor.tokens.first)

        #expect(presenter.present(FixedSizeViewController(size: NSSize(width: 300, height: 350)), anchoredAt: testAnchor()))
        let tokenB = try #require(monitor.tokens.dropFirst().first)

        #expect(monitor.startCallCount == 2)
        #expect(tokenA.cancelCallCount == 1)
        #expect(tokenB.cancelCallCount == 0)

        presenter.dismiss()

        #expect(tokenA.cancelCallCount == 1)
        #expect(tokenB.cancelCallCount == 1)
    }

    @Test func staleDismissalFromPriorPresentationCannotDismissNewPresentation() throws {
        let window = FakeMenuPanelWindow()
        let monitor = FakeMenuPanelDismissalMonitor()
        let presenter = AppKitMenuPanelPresenter(window: window, dismissalMonitor: monitor)
        var dismissCallbackCount = 0
        presenter.onDismiss = { dismissCallbackCount += 1 }
        let contentViewController = FixedSizeViewController(size: NSSize(width: 300, height: 350))

        #expect(presenter.present(contentViewController, anchoredAt: testAnchor()))
        let staleDismiss = try #require(monitor.dismissHandlers.first)
        #expect(presenter.present(contentViewController, anchoredAt: testAnchor()))
        let currentDismiss = try #require(monitor.dismissHandlers.dropFirst().first)

        staleDismiss()

        #expect(presenter.isShown)
        #expect(dismissCallbackCount == 0)
        #expect(window.orderOutCallCount == 0)

        currentDismiss()

        #expect(!presenter.isShown)
        #expect(dismissCallbackCount == 1)
        #expect(window.orderOutCallCount == 1)
    }

    @Test func repeatedDismissalCallsDismissOnceAndCancelsMonitorOnce() {
        let window = FakeMenuPanelWindow()
        let monitor = FakeMenuPanelDismissalMonitor()
        let presenter = AppKitMenuPanelPresenter(window: window, dismissalMonitor: monitor)
        var dismissCallbackCount = 0
        presenter.onDismiss = { dismissCallbackCount += 1 }
        let anchor = testAnchor()

        #expect(presenter.present(FixedSizeViewController(size: NSSize(width: 300, height: 350)), anchoredAt: anchor))
        presenter.dismiss()
        presenter.dismiss()

        #expect(dismissCallbackCount == 1)
        #expect(monitor.token.cancelCallCount == 1)
        #expect(window.orderOutCallCount == 1)
        #expect(!presenter.isShown)
    }

    @Test func failedFittingSizePlacementDoesNotShowOrStartMonitoring() {
        let window = FakeMenuPanelWindow()
        let monitor = FakeMenuPanelDismissalMonitor()
        let presenter = AppKitMenuPanelPresenter(window: window, dismissalMonitor: monitor)
        let oversized = FixedSizeViewController(size: NSSize(width: 2_000, height: 2_000))

        let presented = presenter.present(oversized, anchoredAt: testAnchor())

        #expect(!presented)
        #expect(window.orderFrontRegardlessCallCount == 0)
        #expect(window.makeKeyCallCount == 0)
        #expect(window.setFrameCalls.isEmpty)
        #expect(monitor.startCallCount == 0)
        #expect(!presenter.isShown)
    }

    private func testAnchor() -> StatusItemPresentationAnchor {
        StatusItemPresentationAnchor(
            buttonFrameInScreen: NSRect(x: 531, y: 954.5, width: 39, height: 22),
            visibleFrameInScreen: NSRect(x: 0, y: 0, width: 1512, height: 949)
        )
    }
}

@MainActor
private final class FixedSizeViewController: NSViewController {
    init(size: NSSize) {
        super.init(nibName: nil, bundle: nil)
        view = FixedSizeView(size: size)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

@MainActor
private final class FixedSizeView: NSView {
    private let size: NSSize

    init(size: NSSize) {
        self.size = size
        super.init(frame: NSRect(origin: .zero, size: size))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize { size }
}

@MainActor
private final class FakeMenuPanelWindow: MenuPanelWindowing {
    var frame: NSRect = .zero
    var contentViewController: NSViewController?
    private(set) var setFrameCalls: [NSRect] = []
    private(set) var orderFrontRegardlessCallCount = 0
    private(set) var orderOutCallCount = 0
    private(set) var makeKeyCallCount = 0
    private(set) var calls: [String] = []

    func setFrame(_ frame: NSRect, display: Bool) {
        self.frame = frame
        setFrameCalls.append(frame)
        calls.append("setFrame")
    }

    func orderFrontRegardless() {
        orderFrontRegardlessCallCount += 1
        calls.append("orderFrontRegardless")
    }

    func makeKey() {
        makeKeyCallCount += 1
        calls.append("makeKey")
    }

    func orderOut(_ sender: Any?) {
        orderOutCallCount += 1
    }
}

@MainActor
private final class FakeMenuPanelDismissalMonitor: MenuPanelDismissalMonitoring {
    private(set) var tokens: [FakeMenuPanelDismissalMonitoringToken] = []
    private(set) var startCallCount = 0
    private(set) var panelFrameProviders: [@MainActor () -> NSRect] = []
    private(set) var dismissHandlers: [@MainActor () -> Void] = []
    private(set) var anchors: [StatusItemPresentationAnchor] = []

    var token: FakeMenuPanelDismissalMonitoringToken {
        tokens[0]
    }

    func start(
        panelFrame: @escaping @MainActor () -> NSRect,
        anchor: StatusItemPresentationAnchor,
        dismiss: @escaping @MainActor () -> Void
    ) -> any MenuPanelDismissalMonitoringToken {
        startCallCount += 1
        let token = FakeMenuPanelDismissalMonitoringToken()
        tokens.append(token)
        panelFrameProviders.append(panelFrame)
        anchors.append(anchor)
        dismissHandlers.append(dismiss)
        return token
    }

    /// What the AppKit monitor does with a mouse-down at a screen point.
    func sendMouseDown(at screenPoint: NSPoint, session index: Int = 0) {
        guard MenuPanelEventPolicy.shouldDismiss(
            mouseScreenPoint: screenPoint,
            panelFrame: panelFrameProviders[index](),
            anchor: anchors[index]
        ) else { return }
        dismissHandlers[index]()
    }
}

@MainActor
private final class FakeMenuPanelDismissalMonitoringToken: MenuPanelDismissalMonitoringToken {
    private(set) var cancelCallCount = 0

    func cancel() {
        cancelCallCount += 1
    }
}
