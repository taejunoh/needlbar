// SettingsPreviewView.swift
import AppKit
import NeedlbarCore
import SwiftUI

/// The sentence under the menu bar preview: what the status item shows, and what is turned on
/// for the menu bar but did not fit.
enum MenuBarPreviewCaption {
    /// "Showing CPU, RAM and AI. Not shown: Disk, Network, Battery." `shown` is what the status
    /// item draws (`moduleIDs`), `configured` what is on for the menu bar (`configuredModuleIDs`).
    /// The second sentence is there only when something is left out. With nothing drawn the item
    /// is the Needlbar icon.
    static func text(shown: [MonitorModuleID], configured: [MonitorModuleID]) -> String {
        let leftOut = configured.filter { !shown.contains($0) }
        var text = shown.isEmpty ? "Showing the Needlbar icon." : "Showing \(list(shown))."
        if !leftOut.isEmpty {
            text += " Not shown: \(leftOut.map(\.listTitle).joined(separator: ", "))."
        }
        return text
    }

    private static func list(_ modules: [MonitorModuleID]) -> String {
        let names = modules.map(\.listTitle)
        guard names.count > 1, let last = names.last else { return names.joined() }
        return "\(names.dropLast().joined(separator: ", ")) and \(last)"
    }
}

/// The status item as the menu bar's own renderer draws it at 240 available width, on a strip
/// that stands for the menu bar, and the caption under it. It updates with every change.
@MainActor
struct SettingsPreviewView: View {
    static let stripWidth: CGFloat = 480
    static let stripHeight: CGFloat = 32
    static let imageInset: CGFloat = 12

    @ObservedObject var model: SettingsPreviewModel
    @Environment(\.displayScale) private var scale

    /// The status item as the menu bar draws it at 240 available width. Nil when the width allows
    /// only the icon.
    static func layout(for result: MenuBarDashboardRenderResult, scale: CGFloat) -> MenuBarDashboardTwoLineLayout? {
        MenuBarDashboardTwoLineLayout.fit(segments: result.segments, width: 240, height: 22, scale: scale)
    }

    /// What the strip shows, said in words. `shown` is what the two-line image draws, which is also
    /// what the caption's "Not shown" list counts; `result.moduleIDs` belongs to the
    /// one-line title and can leave out a module the image does draw.
    static func caption(for result: MenuBarDashboardRenderResult, scale: CGFloat) -> String {
        MenuBarPreviewCaption.text(
            shown: layout(for: result, scale: scale)?.moduleIDs ?? [], configured: result.configuredModuleIDs)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            strip
            Text(Self.caption(for: model.result, scale: scale))
                .font(DesignStyle.label)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var strip: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            statusItem.padding(.trailing, Self.imageInset)
        }
        .frame(maxWidth: Self.stripWidth)
        .frame(height: Self.stripHeight)
        .background(DesignStyle.previewStrip, in: RoundedRectangle(cornerRadius: 6))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Menu bar preview")
        .accessibilityValue(model.result.accessibilityText)
    }

    @ViewBuilder private var statusItem: some View {
        if let layout = Self.layout(for: model.result, scale: scale),
           let image = MenuBarDashboardImageRenderer.render(layout: layout, scale: scale) {
            Image(nsImage: image)
        } else {
            NeedlbarGlyphShape().frame(width: 18, height: 18)
        }
    }
}
