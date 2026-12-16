import SwiftUI
@testable import NeedlbarApp

/// How the tests host a Settings page group: inside a grouped form, as the page draws it, and
/// tall enough that the form builds every row. A form is scroll-backed and has no height of
/// its own, so a test that reads its rows must give it one.
extension SettingsView {
    func hostedClaudeQuotaForm(height: CGFloat = 900) -> some View {
        Form { Section { claudeQuotaRows } }.formStyle(.grouped).frame(height: height)
    }

    /// The whole window content on `page`. The page's own state (a failed open, the status-line
    /// bridge) lives in this view, so the view itself is what is hosted, not a part of it. Host
    /// it 720 wide: the sidebar takes 200 of that.
    func hostedPage(_ page: SettingsStudioPage, height: CGFloat = 900) -> some View {
        navigation.page = page
        return self.frame(width: SettingsWindowMetrics.contentWidth, height: height)
    }
}
