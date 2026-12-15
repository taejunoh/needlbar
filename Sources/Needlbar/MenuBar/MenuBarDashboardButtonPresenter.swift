import AppKit
import Foundation
import NeedlbarCore

/// The status item's hover help for the two-line image: the quota phrase, then the names of
/// what the image leaves out. Names only, no figures, so it changes only when the
/// configuration, the screen or a quota state changes.
enum MenuBarHoverHelp {
    static func text(
        quotaHelp: String?,
        hiddenModules: [MonitorModuleID],
        hiddenProviderNames: [String]
    ) -> String? {
        let names = hiddenModules.map(\.title) + hiddenProviderNames
        let hidden = names.isEmpty ? nil : "Not shown: " + names.joined(separator: ", ")
        let lines = [quotaHelp, hidden].compactMap { $0 }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
}

@MainActor
final class MenuBarDashboardButtonPresenter {
    struct Geometry: Equatable {
        let bounds: NSSize
        let budget: Double
        let scale: CGFloat
        let appearance: NSAppearance.Name
    }

    private struct Key: Equatable {
        let result: MenuBarDashboardRenderResult
        let height: CGFloat
        let budget: Double
        let scale: CGFloat
        let appearance: NSAppearance.Name

        init(result: MenuBarDashboardRenderResult, geometry: Geometry) {
            self.result = result
            height = geometry.bounds.height
            budget = geometry.budget
            scale = geometry.scale
            appearance = geometry.appearance
        }
    }

    private static let chrome = MenuBarDashboardTwoLineLayout.chrome
    private let button: NSButton
    private let readGeometry: () -> Geometry
    private let setLength: (CGFloat) -> Void
    private let imageValidationOverride: ((NSImage) -> Bool)?
    private let observations = ObservationBag()
    private var latestResult: MenuBarDashboardRenderResult?
    private var cachedKey: Key?
    private var applying = false

    init(
        button: NSButton,
        width: @escaping () -> Double,
        setLength: @escaping (CGFloat) -> Void,
        geometry: (() -> Geometry)? = nil,
        validateImage: ((NSImage) -> Bool)? = nil
    ) {
        self.button = button
        self.setLength = setLength
        imageValidationOverride = validateImage
        if let geometry {
            readGeometry = geometry
        } else {
            readGeometry = { [weak button] in
                let button = button
                return Geometry(
                    bounds: button?.bounds.size ?? .zero,
                    budget: width(),
                    scale: button?.window?.backingScaleFactor ?? 1,
                    appearance: button?.effectiveAppearance.name ?? .aqua
                )
            }
        }
        button.postsFrameChangedNotifications = true
        button.postsBoundsChangedNotifications = true
        observeGeometryChanges()
    }

    func present(_ result: MenuBarDashboardRenderResult) {
        latestResult = result
        refresh()
    }

    func refresh() {
        guard !applying, let result = latestResult else { return }
        let geometry = normalized(readGeometry())
        let key = Key(result: result, geometry: geometry)
        guard cachedKey != key else { return }

        applying = true
        defer { applying = false }
        // `toolTip` is written once per refresh, in the branch that wins (see `applyHoverHelp`).
        button.setAccessibilityElement(true)

        if let layout = MenuBarDashboardTwoLineLayout.fit(
            segments: result.segments,
            width: CGFloat(geometry.budget),
            height: geometry.bounds.height,
            scale: geometry.scale
        ), let image = MenuBarDashboardImageRenderer.render(layout: layout, scale: geometry.scale) {
            installImage(image, label: result.tooltip)
            let length = layout.size.width + Self.chrome
            setLength(length)
            button.layoutSubtreeIfNeeded()
            if validate(image), imageValidationOverride?(image) ?? true {
                // The hidden line appears only when a module is hidden: with nothing hidden the
                // help is the quota phrase alone, as before.
                let hiddenModules = result.segments.map(\.moduleID).filter { !layout.moduleIDs.contains($0) }
                applyHoverHelp(MenuBarHoverHelp.text(
                    quotaHelp: result.hoverHelp,
                    hiddenModules: hiddenModules,
                    hiddenProviderNames: !hiddenModules.isEmpty && layout.moduleIDs.contains(.ai)
                        ? result.overflowProviderNames : []
                ))
                cachedKey = Key(result: result, geometry: normalized(readGeometry()))
                return
            }
        }

        // The text fit depends on live value widths, so a hidden list here could change
        // on every refresh; the text and icon fallbacks keep the quota phrase alone.
        if installText(result, geometry: geometry) {
            applyHoverHelp(result.hoverHelp)
            cachedKey = Key(result: result, geometry: normalized(readGeometry()))
            return
        }

        installIcon()
        applyHoverHelp(result.hoverHelp)
        cachedKey = Key(result: result, geometry: normalized(readGeometry()))
    }

    /// Sets the button's hover help only when it changes.
    ///
    /// On macOS 27 AppKit can miss the pointer leaving a remotely hosted status item and keep
    /// its tooltip as showing. Every later assignment to `toolTip`, even of an unchanged
    /// string, then shows it again at the current pointer position, so it follows the pointer
    /// around. Assigning nil first, then the new value, clears that state; not assigning at
    /// all leaves it as it is. Needlbar refreshes every few seconds, so it assigns only on a
    /// real change.
    private func applyHoverHelp(_ text: String?) {
        if button.toolTip == text { return }
        button.toolTip = nil
        button.toolTip = text
    }

    private func installImage(_ image: NSImage, label: String) {
        button.attributedTitle = NSAttributedString()
        button.title = ""
        button.image = image
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleNone
        button.setAccessibilityElement(true)
        button.setAccessibilityLabel(label)
    }

    private func installText(_ result: MenuBarDashboardRenderResult, geometry: Geometry) -> Bool {
        let candidates = result.textCandidates.isEmpty
            ? (result.title.isEmpty ? [] : [result.title])
            : result.textCandidates
        let font = NSFont.menuFont(ofSize: 0)
        for candidate in candidates where !candidate.isEmpty {
            let textWidth = ceil((candidate as NSString).size(withAttributes: [.font: font]).width)
            let total = ceil(textWidth + Self.chrome)
            guard textWidth.isFinite,
                  total.isFinite,
                  geometry.budget >= 22,
                  total <= CGFloat(geometry.budget) else {
                continue
            }
            button.attributedTitle = NSAttributedString()
            button.image = nil
            button.imagePosition = .noImage
            button.imageScaling = .scaleNone
            button.font = font
            button.title = candidate
            setLength(total)
            button.layoutSubtreeIfNeeded()
            guard let cell = button.cell else { continue }
            let titleRect = cell.titleRect(forBounds: button.bounds)
            guard titleRect.width >= textWidth else { continue }
            button.setAccessibilityElement(true)
            button.setAccessibilityLabel(result.tooltip)
            return true
        }
        return false
    }

    private func installIcon() {
        button.attributedTitle = NSAttributedString()
        button.title = ""
        button.image = NeedlbarGlyph.templateImage()
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.setAccessibilityElement(true)
        button.setAccessibilityLabel("Needlbar")
        setLength(22)
    }

    private func validate(_ image: NSImage) -> Bool {
        guard let cell = button.cell else { return false }
        let rect = cell.imageRect(forBounds: button.bounds)
        return rect.width >= image.size.width
            && rect.height >= image.size.height
            && button.bounds.contains(rect)
    }

    private func normalized(_ raw: Geometry) -> Geometry {
        let budget: Double
        if raw.budget == .infinity {
            budget = 240
        } else if raw.budget.isFinite {
            budget = min(240, max(0, raw.budget))
        } else {
            budget = 0
        }
        let scale = raw.scale.isFinite && raw.scale > 0 ? raw.scale : 1
        return .init(bounds: raw.bounds, budget: budget, scale: scale, appearance: raw.appearance)
    }

    private func observeGeometryChanges() {
        let center = NotificationCenter.default
        let refresh: @Sendable () -> Void = { [weak self] in
            Task { @MainActor [weak self] in self?.refresh() }
        }
        observations.tokens.append(center.addObserver(
            forName: NSView.frameDidChangeNotification, object: button, queue: .main
        ) { _ in refresh() })
        observations.tokens.append(center.addObserver(
            forName: NSView.boundsDidChangeNotification, object: button, queue: .main
        ) { _ in refresh() })
        observations.tokens.append(center.addObserver(
            forName: NSWindow.didChangeBackingPropertiesNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let window = notification.object as? NSWindow else { return }
            Task { @MainActor [weak self] in
                guard let self, window === self.button.window else { return }
                self.refresh()
            }
        })
        observations.tokens.append(center.addObserver(
            forName: NSWindow.didChangeScreenNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let window = notification.object as? NSWindow else { return }
            Task { @MainActor [weak self] in
                guard let self, window === self.button.window else { return }
                self.refresh()
            }
        })
        observations.tokens.append(center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { _ in refresh() })
        if let application = NSApp {
            observations.appearance = application.observe(\.effectiveAppearance, options: [.new]) { _, _ in
                refresh()
            }
        }
    }
}

private final class ObservationBag {
    var tokens: [NSObjectProtocol] = []
    var appearance: NSKeyValueObservation?

    deinit {
        tokens.forEach(NotificationCenter.default.removeObserver)
        appearance?.invalidate()
    }
}
