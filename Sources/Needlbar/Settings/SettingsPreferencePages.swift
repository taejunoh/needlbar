import AppKit
import NeedlbarCore
import SwiftUI

/// Notifications, Data & Privacy and the Menu Bar & Dashboard page.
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

    // MARK: Menu Bar & Dashboard

    /// The install notice and the menu bar preview stay put; the groups under them scroll.
    var layoutPage: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                if let line = InstallLocationSettingsLine(location: installLocation) {
                    installLocationLine(line)
                }
                SettingsPreviewView(model: preview)
            }
            .padding(SettingsWindowMetrics.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            Divider()
            Form {
                SettingsModulesSection(model: systemMonitorModel)
                SettingsProvidersSection(model: systemMonitorModel)
                SettingsNetworkSection(model: systemMonitorModel)
            }
            .settingsFormAppearance()
        }
    }

    @ViewBuilder private func installLocationLine(_ line: InstallLocationSettingsLine) -> some View {
        HStack(spacing: 8) {
            Text(line.text).font(DesignStyle.label).foregroundStyle(.secondary)
            if line.showsReveal {
                Button(InstallLocationSettingsLine.revealTitle, action: revealInstalledBundle)
            }
        }
    }
}
