import SwiftUI

/// System Info: the facts of the old CPU, RAM, Disk and Network cards as read-only rows. No live
/// figure, rate or address is here; the dashboard shows those.
extension SettingsView {
    var systemInfoGroups: [SystemInfoGroup] {
        SystemInfoContent.groups(
            cpu: cpuInformationPresentation.value,
            ram: ramInformationPresentation.value,
            disk: diskInformationPresentation.value,
            network: networkInformationPresentation.value)
    }

    var systemInfoPage: some View {
        Form {
            ForEach(systemInfoGroups) { group in
                Section {
                    ForEach(group.rows) { SettingsInfoRow(row: $0) }
                    if !group.notes.isEmpty { SettingsFootnote(texts: group.notes) }
                } header: {
                    SettingsGroupTitle(group.title)
                }
            }
        }
        .settingsFormAppearance()
    }
}

/// A label and its value, one element for VoiceOver. The value can be selected and copied.
struct SettingsInfoRow: View {
    let row: SystemInfoRow

    var body: some View {
        LabeledContent {
            VStack(alignment: .trailing, spacing: 2) {
                // One place makes every value selectable: a status line, a volume name and a plain
                // value alike.
                value.textSelection(.enabled)
                if let note = row.note {
                    Text(note)
                        .font(DesignStyle.label)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } label: {
            Text(row.label)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.label)
        .accessibilityValue([row.accessibilityValue, row.note].compactMap { $0 }.joined(separator: ". "))
    }

    @ViewBuilder private var value: some View {
        if let tone = row.tone {
            StatusText(row.displayValue, tone: tone)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        } else if row.truncatesInTheMiddle {
            Text(row.displayValue)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(row.displayValue)
        } else {
            Text(row.displayValue)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
