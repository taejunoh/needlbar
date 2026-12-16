import AppKit
import Foundation
import NeedlbarClaudeStatusLineSupport
import NeedlbarCore
import Testing
@testable import NeedlbarApp
@testable import NeedlbarSettingsStudioReviewSupport

/// A drag as AppKit hands one to a drop target, without a mouse and without a drag session. Its
/// pasteboard is always one the test made, with its own unique name: never the drag pasteboard.
@MainActor
final class FakeDragInfo: NSObject, @preconcurrency NSDraggingInfo {
    var draggingDestinationWindow: NSWindow?
    var draggingSourceOperationMask: NSDragOperation = [.copy, .move, .generic]
    var draggingLocation: NSPoint
    var draggedImageLocation: NSPoint = .zero
    var draggedImage: NSImage? { nil }
    let draggingPasteboard: NSPasteboard
    var draggingSource: Any?
    var draggingSequenceNumber: Int
    var draggingFormation: NSDraggingFormation = .none
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1
    var springLoadingHighlight: NSSpringLoadingHighlight { .none }
    func slideDraggedImage(to screenPoint: NSPoint) {}
    func enumerateDraggingItems(
        options: NSDraggingItemEnumerationOptions = [], for view: NSView?, classes: [AnyClass],
        searchOptions: [NSPasteboard.ReadingOptionKey: Any] = [:],
        using block: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void
    ) {}
    func resetSpringLoading() {}

    init(window: NSWindow, at point: NSPoint, pasteboard: NSPasteboard, sequence: Int) {
        draggingDestinationWindow = window
        draggingLocation = point
        draggingPasteboard = pasteboard
        draggingSequenceNumber = sequence
    }
}

/// The real Settings window, built and laid out and never put on a screen: it is not ordered
/// front, not made key, and nothing activates the application. A test reads it (accessibility
/// frames, hit tests, the menu a point would open), calls the drag-destination methods of its
/// views with a fake drag on a private pasteboard, and draws it into a bitmap. No event is posted
/// or sent: a click, a key press or a physical drag cannot be tested this way.
@MainActor
final class SettingsOffscreenHost {
    let controller: SettingsWindowController
    let window: NSWindow
    let configuration: ModuleConfiguration
    private let defaultsName = "SettingsOffscreenHost.\(UUID().uuidString)"
    private let defaults: UserDefaults
    private let root: URL
    private var sequence = 1000

    static func with<Result>(
        height: CGFloat = 1300, page: SettingsStudioPage = .layout,
        appearance: NSAppearance.Name? = nil, _ body: @MainActor (SettingsOffscreenHost) throws -> Result
    ) throws -> Result {
        let host = try SettingsOffscreenHost(height: height, page: page, appearance: appearance)
        defer {
            host.window.close()
            host.defaults.removePersistentDomain(forName: host.defaultsName)
            try? FileManager.default.removeItem(at: host.root)
        }
        return try body(host)
    }

    private init(height: CGFloat, page: SettingsStudioPage, appearance: NSAppearance.Name?) throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(defaultsName, isDirectory: true)
        let config = root.appendingPathComponent("claude", isDirectory: true)
        try FileManager.default.createDirectory(at: config, withIntermediateDirectories: true)
        let helper = root.appendingPathComponent("helper")
        try Data("x".utf8).write(to: helper)
        for url in [config, helper] {
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        }
        let store = try StatusLinePrivateStore(rootURL: root.appendingPathComponent("private"))
        let manager = ClaudeStatusLineConnectionManager(
            configRootURL: config, store: store, helperURL: helper, environment: [:])
        defaults = try #require(UserDefaults(suiteName: defaultsName))
        configuration = ModuleConfiguration(defaults: defaults)
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        controller = SettingsWindowController(
            configuration: configuration, actions: SettingsActions(), notificationPreferences: preferences,
            notificationService: QuotaNotificationService(
                store: ProviderSnapshotStore(), preferences: preferences, client: SettingsStudioInertNotificationClient()),
            openCursorSpending: {}, openClaudeUsage: { true }, claudeStatusLineManager: manager,
            frameAutosaveName: nil, show: WindowPresentationRecorder().show)
        window = try #require(controller.window)
        window.isReleasedWhenClosed = false
        if let appearance { window.appearance = NSAppearance(named: appearance) }
        controller.selectedPage = page
        window.setContentSize(NSSize(width: SettingsWindowMetrics.contentWidth, height: height))
        update()
        settle()
    }

    func update(snapshot: CombinedUsageSnapshot = SettingsStudioReviewFixtures.freshNetworkSnapshot()) {
        controller.update(snapshot: snapshot, configuration: configuration.systemMonitor)
    }

    /// Draws the list row with this name as focused, as the focus would, until set to nil.
    func drawFocused(row name: String?) {
        controller.navigation.focusedRowName = name
        settle(0.2)
    }

    /// Lays the window out and lets queued main-queue work (a drop's asynchronous load, a model
    /// publish) run, for `seconds`.
    func settle(_ seconds: Double = 0.3) {
        let end = Date(timeIntervalSinceNow: seconds)
        repeat {
            window.contentView?.layoutSubtreeIfNeeded()
            window.display()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        } while Date() < end
    }

    var saved: SystemMonitorConfiguration { configuration.systemMonitor }

    // MARK: Reading

    /// The frame, in window coordinates, of the first accessibility element with this label and,
    /// when given, a value or value description that ends with `valueSuffix`.
    func frame(_ label: String, valueSuffix: String? = nil) -> NSRect? {
        settle(0.1)
        let application = NSApplication.shared
        let wasEnhanced = application.value(forKey: "accessibilityEnhancedUserInterface") as? Bool ?? false
        application.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        defer { application.setValue(wasEnhanced, forKey: "accessibilityEnhancedUserInterface") }
        var found: NSRect?
        func walk(_ node: NSObject, _ depth: Int) {
            if found != nil || depth > 60 { return }
            func read(_ key: String) -> Any? { node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil }
            if (read("accessibilityLabel") as? String) == label {
                let value = (read("accessibilityValue") as? String) ?? (read("accessibilityValueDescription") as? String) ?? ""
                if valueSuffix == nil || value.hasSuffix(valueSuffix!),
                   let frame = (read("accessibilityFrame") as? NSValue)?.rectValue, frame.width > 0 {
                    found = frame
                    return
                }
            }
            let children = (read("accessibilityChildren") as? [NSObject]) ?? []
            for child in children { walk(child, depth + 1) }
            if let view = node as? NSView, children.isEmpty { view.subviews.forEach { walk($0, depth + 1) } }
        }
        guard let content = window.contentView else { return nil }
        walk(content, 0)
        return found.map { window.convertFromScreen($0) }
    }

    /// The first accessibility node (an element or a view) with this label.
    func element(_ label: String) -> NSObject? {
        let application = NSApplication.shared
        let wasEnhanced = application.value(forKey: "accessibilityEnhancedUserInterface") as? Bool ?? false
        application.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        defer { application.setValue(wasEnhanced, forKey: "accessibilityEnhancedUserInterface") }
        var found: NSObject?
        func walk(_ node: NSObject, _ depth: Int) {
            if found != nil || depth > 60 { return }
            func read(_ key: String) -> Any? { node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil }
            if (read("accessibilityLabel") as? String) == label { found = node; return }
            let children = (read("accessibilityChildren") as? [NSObject]) ?? []
            for child in children { walk(child, depth + 1) }
            if let view = node as? NSView, children.isEmpty { view.subviews.forEach { walk($0, depth + 1) } }
        }
        if let content = window.contentView { walk(content, 0) }
        return found
    }

    /// Whether a control is a switch: an `NSSwitch`, or one that says so to accessibility. macOS 14
    /// reports a switch as a check box with the switch subrole; a later system may report it with
    /// the switch as its role, so both are taken.
    static func isSwitch(_ control: NSControl) -> Bool {
        if control is NSSwitch { return true }
        let role = control.accessibilityRole()?.rawValue
        let subrole = control.accessibilitySubrole()?.rawValue
        return role == "AXSwitch" || subrole == "AXSwitch"
    }

    /// The switch control (an `NSControl`) whose frame holds the centre of the control with this label.
    func switchControl(_ label: String) -> NSControl? {
        guard let frame = controlFrame(label) else { return nil }
        let centre = NSPoint(x: frame.midX, y: frame.midY)
        var found: NSControl?
        func walk(_ view: NSView) {
            if let control = view as? NSControl, Self.isSwitch(control),
               control.convert(control.bounds, to: nil).contains(centre) { found = control }
            for subview in view.subviews { walk(subview) }
        }
        if let content = window.contentView { walk(content) }
        return found
    }

    /// The words of every plain text in the window.
    func staticTexts() -> [String] {
        let application = NSApplication.shared
        let wasEnhanced = application.value(forKey: "accessibilityEnhancedUserInterface") as? Bool ?? false
        application.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        defer { application.setValue(wasEnhanced, forKey: "accessibilityEnhancedUserInterface") }
        var texts: [String] = []
        func walk(_ node: NSObject, _ depth: Int) {
            if depth > 60 { return }
            func read(_ key: String) -> Any? { node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil }
            if (read("accessibilityRole") as? String) == "AXStaticText", let value = read("accessibilityValue") as? String {
                texts.append(value)
            }
            let children = (read("accessibilityChildren") as? [NSObject]) ?? []
            for child in children { walk(child, depth + 1) }
            if let view = node as? NSView, children.isEmpty { view.subviews.forEach { walk($0, depth + 1) } }
        }
        if let content = window.contentView { walk(content, 0) }
        return texts
    }

    /// The accessibility frame of a list row (a label with a position "n of count").
    func rowFrame(_ name: String, count: Int = 6) -> NSRect? {
        for _ in 0..<10 {
            if let frame = frame(name, valueSuffix: " of \(count)") { return frame }
            settle(0.05)
        }
        Issue.record("no row named \(name)")
        return nil
    }

    func controlFrame(_ label: String) -> NSRect? {
        for _ in 0..<10 {
            if let frame = frame(label) { return frame }
            settle(0.05)
        }
        Issue.record("no control labelled \(label)")
        return nil
    }

    /// The view under `point` (window coordinates).
    func hitView(at point: NSPoint) -> NSView? { window.contentView?.hitTest(point) }

    /// The context menu a right click at `point` would open: the first menu any view from the
    /// hit view up offers. The event is built, not posted.
    func contextMenu(at point: NSPoint) -> NSMenu? {
        guard let event = NSEvent.mouseEvent(
            with: .rightMouseDown, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return nil }
        var view = hitView(at: point)
        while let current = view {
            if let menu = current.menu(for: event), !menu.items.isEmpty { return menu }
            view = current.superview
        }
        return nil
    }

    /// The window's picture, drawn into a bitmap at `scale` (2 for the review pictures), over the
    /// window's own background: the views alone are transparent where a page draws no fill, and
    /// the window paints that behind them.
    func picture(scale: CGFloat = 1) -> NSBitmapImageRep? {
        guard let view = window.contentView else { return nil }
        let size = view.bounds.size
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = size
        if let context = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            window.effectiveAppearance.performAsCurrentDrawingAppearance {
                window.backgroundColor.setFill()
                NSRect(origin: .zero, size: size).fill()
            }
            NSGraphicsContext.restoreGraphicsState()
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep
    }

    // MARK: Drops

    /// A pasteboard of its own, never the user's or the drag pasteboard: unique name, holding
    /// `data` under `type`, plain text, or a file.
    func pasteboard(type: String? = nil, data: String? = nil, text: String? = nil, file: Bool = false) -> NSPasteboard {
        let board = NSPasteboard(name: .init("SettingsOffscreenHost.\(UUID().uuidString)"))
        board.clearContents()
        if let type, let data { board.setData(Data(data.utf8), forType: NSPasteboard.PasteboardType(type)) }
        if let text { board.setString(text, forType: .string) }
        if file { board.writeObjects([URL(fileURLWithPath: "/etc/hosts") as NSURL]) }
        return board
    }

    /// A pasteboard with the file URL of a new, empty file with this name, as a file dragged in from
    /// Finder would have. The file is in the host's own temporary folder, which is removed with it.
    func pasteboard(fileNamed name: String) throws -> NSPasteboard {
        let url = root.appendingPathComponent(name)
        try Data().write(to: url)
        let board = NSPasteboard(name: .init("SettingsOffscreenHost.\(UUID().uuidString)"))
        board.clearContents()
        board.writeObjects([url as NSURL])
        return board
    }

    /// The pasteboard of a dragged row: the marker item and nothing else, on a private board.
    func markerPasteboard() -> NSPasteboard {
        pasteboard(type: SettingsDragPayload.markerType.identifier, data: "")
    }

    /// Starts a drag of the row `id` of `list` the way the row's drag does, and returns the board it carries.
    func dragging(_ list: SettingsOrderListKind, _ id: String) -> NSPasteboard {
        SettingsDragState.shared.begin(list, id: id)
        return markerPasteboard()
    }

    /// The view that takes a drop at `point`: the deepest registered view whose frame holds it.
    private func dropTarget(at point: NSPoint) -> NSView? {
        var hits: [NSView] = []
        func walk(_ view: NSView) {
            if !view.registeredDraggedTypes.isEmpty, view.convert(view.bounds, to: nil).contains(point),
               !view.isHiddenOrHasHiddenAncestor { hits.append(view) }
            for subview in view.subviews { walk(subview) }
        }
        if let content = window.contentView { walk(content) }
        return hits.last
    }

    struct DropResult: Equatable {
        /// `draggingUpdated` answered an operation: the point takes this drag.
        let accepted: Bool
        let performed: Bool
    }

    /// Whether the point takes `board`, asked the way a drag moving over it does, and nothing more.
    func accepts(_ board: NSPasteboard, at point: NSPoint) -> Bool {
        sequence += 1
        guard let target = dropTarget(at: point) else { return false }
        let info = FakeDragInfo(window: window, at: point, pasteboard: board, sequence: sequence)
        _ = target.draggingEntered(info)
        let operation = target.draggingUpdated(info)
        target.draggingExited(info)
        settle(0.02)
        return operation != []
    }

    /// Drags `board` over `point` and, when the target accepts, drops it.
    @discardableResult
    func drop(_ board: NSPasteboard, at point: NSPoint) -> DropResult {
        sequence += 1
        guard let target = dropTarget(at: point) else { return DropResult(accepted: false, performed: false) }
        let info = FakeDragInfo(window: window, at: point, pasteboard: board, sequence: sequence)
        _ = target.draggingEntered(info)
        settle(0.05)
        let operation = target.draggingUpdated(info)
        guard operation != [] else {
            target.draggingExited(info)
            settle(0.1)
            return DropResult(accepted: false, performed: false)
        }
        _ = target.prepareForDragOperation(info)
        let performed = target.performDragOperation(info)
        target.concludeDragOperation(info)
        settle(0.6)
        return DropResult(accepted: true, performed: performed)
    }

    /// A drag held over a point, as AppKit sends it: entered once, then updated as often as the
    /// test says, and never dropped.
    @MainActor
    final class Hold {
        private let target: NSView
        private let info: FakeDragInfo
        fileprivate init(target: NSView, info: FakeDragInfo) { self.target = target; self.info = info }
        /// One `draggingUpdated`: the operation it answers.
        @discardableResult func update() -> NSDragOperation { target.draggingUpdated(info) }
        func end() { target.draggingExited(info) }
    }

    /// Enters a drag of `board` at `point` and keeps it there, or nil when no view takes drops at the point.
    func hold(_ board: NSPasteboard, at point: NSPoint) -> Hold? {
        sequence += 1
        guard let target = dropTarget(at: point) else { return nil }
        let info = FakeDragInfo(window: window, at: point, pasteboard: board, sequence: sequence)
        _ = target.draggingEntered(info)
        settle(0.2)
        return Hold(target: target, info: info)
    }

    /// Whether the picture `other` differs from `plain` over the row with this name, which is what
    /// the drop highlight, or the focus outline, does to it. Both pictures are of the window at scale 1.
    func rowDiffers(_ plain: NSBitmapImageRep, _ other: NSBitmapImageRep, row name: String, count: Int = 6) -> Bool {
        guard let row = rowFrame(name, count: count) else { return false }
        let height = CGFloat(plain.pixelsHigh)
        let rect = NSRect(x: row.minX + 6, y: height - row.maxY + 3, width: 440, height: row.height - 6)
        var different = 0
        for y in Int(rect.minY) ..< Int(rect.maxY) {
            for x in stride(from: Int(rect.minX), to: Int(rect.maxX), by: 2) {
                guard let a = plain.colorAt(x: x, y: y), let b = other.colorAt(x: x, y: y) else { continue }
                if abs(a.redComponent - b.redComponent) > 0.03 { different += 1 }
            }
        }
        return different > 40
    }

    /// The window's picture while `board` is held over `point`, not dropped.
    func pictureWhileHolding(_ board: NSPasteboard, at point: NSPoint, scale: CGFloat = 1) -> NSBitmapImageRep? {
        sequence += 1
        guard let target = dropTarget(at: point) else { return nil }
        let info = FakeDragInfo(window: window, at: point, pasteboard: board, sequence: sequence)
        _ = target.draggingEntered(info)
        settle(0.2)
        let rep = picture(scale: scale)
        target.draggingExited(info)
        settle(0.1)
        return rep
    }
}
