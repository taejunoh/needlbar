import SwiftUI

/// A switch row of a grouped form. The label is the form's own and is hidden from
/// accessibility; the switch carries the same words, so a row is one stop and is never read
/// twice. A switch is always labelled with its full title.
struct SettingsSwitchRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        LabeledContent {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityLabel(title)
        } label: {
            Text(title).accessibilityHidden(true)
        }
    }
}
