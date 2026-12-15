import AppKit
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

@Suite("MenuBarDashboardButtonPresenterTests", .serialized)
@MainActor
struct MenuBarDashboardButtonPresenterTests {
    @Test func presentInstallsTemplateImageAndPreservesButtonBehavior() throws {
        let button = button(height: 24)
        let target = NSObject()
        let action = #selector(NSObject.description)
        button.target = target
        button.action = action
        var length: CGFloat = 0
        let presenter = MenuBarDashboardButtonPresenter(
            button: button,
            width: { 240 },
            setLength: { length = $0 }
        )

        presenter.present(result())

        let image = try #require(button.image)
        #expect(image.isTemplate)
        #expect(button.imagePosition == .imageOnly)
        #expect(button.imageScaling == .scaleNone)
        #expect(button.title.isEmpty)
        #expect(button.toolTip == nil)
        #expect(button.accessibilityLabel() == "CPU 24%")
        #expect(button.target === target)
        #expect(button.action == action)
        #expect(length >= image.size.width + MenuBarDashboardTwoLineLayout.chrome)
        #expect(length <= 240)
    }

    @Test func validationFailureUsesTextThenTinyBudgetUsesAccessibleIconThenImageReturns() throws {
        let button = button(height: 24)
        var budget = 240.0
        var validationFails = true
        let presenter = MenuBarDashboardButtonPresenter(
            button: button,
            width: { budget },
            setLength: { _ in },
            validateImage: { _ in !validationFails }
        )

        presenter.present(result())
        #expect(button.image == nil)
        #expect(button.title == "CPU 24%")
        #expect(button.toolTip == nil)
        #expect(button.accessibilityLabel() == "CPU 24%")

        budget = 1
        presenter.present(result())
        #expect(button.title.isEmpty)
        #expect(button.image?.accessibilityDescription == "Needlbar")
        #expect(button.accessibilityLabel() == "Needlbar")

        validationFails = false
        budget = 240
        presenter.present(result())
        #expect(button.image?.isTemplate == true)
        #expect(button.title.isEmpty)
    }

    @Test func tinyBudgetFallbackIsTheNeedlbarGlyphTemplate() throws {
        let button = button(height: 24)
        var length: CGFloat = 0
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 1 }, setLength: { length = $0 })

        presenter.present(result())

        let image = try #require(button.image)
        #expect(image.isTemplate)
        #expect(image.size == NSSize(width: 18, height: 18))
        #expect(image.accessibilityDescription == "Needlbar")
        #expect(button.imagePosition == .imageOnly)
        #expect(button.accessibilityLabel() == "Needlbar")
        #expect(length == 22)
    }

    @Test func noSourceFileUsesTheGenericChartSymbol() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let sources = root.appendingPathComponent("Sources")
        let enumerator = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var offenders: [String] = []
        var scanned = 0
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            scanned += 1
            if try String(contentsOf: url, encoding: .utf8).contains("chart.bar.fill") {
                offenders.append(url.lastPathComponent)
            }
        }
        #expect(scanned > 0, "the source guard found no Swift files under \(sources.path)")
        #expect(offenders.isEmpty, "chart.bar.fill is back in: \(offenders)")
    }

    @Test func insufficientHeightUsesMeasuredTextFallback() {
        let button = button(height: 12)
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(result())

        #expect(button.image == nil)
        #expect(button.title == "CPU 24%")
        #expect(button.accessibilityLabel() == "CPU 24%")
    }

    @Test func identicalPresentationDoesNotReplaceInstalledImageButGeometryChangesDo() throws {
        let button = button(height: 24)
        var lengthAssignments = 0
        var geometry = MenuBarDashboardButtonPresenter.Geometry(
            bounds: button.bounds.size, budget: 240, scale: 2, appearance: .aqua
        )
        let presenter = MenuBarDashboardButtonPresenter(
            button: button,
            width: { 240 },
            setLength: { _ in lengthAssignments += 1 },
            geometry: { geometry }
        )

        presenter.present(result())
        let original = try #require(button.image)
        presenter.present(result())
        #expect(button.image === original)
        #expect(lengthAssignments == 1)

        geometry = .init(bounds: button.bounds.size, budget: 239, scale: 2, appearance: .aqua)
        presenter.present(result())
        #expect(button.image !== original)
    }

    @Test func heightBudgetScaleAndAppearanceChangesReplaceTheInstalledImage() throws {
        let button = button(height: 24)
        var geometry = MenuBarDashboardButtonPresenter.Geometry(
            bounds: button.bounds.size, budget: 240, scale: 2, appearance: .aqua
        )
        let presenter = MenuBarDashboardButtonPresenter(
            button: button,
            width: { 240 },
            setLength: { _ in },
            geometry: { geometry }
        )

        presenter.present(result())
        let first = try #require(button.image)

        button.frame.size.height = 25
        geometry = .init(bounds: button.bounds.size, budget: 240, scale: 2, appearance: .aqua)
        presenter.present(result())
        let heightImage = try #require(button.image)
        #expect(heightImage !== first)

        geometry = .init(bounds: button.bounds.size, budget: 239, scale: 2, appearance: .aqua)
        presenter.present(result())
        let budgetImage = try #require(button.image)
        #expect(budgetImage !== heightImage)

        geometry = .init(bounds: button.bounds.size, budget: 239, scale: 1, appearance: .aqua)
        presenter.present(result())
        let scaleImage = try #require(button.image)
        #expect(scaleImage !== budgetImage)

        geometry = .init(bounds: button.bounds.size, budget: 239, scale: 1, appearance: .darkAqua)
        presenter.present(result())
        #expect(button.image !== scaleImage)
    }

    @Test func frameChangeRefreshesCurrentPresentationAndReleasedPresenterDoesNotRetainObservers() async throws {
        let button = button(height: 24)
        var budget = 240.0
        weak var weakPresenter: MenuBarDashboardButtonPresenter?
        var presenter: MenuBarDashboardButtonPresenter? = .init(button: button, width: { budget }, setLength: { _ in })
        weakPresenter = presenter
        presenter?.present(result())
        let first = try #require(button.image)

        budget = 80
        button.frame.size.width = 80
        for _ in 0..<10 { await Task.yield() }
        #expect(button.image !== first || button.title != "")

        presenter = nil
        #expect(weakPresenter == nil)
    }

    @Test func textFallbackIncludesChromeAndNeverAllocatesPastBudget() {
        let button = button(height: 12)
        var assigned: CGFloat = 0
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 70 }, setLength: { assigned = $0 })

        presenter.present(result())

        #expect(button.title == "CPU 24%")
        #expect(assigned <= 70)
        #expect(assigned >= MenuBarDashboardTwoLineLayout.chrome)
    }

    @Test func textFallbackNeedsItsMeasuredWidthAndChrome() {
        let button = button(height: 12)
        let font = NSFont.menuFont(ofSize: 0)
        let exact = ceil(("CPU 24%" as NSString).size(withAttributes: [.font: font]).width + MenuBarDashboardTwoLineLayout.chrome)
        var budget = Double(exact - 1)
        var assigned: CGFloat = 0
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { budget }, setLength: { assigned = $0 })

        presenter.present(result())
        #expect(button.title.isEmpty)
        #expect(assigned == 22)

        budget = Double(exact)
        presenter.present(result())
        #expect(button.title == "CPU 24%")
        #expect(assigned == exact)
    }

    @Test func imageLengthNeverRoundsPastItsFractionalBudget() throws {
        let button = button(height: 24)
        let dashboard = result()
        let layout = try #require(MenuBarDashboardTwoLineLayout.fit(
            segments: dashboard.segments, width: 240, height: 24, scale: 2
        ))
        let budget = Double(layout.size.width + MenuBarDashboardTwoLineLayout.chrome + 0.25)
        var assigned: CGFloat = 0
        let presenter = MenuBarDashboardButtonPresenter(
            button: button,
            width: { budget },
            setLength: { assigned = $0 }
        )

        presenter.present(dashboard)

        #expect(button.image != nil)
        #expect(assigned <= CGFloat(budget))
    }

    @Test func aRefreshWithTheSameHoverHelpAssignsNoToolTipEvenWhenTheSegmentsChange() {
        let button = RecordingToolTipButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        button.isBordered = false
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(result(cpu: "24%", hoverHelp: "Claude 64%, last known, checked 08:00"))
        let afterFirst = button.assignedToolTips.count
        #expect(button.toolTip == "Claude 64%, last known, checked 08:00")
        #expect(afterFirst > 0)

        presenter.present(result(cpu: "25%", network: "↑1K", hoverHelp: "Claude 64%, last known, checked 08:00"))
        #expect(button.assignedToolTips.count == afterFirst)
    }

    @Test func aChangedHoverHelpClearsTheToolTipBeforeAssigningTheNewOne() {
        let button = RecordingToolTipButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        button.isBordered = false
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(result(hoverHelp: "Claude 64%, last known, checked 08:00"))
        let before = button.assignedToolTips.count
        presenter.present(result(hoverHelp: "Claude 63%, last known, checked 08:05"))

        let added: [String?] = Array(button.assignedToolTips.dropFirst(before))
        #expect(added == [nil, "Claude 63%, last known, checked 08:05"])
    }

    @Test func aNilHoverHelpAfterANonNilOneLeavesTheToolTipNil() {
        let button = RecordingToolTipButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        button.isBordered = false
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(result(hoverHelp: "Claude 64%, last known, checked 08:00"))
        presenter.present(result(hoverHelp: nil))

        #expect(button.toolTip == nil)
        #expect(button.assignedToolTips.last == .some(nil))
        let count = button.assignedToolTips.count
        presenter.present(result(cpu: "26%", hoverHelp: nil))
        #expect(button.assignedToolTips.count == count)
    }

    @Test func theToolTipNamesTheModulesTheImageLeavesOut() {
        let button = RecordingToolTipButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        button.isBordered = false
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(crowdedResult())

        #expect(button.toolTip == "Not shown: Disk, Network")
    }

    @Test func theHiddenLineFollowsTheQuotaPhraseOnItsOwnLine() {
        let button = RecordingToolTipButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        button.isBordered = false
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(crowdedResult(hoverHelp: "Claude 64%, last known, checked 2:05 PM", providerNames: ["Codex"]))

        #expect(button.toolTip == "Claude 64%, last known, checked 2:05 PM\nNot shown: Disk, Network, Codex")
    }

    @Test func aChangedLiveValueAssignsNoToolTipWhileTheHiddenListIsTheSame() {
        let button = RecordingToolTipButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        button.isBordered = false
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(crowdedResult(cpu: "24%"))
        let afterFirst = button.assignedToolTips.count
        #expect(afterFirst > 0)

        presenter.present(crowdedResult(cpu: "25%"))
        #expect(button.assignedToolTips.count == afterFirst)
    }

    @Test func aFailedValidationLeavesTheQuotaPhraseAloneAssignedOnce() {
        let button = RecordingToolTipButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        button.isBordered = false
        let presenter = MenuBarDashboardButtonPresenter(
            button: button, width: { 240 }, setLength: { _ in }, validateImage: { _ in false }
        )
        let help = "Claude 64%, last known, checked 2:05 PM"

        presenter.present(crowdedResult(hoverHelp: help))

        #expect(button.image == nil)
        #expect(button.toolTip == help)
        #expect(button.assignedToolTips == [nil, help])
    }

    @Test func nothingHiddenMeansNoHiddenLineEvenWithAProviderTheAIColumnLeavesOut() throws {
        let button = RecordingToolTipButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        button.isBordered = false
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(shownResult(providerNames: ["Codex"]))

        #expect(button.image != nil)
        #expect(button.toolTip == nil)
    }

    @Test func nothingHiddenWithALastKnownQuotaShowsTheQuotaPhraseAlone() throws {
        let button = RecordingToolTipButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        button.isBordered = false
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })
        let help = "Claude 64%, last known, checked 2:05 PM"

        presenter.present(shownResult(hoverHelp: help, providerNames: ["Codex"]))

        #expect(button.image != nil)
        #expect(button.toolTip == help)
    }

    @Test func theHoverHelpTextJoinsTheQuotaPhraseAndTheHiddenNames() {
        #expect(MenuBarHoverHelp.text(quotaHelp: nil, hiddenModules: [], hiddenProviderNames: []) == nil)
        #expect(MenuBarHoverHelp.text(quotaHelp: "Claude 64%", hiddenModules: [], hiddenProviderNames: []) == "Claude 64%")
        #expect(MenuBarHoverHelp.text(
            quotaHelp: nil, hiddenModules: [.disk, .network, .battery], hiddenProviderNames: []
        ) == "Not shown: Disk, Network, Battery")
        #expect(MenuBarHoverHelp.text(
            quotaHelp: "Claude 64%", hiddenModules: [.disk], hiddenProviderNames: ["Codex"]
        ) == "Claude 64%\nNot shown: Disk, Codex")
    }

    /// CPU, RAM and AI, all three shown: nothing is left out of the image.
    private func shownResult(
        hoverHelp: String? = nil,
        providerNames: [String] = []
    ) -> MenuBarDashboardRenderResult {
        let samples = ["100%", "—"]
        return .init(
            layout: .compact,
            title: "CPU 24%",
            moduleIDs: [.cpu, .memory, .ai],
            tooltip: "CPU 24%",
            hoverHelp: hoverHelp,
            overflowProviderNames: providerNames,
            segments: [
                .init(.cpu, label: "CPU", primary: .init("24%", samples: samples)),
                .init(.memory, label: "RAM", primary: .init("40%", samples: samples)),
                .init(.ai, label: "Claude", primary: .init("64%", samples: samples),
                      compactLabel: "CL", isKeptWhenCrowded: true),
            ],
            textCandidates: ["CPU 24%"]
        )
    }

    /// CPU, RAM, Disk, Network and AI (kept when crowded): the image shows CPU, RAM and AI.
    private func crowdedResult(
        cpu: String = "24%",
        hoverHelp: String? = nil,
        providerNames: [String] = []
    ) -> MenuBarDashboardRenderResult {
        let samples = ["100%", "—"]
        let segments: [MenuBarDashboardSegment] = [
            .init(.cpu, label: "CPU", primary: .init(cpu, samples: samples)),
            .init(.memory, label: "RAM", primary: .init("40%", samples: samples)),
            .init(.disk, label: "Disk", primary: .init("50%", samples: samples), compactLabel: "DSK"),
            .init(.network, label: "NET", primary: .init("↑1K", samples: ["↑999B", "—"]),
                  secondary: .init("↓2K", samples: ["↓999B", "—"])),
            .init(.ai, label: "Claude", primary: .init("64%", samples: samples),
                  compactLabel: "CL", isKeptWhenCrowded: true),
        ]
        return .init(
            layout: .compact,
            title: "CPU \(cpu)",
            moduleIDs: [.cpu, .memory, .ai],
            tooltip: "CPU \(cpu)",
            hoverHelp: hoverHelp,
            overflowProviderNames: providerNames,
            segments: segments,
            textCandidates: ["CPU \(cpu)"]
        )
    }

    private func button(height: CGFloat) -> NSButton {
        let button = NSButton(frame: NSRect(x: 0, y: 0, width: 240, height: height))
        button.isBordered = false
        return button
    }

    private func result(
        cpu: String = "24%",
        network: String? = nil,
        hoverHelp: String? = nil
    ) -> MenuBarDashboardRenderResult {
        var segments: [MenuBarDashboardSegment] = [
            .init(.cpu, label: "CPU", primary: .init(cpu, samples: ["100%", "—"])),
        ]
        if let network {
            segments.append(.init(
                .network, label: "NET",
                primary: .init(network, samples: ["↑999B", "—"]),
                secondary: .init("↓2K", samples: ["↓999B", "—"])
            ))
        }
        return .init(
            layout: .compact,
            title: "CPU \(cpu)",
            moduleIDs: [.cpu],
            tooltip: "CPU \(cpu)",
            hoverHelp: hoverHelp,
            segments: segments,
            textCandidates: ["CPU \(cpu)"]
        )
    }
}

/// Records every value assigned to `toolTip`, including repeats of an unchanged one.
@MainActor
private final class RecordingToolTipButton: NSButton {
    private(set) var assignedToolTips: [String?] = []

    override var toolTip: String? {
        get { super.toolTip }
        set {
            assignedToolTips.append(newValue)
            super.toolTip = newValue
        }
    }
}
