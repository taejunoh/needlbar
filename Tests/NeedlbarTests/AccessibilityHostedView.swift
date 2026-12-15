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
        var description: String { "\(role)|\(label)" }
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

    /// The accessibility frame (screen coordinates) of the first element with this role and label.
    func frame(role: String, label: String) -> NSRect? {
        guard let match = nodes.first(where: { $0.item.role == role && $0.item.label == label }) else { return nil }
        return (match.node.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue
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
        let role = (node.value(forKey: "accessibilityRole") as? String) ?? ""
        let label = (node.value(forKey: "accessibilityLabel") as? String) ?? ""
        let value = (node.value(forKey: "accessibilityValue") as? String) ?? ""
        let help = (node.value(forKey: "accessibilityHelp") as? String) ?? ""
        if !(node is NSView) { items.append((Item(role: role, label: label, value: value, help: help), node)) }
        for child in (node.value(forKey: "accessibilityChildren") as? [Any]) ?? [] {
            walk(child, into: &items, depth: depth + 1)
        }
    }
}
