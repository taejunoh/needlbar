import AppKit
import SwiftUI
import Testing

/// Hosts a real view in an offscreen window and keeps it alive for `body`, so its
/// controls can be read and pressed through the accessibility tree. Nothing here
/// launches an app or touches the user's screen.
@MainActor
final class AccessibilityHostedView {
    struct Item: CustomStringConvertible {
        let role: String
        let label: String
        /// A plain `Text` carries its words here, not in its label.
        var value = ""
        /// The accessibility help (AXHelp), which is where a hint is spoken from.
        var help = ""
        /// The accessibility title (AXTitle): where a pull-down button keeps its words on some systems.
        var title = ""
        var description: String { "\(role)|\(label)|\(title)" }
    }

    private let host: NSView
    private let window: NSWindow

    @discardableResult
    convenience init<Content: View>(
        _ content: Content,
        width: CGFloat = 320,
        body: (AccessibilityHostedView) throws -> Void = { _ in }
    ) throws {
        let hosting = NSHostingView(rootView: content.frame(width: width, alignment: .topLeading))
        try self.init(view: hosting, width: width, body: body)
    }

    @discardableResult
    init(
        view: NSView,
        width: CGFloat = 320,
        body: (AccessibilityHostedView) throws -> Void = { _ in }
    ) throws {
        let application = NSApplication.shared
        let wasEnhanced = application.value(forKey: "accessibilityEnhancedUserInterface") as? Bool ?? false
        application.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        defer { application.setValue(wasEnhanced, forKey: "accessibilityEnhancedUserInterface") }

        let frame = NSRect(x: 0, y: 0, width: width, height: max(200, view.fittingSize.height))
        view.frame = frame
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        host = view
        self.window = window
        defer { window.close() }
        settle()
        try body(self)
    }

    func settle() {
        for _ in 0..<3 {
            window.display()
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }
    }

    var items: [Item] { nodes.map(\.item) }

    var buttons: [String] { items.filter { $0.role == "AXButton" }.map(\.label) }

    /// The words of every plain text on screen, in order.
    var staticTexts: [String] { items.filter { $0.role == "AXStaticText" }.map(\.value) }

    /// Whether the first button with this label is enabled, or nil when there is none.
    func isButtonEnabled(_ title: String) -> Bool? {
        guard let button = nodes.first(where: { $0.item.role == "AXButton" && $0.item.label == title }) else { return nil }
        return button.node.value(forKey: "accessibilityEnabled") as? Bool
    }

    func press(_ title: String) throws {
        let button = try #require(nodes.first { $0.item.role == "AXButton" && $0.item.label == title })
        let pressed = (button.node as? NSAccessibilityButton)?.accessibilityPerformPress()
            ?? (button.node.perform(NSSelectorFromString("accessibilityPerformPress")) != nil)
        #expect(pressed)
        settle()
    }

    /// Presses the first element with this role and label, as VoiceOver's "press" would: the
    /// triangle of a disclosure, for one.
    func press(role: String, label: String) throws {
        let node = try #require(nodes.first { $0.item.role == role && $0.item.label == label })
        let pressed = node.node.perform(NSSelectorFromString("accessibilityPerformPress")) != nil
        #expect(pressed)
        settle()
    }

    /// The pasteboard types the hosted views accept as a drop target. SwiftUI registers them for
    /// `dropDestination`; a view with none accepts no drop.
    func registeredDragTypes() -> Set<NSPasteboard.PasteboardType> {
        func collect(_ view: NSView) -> Set<NSPasteboard.PasteboardType> {
            view.subviews.reduce(Set(view.registeredDraggedTypes)) { $0.union(collect($1)) }
        }
        return collect(host)
    }

    /// The names of the custom actions VoiceOver offers on the first element with this label
    /// ("Move Up", "Move Down"), or an empty list when it has none.
    func customActionNames(label: String) -> [String] {
        guard let match = nodes.first(where: { $0.item.label == label && !customActions(of: $0.node).isEmpty }) else { return [] }
        return customActions(of: match.node).map(\.name)
    }

    /// Performs the custom action as VoiceOver would, on the first element with this label that
    /// offers it. False when there is none or the action reports it did nothing.
    @discardableResult
    func performCustomAction(_ name: String, label: String) -> Bool {
        for candidate in nodes where candidate.item.label == label {
            if let action = customActions(of: candidate.node).first(where: { $0.name == name }) {
                let done = action.handler?() ?? false
                settle()
                return done
            }
        }
        return false
    }

    private func customActions(of node: NSObject) -> [NSAccessibilityCustomAction] {
        guard node.responds(to: NSSelectorFromString("accessibilityCustomActions")) else { return [] }
        return (node.value(forKey: "accessibilityCustomActions") as? [NSAccessibilityCustomAction]) ?? []
    }

    /// The accessibility frame (screen coordinates) of the first element with this role and label.
    func frame(role: String, label: String) -> NSRect? {
        guard let match = nodes.first(where: { $0.item.role == role && $0.item.label == label }) else { return nil }
        return (match.node.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue
    }

    /// The accessibility frame (screen coordinates) of the first element with this label whose value
    /// ends with `valueSuffix`, whatever its role: a list row is an element of no particular role
    /// that carries its name, its place ("3 of 6") and the move actions.
    func frame(label: String, valueSuffix: String) -> NSRect? {
        guard let match = nodes.first(where: { $0.item.label == label && $0.item.value.hasSuffix(valueSuffix) }) else { return nil }
        return (match.node.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue
    }

    /// The accessibility frame (screen coordinates) of the first element with this role whose value
    /// is `value`: a plain `Text` carries its words there, with an empty label.
    func frame(role: String, value: String) -> NSRect? {
        guard let match = nodes.first(where: { $0.item.role == role && $0.item.value == value }) else { return nil }
        return (match.node.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue
    }

    /// The lowest edge, measured from the top of the hosted view, of anything that has words, a
    /// label or a value: how tall the content is when the view is given room.
    func contentBottom() -> CGFloat {
        var bottom: CGFloat = 0
        for node in nodes where !(node.item.label.isEmpty && node.item.value.isEmpty) {
            guard node.node.responds(to: NSSelectorFromString("accessibilityFrame")),
                  let frame = (node.node.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue,
                  frame.height > 0 else { continue }
            bottom = max(bottom, viewRect(forAccessibilityFrame: frame).maxY)
        }
        return bottom
    }

    // MARK: What is drawn

    /// An accessibility frame (screen coordinates) as a rectangle in the hosted view, measured
    /// from its top left. The window sits at the screen's origin, so only the y axis is flipped.
    func viewRect(forAccessibilityFrame frame: NSRect) -> NSRect {
        let inWindow = window.convertFromScreen(frame)
        let inView = host.convert(inWindow, from: nil)
        let top = host.isFlipped ? inView.minY : host.bounds.height - inView.maxY
        return NSRect(x: inView.minX, y: top, width: inView.width, height: inView.height)
    }

    /// The tooltip that hovering the mouse at (`x`, `y`) would show, with `y` measured from the top
    /// of the hosted view, or `nil` when there is none there. SwiftUI's `.help` registers no
    /// `NSView.toolTip`; AppKit asks the hosting view's dynamic tooltip manager what is under the
    /// pointer, and this asks the same question. That manager is private API: if it is missing the
    /// answer is also `nil`, so a test that expects a tooltip fails rather than passes.
    func toolTip(x: CGFloat, y: CGFloat) -> String? {
        guard let manager = host.value(forKey: "_dynamicToolTipManager") as? NSObject else { return nil }
        let selector = NSSelectorFromString("dynamicToolTipStringAtPoint:trackingRect:")
        guard manager.responds(to: selector) else { return nil }
        typealias Query = @convention(c) (AnyObject, Selector, NSPoint, UnsafeMutablePointer<NSRect>?) -> Unmanaged<NSString>?
        let query = unsafeBitCast(manager.method(for: selector), to: Query.self)
        var rect = NSRect.zero
        let point = NSPoint(x: x, y: host.isFlipped ? y : host.bounds.height - y)
        return query(manager, selector, point, &rect)?.takeUnretainedValue() as String?
    }

    /// The hosted view drawn at `scale` pixels per point, to look at what a view puts on screen
    /// rather than at what it says to VoiceOver.
    func bitmap(scale: CGFloat = 2) -> DrawnBitmap? {
        host.layoutSubtreeIfNeeded()
        let size = host.bounds.size
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        return DrawnBitmap(rep: rep, scale: scale)
    }

    /// Sends a ⌘-key to the hosting window the way a keyboard would, so a SwiftUI
    /// `.keyboardShortcut` can be checked without reading it back. True when a control took it.
    func pressKeyEquivalent(_ characters: String, modifiers: NSEvent.ModifierFlags = .command) -> Bool {
        guard let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
            windowNumber: window.windowNumber, context: nil,
            characters: characters, charactersIgnoringModifiers: characters,
            isARepeat: false, keyCode: 0)
        else { return false }
        let handled = window.performKeyEquivalent(with: event)
        settle()
        return handled
    }

    private var nodes: [(item: Item, node: NSObject)] {
        var collected: [(item: Item, node: NSObject)] = []
        Self.walk(host, into: &collected, depth: 0)
        return collected
    }

    private static func walk(_ element: Any, into items: inout [(item: Item, node: NSObject)], depth: Int) {
        guard depth < 40, let node = element as? NSObject else { return }
        // A source list's outline rows are not key-value coding compliant for these keys, and
        // asking them raises. A node that does not answer a key has nothing to report for it.
        func read(_ key: String) -> Any? {
            node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil
        }
        let role = (read("accessibilityRole") as? String) ?? ""
        let label = (read("accessibilityLabel") as? String) ?? ""
        // A switch or check box reports its state as a number.
        let raw = read("accessibilityValue")
        // An element that is not a control keeps the words of `accessibilityValue(_:)` as its value
        // description (a row's position, a label-and-value row's value).
        let value = (raw as? String) ?? (raw as? NSNumber)?.stringValue
            ?? (read("accessibilityValueDescription") as? String) ?? ""
        let help = (read("accessibilityHelp") as? String) ?? ""
        // A pull-down button's title comes back as an attributed string.
        let title = (read("accessibilityTitle") as? String) ?? (read("accessibilityTitle") as? NSAttributedString)?.string ?? ""
        if !(node is NSView) { items.append((Item(role: role, label: label, value: value, help: help, title: title), node)) }
        for child in (read("accessibilityChildren") as? [Any]) ?? [] {
            walk(child, into: &items, depth: depth + 1)
        }
    }
}

/// A rendered view: where it has ink, found by comparing each pixel with the one at the far right
/// of the band that is looked at (the surface behind the content).
struct DrawnBitmap {
    let rep: NSBitmapImageRep
    let scale: CGFloat

    /// The columns (in points) that carry ink within `rect` (in points from the top left). Ink
    /// is any pixel that differs from the pixel at the right end of the rectangle's middle row.
    func inkColumns(in rect: NSRect, background: NSPoint? = nil) -> [CGFloat] {
        let x0 = max(0, Int(rect.minX * scale)), x1 = min(rep.pixelsWide, Int(rect.maxX * scale))
        let y0 = max(0, Int(rect.minY * scale)), y1 = min(rep.pixelsHigh, Int(rect.maxY * scale))
        guard x1 > x0, y1 > y0 else { return [] }
        let reference = background.map { (Int($0.x * scale), Int($0.y * scale)) } ?? (x1 - 1, (y0 + y1) / 2)
        guard let base = rep.colorAt(x: reference.0, y: reference.1)?.usingColorSpace(.deviceRGB) else { return [] }
        var columns: [CGFloat] = []
        for x in x0 ..< x1 {
            for y in y0 ..< y1 {
                guard let colour = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                let difference = max(
                    abs(colour.redComponent - base.redComponent), abs(colour.greenComponent - base.greenComponent),
                    abs(colour.blueComponent - base.blueComponent), abs(colour.alphaComponent - base.alphaComponent))
                if difference > 0.25 {
                    columns.append(CGFloat(x) / scale)
                    break
                }
            }
        }
        return columns
    }

    /// How strongly the strongest pixel in `rect` differs from the surface behind it, 0 to 1: the
    /// drawn strength of a text or a line, which a dimmed one shows as a smaller number. The
    /// surface is the pixel at `background` (points from the top left), or the right end of the
    /// rectangle's middle row.
    func strongestInk(in rect: NSRect, background: NSPoint? = nil) -> CGFloat {
        let x0 = max(0, Int(rect.minX * scale)), x1 = min(rep.pixelsWide, Int(rect.maxX * scale))
        let y0 = max(0, Int(rect.minY * scale)), y1 = min(rep.pixelsHigh, Int(rect.maxY * scale))
        guard x1 > x0, y1 > y0 else { return 0 }
        let reference = background.map { (Int($0.x * scale), Int($0.y * scale)) } ?? (x1 - 1, (y0 + y1) / 2)
        guard let base = rep.colorAt(x: reference.0, y: reference.1)?.usingColorSpace(.deviceRGB) else { return 0 }
        var strongest: CGFloat = 0
        for x in x0 ..< x1 {
            for y in y0 ..< y1 {
                guard let colour = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                strongest = max(
                    strongest, abs(colour.redComponent - base.redComponent),
                    abs(colour.greenComponent - base.greenComponent), abs(colour.blueComponent - base.blueComponent))
            }
        }
        return strongest
    }

    /// The right end of the first run of ink that is followed by a gap of at least `gap` points.
    func firstRunEnd(in rect: NSRect, gap: CGFloat) -> CGFloat? {
        let columns = inkColumns(in: rect)
        guard var end = columns.first else { return nil }
        for column in columns.dropFirst() {
            if column - end >= gap { return end }
            end = column
        }
        return end
    }
}
