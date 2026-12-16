import AppKit
import NeedlbarCore
import SwiftUI

/// Notifications and Data & Privacy, and the layout and module pages that stay as they were
/// until the Menu Bar & Dashboard page and System Info replace them.
extension SettingsView {
    var notificationsPage: some View {
        Form {
            Section {
                SettingsSwitchRow(title: "Quota threshold alerts", isOn: Binding(
                    get: { notificationPreferences.isEnabled }, set: { setQuotaAlertsEnabled($0) }))
                SettingsFootnote(text: notificationStatusCopy)
            } header: {
                SettingsGroupTitle("Quota reminders")
            }
        }
        .settingsFormAppearance()
    }

    var dataPage: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    if actions.exportState == .exported { Text("Exported").foregroundStyle(.secondary) }
                    if actions.exportState == .failed {
                        StatusText("Could not export snapshot.", tone: .actionFailed)
                    }
                    Spacer(minLength: 12)
                    Button("Export snapshot…", action: exportSnapshot).disabled(isExportButtonDisabled)
                }
                SettingsFootnote(text: "IP addresses and credentials are not included in snapshot exports.")
            } header: {
                SettingsGroupTitle("Snapshot export")
            }
        }
        .settingsFormAppearance()
    }

    // MARK: Layout and module pages (replaced by PR 5)

    @ViewBuilder
    func legacyPage(page: SettingsStudioPage, tab: Binding<SettingsStudioTab>) -> some View {
        let selectedTab = tab.wrappedValue
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if page == .layout, let line = InstallLocationSettingsLine(location: installLocation) {
                    installLocationLine(line)
                }
                Picker("Settings surface", selection: tab) {
                    ForEach(page.tabs) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                if page == .module(.cpu) {
                    SettingsCPUInformationView(presentation: cpuInformationPresentation)
                }
                if page == .module(.memory) {
                    SettingsRAMInformationView(presentation: ramInformationPresentation)
                }
                if page == .module(.disk) {
                    SettingsDiskInformationView(presentation: diskInformationPresentation)
                }
                if page == .module(.network) {
                    SettingsNetworkInformationView(
                        presentation: networkInformationPresentation,
                        ipVisibility: SettingsNetworkIPVisibility(
                            tab: selectedTab,
                            localEnabled: systemMonitorModel.value.localIPEnabled,
                            publicEnabled: systemMonitorModel.value.publicIPEnabled
                        )
                    )
                }
                if page == .layout { SettingsPreviewView(model: preview) }
                SettingsStudioConfigurationPane(model: systemMonitorModel, page: page, surface: selectedTab.surface)
                Spacer(minLength: 0)
            }
            .padding(SettingsWindowMetrics.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func installLocationLine(_ line: InstallLocationSettingsLine) -> some View {
        HStack(spacing: 8) {
            Text(line.text).font(.callout).foregroundStyle(.secondary)
            if line.showsReveal {
                Button(InstallLocationSettingsLine.revealTitle, action: revealInstalledBundle)
            }
        }
    }
}
