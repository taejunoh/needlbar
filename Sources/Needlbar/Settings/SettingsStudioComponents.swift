import NeedlbarCore
import SwiftUI

struct SettingsStudioSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            SettingsStudioCard(content: content)
        }
    }
}

struct SettingsStudioCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
    }
}
struct SettingsStudioToggle: View {
    let title: String
    @Binding var value: Bool
    var body: some View {
        HStack {
            Text(title).font(.system(size: 17)).accessibilityHidden(true)
            Spacer()
            Toggle(title, isOn: $value).labelsHidden().toggleStyle(.switch)
                .accessibilityLabel(title)
        }.frame(maxWidth: .infinity, minHeight: 54)
    }
}
