import NeedlbarCore
import SwiftUI

/// The sidebar: a native source list. Its material runs under the transparent title bar
/// because the window's content view is full size. Rows are the system's medium sidebar row: a 16 pt icon and the
/// name in `body`.
struct SettingsSidebarView: View {
    @Binding var selection: SettingsStudioPage

    var body: some View {
        List(selection: Binding<SettingsStudioPage?>(
            get: { selection },
            set: { if let page = $0 { selection = page } })
        ) {
            ForEach(SettingsStudioPage.sidebarSections) { section in
                if let title = section.title {
                    Section(title) { rows(section.pages) }
                } else {
                    Section { rows(section.pages) }
                }
            }
        }
        .listStyle(.sidebar)
        // The system row: a 28 pitch when linked against 14 or 15, 28 high with 4 between when
        // linked against 27. A frame or inset does not change the 27 pitch.
        .environment(\.sidebarRowSize, .medium)
        .frame(width: SettingsWindowMetrics.sidebarWidth)
    }

    private func rows(_ pages: [SettingsStudioPage]) -> some View {
        ForEach(pages, id: \.self) { page in
            SettingsSidebarRow(page: page).tag(page)
        }
    }
}

struct SettingsSidebarRow: View {
    let page: SettingsStudioPage

    var body: some View {
        HStack(spacing: 6) {
            icon.frame(width: 16, height: 16).accessibilityHidden(true)
            Text(page.title).font(.body).lineLimit(1).fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder private var icon: some View {
        if case let .provider(provider) = page {
            ProviderBrandIcon(provider: provider, accessibility: .decorative).scaleEffect(16.0 / 18.0)
        } else if let name = page.systemImage {
            Image(systemName: name).foregroundStyle(.secondary)
        }
    }
}

/// The window's fixed numbers, in one place for the controller, the views and the tests.
enum SettingsWindowMetrics {
    static let contentWidth: CGFloat = 720
    static let defaultHeight: CGFloat = 560
    static let minimumHeight: CGFloat = 440
    static let sidebarWidth: CGFloat = 200
    static let padding: CGFloat = 20
}
