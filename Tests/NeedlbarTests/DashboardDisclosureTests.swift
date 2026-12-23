import AppKit
import SwiftUI
import Testing
@testable import NeedlbarApp

/// The "› Quota details" and "› Additional addresses" lines: the arrow is drawn as strongly as the
/// caption beside it, and VoiceOver still finds a disclosure triangle that opens and closes.
@Suite(.serialized, .mainActorHangGuard)
@MainActor
struct DashboardDisclosureTests {
    private nonisolated static let padding: CGFloat = 20

    /// The disclosure on the panel's opaque background, its left edge at `padding`.
    private static func hosted(
        _ scheme: ColorScheme, open: Bool, setExpanded: @escaping (Bool) -> Void = { _ in },
        body: (AccessibilityHostedView) throws -> Void
    ) throws {
        let line = DashboardDisclosure(title: "Quota details", hint: "A hint.", isExpanded: open, setExpanded: setExpanded)
            .padding(padding)
            .background(scheme == .dark ? Color.black : Color.white)
            .environment(\.colorScheme, scheme)
        try AccessibilityHostedView(line, width: 200, body: body)
    }

    @Test func theArrowIsAsStrongAsItsCaption() throws {
        for scheme in [ColorScheme.light, .dark] {
            for open in [false, true] {
                try Self.hosted(scheme, open: open) { hosted in
                    let bitmap = try #require(hosted.bitmap(scale: 4))
                    let surface = NSPoint(x: Self.padding + 1, y: 6)
                    func ink(_ x: CGFloat, _ width: CGFloat) -> CGFloat {
                        bitmap.strongestInk(
                            in: NSRect(x: Self.padding + x, y: Self.padding, width: width, height: 16), background: surface)
                    }
                    // The arrow has the first 8 pt, then a 4 pt gap, then the caption.
                    let arrow = ink(0, 9), caption = ink(12, 40)
                    #expect(caption > 0.3, "\(scheme) open=\(open): the caption is not where the test looks")
                    #expect(abs(arrow - caption) < 0.08, "\(scheme) open=\(open): arrow \(arrow), caption \(caption)")
                }
            }
        }
    }

    @Test func voiceOverFindsADisclosureTriangleThatToggles() throws {
        for open in [false, true] {
            var asked: [Bool] = []
            try Self.hosted(.light, open: open, setExpanded: { asked.append($0) }) { hosted in
                let found = hosted.items.filter { $0.label == "Quota details" }
                #expect(found.map(\.role) == ["AXDisclosureTriangle"], "\(found)")
                #expect(found.first?.help == "A hint.")
                try hosted.press(role: "AXDisclosureTriangle", label: "Quota details")
                #expect(asked == [!open])
            }
        }
    }
}
