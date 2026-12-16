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

/// The caption of a group, drawn as the last row of the group, not as the system footer. The
/// system footer depends on the SDK the binary is linked against: body size, primary and right
/// aligned when linked against macOS 14 or 15, small, grey and left aligned when linked against
/// 27, and its left edge is the box in 14 and 15 but the row labels in 27. A row is inset like
/// the row labels in every case, with the font, style and alignment set here.
struct SettingsFootnote: View {
    let texts: [String]

    init(text: String) { texts = [text] }
    init(texts: [String]) { self.texts = texts }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(texts, id: \.self) { text in
                Text(text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .listRowSeparator(.hidden)
    }
}

/// Group title, set here rather than taken from the system's header style.
struct SettingsGroupTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.headline).foregroundStyle(.primary)
    }
}

extension View {
    /// The look every grouped-form page shares. The form's own background stays the system's (grey
    /// for 14 and 15, white for 27): it is the system's canvas and there is nothing to compare.
    func settingsFormAppearance() -> some View {
        self.formStyle(.grouped).buttonStyle(.bordered)
    }
}
