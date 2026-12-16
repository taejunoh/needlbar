import AppKit
import SwiftUI

/// The page's title, drawn in the title bar over the page pane. The window hides its own title,
/// which AppKit draws right after the window buttons and so straddles the sidebar's edge; the
/// window's `title` is still set, which VoiceOver and the Window menu read. The text is hidden
/// from accessibility because the window title already says it, and takes no mouse events, so the
/// strip still drags the window.
///
/// It is drawn over `SettingsTitleSurfaceView`, which hides what a scrolled page has under the
/// title bar. Both are hosted by the controller above the page: a SwiftUI scroll view is an
/// AppKit view that extends under the title bar and is drawn above anything SwiftUI draws beside it.
struct SettingsTitleText: View {
    let title: String
    @Environment(\.controlActiveState) private var controlActiveState

    var body: some View {
        Text(title)
            .font(Self.font)
            .lineLimit(1)
            .truncationMode(.tail)
            .foregroundStyle(Color(nsColor: .windowFrameTextColor))
            .opacity(Self.titleOpacity(isActive: controlActiveState != .inactive))
            .padding(.horizontal, SettingsWindowMetrics.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The system's title font, so the size and weight are the window title's.
    static var font: Font { Font(NSFont.titleBarFont(ofSize: 0)) }

    /// The system title dims when its window is not the active one.
    nonisolated static func titleOpacity(isActive: Bool) -> Double { isActive ? 1 : 0.5 }
}

/// The strip over the page pane, and nothing over the sidebar: what the controller hosts.
struct SettingsTitleStripOverlay: View {
    @ObservedObject var navigation: SettingsNavigation

    var body: some View {
        HStack(spacing: 0) {
            // The sidebar and its divider.
            Color.clear.frame(width: SettingsWindowMetrics.sidebarWidth + 1)
            SettingsTitleText(title: navigation.page.title)
        }
        // The hosting view is the title bar itself, which is its own top safe area.
        .ignoresSafeArea()
    }
}

/// Hosts the title text above the page. It takes no mouse events, so a click or drag in the strip
/// goes to the title bar below it as it did before, and it is not an accessibility element.
final class SettingsTitleStripHostingView: NSHostingView<SettingsTitleStripOverlay> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    /// The view is the title bar, which is the window's top safe area: it has none of its own to keep clear.
    override var safeAreaInsets: NSEdgeInsets { NSEdgeInsets() }
    override func isAccessibilityElement() -> Bool { false }
}

/// What the title is drawn on: the window's own background, which is what every page's canvas
/// is (grey linked against macOS 14 or 15, white against 27). It hides what a scrolled page has
/// under the title bar, and the strip has the page's own background. The window paints that
/// background as a material, which is not `NSColor.windowBackgroundColor` filled (a different
/// grey), so this is the same material, behind the window as the window's own is.
final class SettingsTitleSurfaceView: NSVisualEffectView {
    init() {
        super.init(frame: .zero)
        material = .windowBackground
        blendingMode = .behindWindow
        state = .followsWindowActiveState
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func isAccessibilityElement() -> Bool { false }
}
