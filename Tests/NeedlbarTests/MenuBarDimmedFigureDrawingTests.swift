import AppKit
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// How a last-known quota figure is drawn in the menu bar's two-line image
// (spec 2026-11-30 "label last-known quota" §5): lighter, the same size, still a template.
@Suite("MenuBarDimmedFigureDrawingTests", .serialized)
@MainActor
struct MenuBarDimmedFigureDrawingTests {
    private func segment(isDimmed: Bool) -> MenuBarDashboardSegment {
        .init(.ai, label: "Claude", primary: .init("64%", samples: ["100%", "—"], isDimmed: isDimmed))
    }

    private func layout(isDimmed: Bool, scale: CGFloat = 2) throws -> MenuBarDashboardTwoLineLayout {
        try #require(MenuBarDashboardTwoLineLayout.fit(
            segments: [segment(isDimmed: isDimmed)], width: 240, height: 22, scale: scale
        ))
    }

    /// The strongest alpha in the top half (the label) and in the bottom half (the figure).
    private func strongestAlpha(isDimmed: Bool, scale: CGFloat) throws -> (label: Int, figure: Int, isTemplate: Bool) {
        let image = try #require(MenuBarDashboardImageRenderer.render(
            layout: try layout(isDimmed: isDimmed, scale: scale), scale: scale
        ))
        let representation = try #require(image.representations.compactMap { $0 as? NSBitmapImageRep }.first)
        let bytes = try #require(representation.bitmapData)
        var label = 0
        var figure = 0
        for row in 0..<representation.pixelsHigh {
            for column in 0..<representation.pixelsWide {
                let alpha = Int(bytes[row * representation.bytesPerRow + column * 4 + 3])
                if row < representation.pixelsHigh / 2 {
                    label = max(label, alpha)
                } else {
                    figure = max(figure, alpha)
                }
            }
        }
        return (label, figure, image.isTemplate)
    }

    private func result(isDimmed: Bool, title: String = "AI CL 64%") -> MenuBarDashboardRenderResult {
        .init(
            layout: .compact,
            title: title,
            moduleIDs: [.ai],
            tooltip: "AI Claude 64%, last known, checked 08:00",
            hoverHelp: isDimmed ? "Claude 64%, last known, checked 08:00" : nil,
            segments: [segment(isDimmed: isDimmed)],
            textCandidates: [title]
        )
    }

    private func button(height: CGFloat) -> NSButton {
        let button = NSButton(frame: NSRect(x: 0, y: 0, width: 240, height: height))
        button.isBordered = false
        return button
    }

    @Test func theDimmedStrengthIsFiftyFivePercent() {
        #expect(MenuBarGlyphs.dimmedValueAlpha == 0.55)
    }

    @Test func aDimmedRunKeepsTheSizeAndInkOfAnUndimmedOne() throws {
        let plain = try layout(isDimmed: false)
        let dimmed = try layout(isDimmed: true)

        #expect(dimmed.size == plain.size)
        #expect(dimmed.columnOrigins == plain.columnOrigins)
        #expect(dimmed.runs.map(\.text) == ["Claude", "64%"])
        #expect(dimmed.runs.map(\.inkRect) == plain.runs.map(\.inkRect))
        #expect(dimmed.runs.map(\.baseline) == plain.runs.map(\.baseline))
        #expect(plain.runs.map(\.isDimmed) == [false, false])
        #expect(dimmed.runs.map(\.isDimmed) == [false, true])
        #expect(dimmed != plain)
    }

    @Test(arguments: [CGFloat(1), 2]) func theDimmedFigureIsDrawnLighterInATemplateImage(_ scale: CGFloat) throws {
        let plain = try strongestAlpha(isDimmed: false, scale: scale)
        let dimmed = try strongestAlpha(isDimmed: true, scale: scale)

        #expect(plain.isTemplate)
        #expect(dimmed.isTemplate)
        #expect(plain.figure > 0)
        // The label above the figure keeps its full strength.
        #expect(dimmed.label == plain.label)
        let ratio = Double(dimmed.figure) / Double(plain.figure)
        #expect(abs(ratio - 0.55) < 0.03)
    }

    @Test func aChangeToLastKnownWithTheSameTextInstallsANewImage() throws {
        let button = button(height: 24)
        let geometry = MenuBarDashboardButtonPresenter.Geometry(
            bounds: button.bounds.size, budget: 240, scale: 2, appearance: .aqua
        )
        let presenter = MenuBarDashboardButtonPresenter(
            button: button, width: { 240 }, setLength: { _ in }, geometry: { geometry }
        )

        presenter.present(result(isDimmed: false))
        let original = try #require(button.image)
        presenter.present(result(isDimmed: false))
        #expect(button.image === original)

        presenter.present(result(isDimmed: true))
        #expect(button.image !== original)
        #expect(button.image?.isTemplate == true)
        #expect(button.title.isEmpty)
        #expect(button.toolTip == "Claude 64%, last known, checked 08:00")
        #expect(button.accessibilityLabel() == "AI Claude 64%, last known, checked 08:00")
    }

    @Test func thePlainTitleShowsTheMarkedFigureWhenTheImageCannotBeUsed() {
        let button = button(height: 12)
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(result(isDimmed: true, title: "AI CL 64%?"))

        #expect(button.image == nil)
        #expect(button.title == "AI CL 64%?")
        #expect(button.accessibilityLabel() == "AI Claude 64%, last known, checked 08:00")
    }
}
