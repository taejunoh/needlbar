import NeedlbarCore
import SwiftUI

/// Where a row can go. The keyboard shortcut, the context menu and the VoiceOver actions each
/// end in one of these, and a list turns it into one call of the model's move.
enum SettingsMoveDirection: Equatable {
    case up, down

    /// The step the model's `moveModule(_:by:)` and `moveAIProvider(_:by:)` take.
    var offset: Int { self == .up ? -1 : 1 }
    var title: String { self == .up ? "Move Up" : "Move Down" }
}

struct SettingsMoveMenuItem: Equatable {
    let direction: SettingsMoveDirection
    let isEnabled: Bool
}

enum SettingsRowKeys {
    /// ⌥⌘↑ is up and ⌥⌘↓ is down; any other key, or the same key with another modifier added, is
    /// not a move. The arrow keys also report the numeric-pad and function flags, which count
    /// for nothing here.
    static func direction(for key: KeyEquivalent, modifiers: EventModifiers) -> SettingsMoveDirection? {
        let relevant = modifiers.intersection([.command, .option, .control, .shift])
        guard relevant == [.command, .option] else { return nil }
        switch key {
        case .upArrow: return .up
        case .downArrow: return .down
        default: return nil
        }
    }
}

extension View {
    /// Asks a row of a grouped form for `height`. A grouped form puts 10 pt above and below a
    /// row's content (the same on macOS 14, 15 and 27) and keeps a row at 36 pt or more, so a
    /// row of content 32 high would be 52. This reports the content shorter by that padding and
    /// draws it at full height: the row comes out at the form's 36 pt minimum, not at 52.
    func settingsListRowHeight(_ height: CGFloat) -> some View {
        frame(height: height - 2 * SettingsFormMetrics.rowVerticalPadding)
    }
}

enum SettingsFormMetrics {
    /// What a grouped form adds above and below a row's content, measured on macOS 14, 15 and 27.
    static let rowVerticalPadding: CGFloat = 10
}

extension SettingsRowKeys {
    /// What a focused row does with a key: a move shortcut calls `move`, anything else is left
    /// for the system.
    static func handle(
        _ key: KeyEquivalent, modifiers: EventModifiers, move: (SettingsMoveDirection) -> Void
    ) -> KeyPress.Result {
        guard let direction = direction(for: key, modifiers: modifiers) else { return .ignored }
        move(direction)
        return .handled
    }
}

/// What a row carries when it is dragged: its list and its identity, as text. A drop accepts
/// only a payload of its own list, so text dragged in from elsewhere does nothing.
enum SettingsDragPayload {
    private static let modulePrefix = "needlbar.settings.module:"
    private static let providerPrefix = "needlbar.settings.provider:"

    static func text(for module: MonitorModuleID) -> String { modulePrefix + module.rawValue }
    static func text(for provider: ProviderID) -> String { providerPrefix + provider.rawValue }

    static func module(from text: String) -> MonitorModuleID? {
        text.hasPrefix(modulePrefix) ? MonitorModuleID(rawValue: String(text.dropFirst(modulePrefix.count))) : nil
    }

    static func provider(from text: String) -> ProviderID? {
        text.hasPrefix(providerPrefix) ? ProviderID(rawValue: String(text.dropFirst(providerPrefix.count))) : nil
    }

    /// The arguments of the model's `moveModules(from:to:)` for dropping the row at `source` on the
    /// row at `target`: dragged down it lands after the target, dragged up before it. Nil when the
    /// row is dropped on itself.
    static func move(from source: Int, onto target: Int) -> (offsets: IndexSet, destination: Int)? {
        guard source != target else { return nil }
        return (IndexSet(integer: source), source < target ? target + 1 : target)
    }
}

enum SettingsListPosition {
    /// What VoiceOver says after a move: "CPU, 2 of 6". `index` counts from zero.
    static func announcement(name: String, index: Int, count: Int) -> String {
        "\(name), \(index + 1) of \(count)"
    }
}

/// One row of an order list: a grip, the icon, the name and a checkbox for each surface. The
/// row is one container for VoiceOver, with its position as the value and the two move actions;
/// the same two moves are in the context menu and on ⌥⌘↑ and ⌥⌘↓ while the row has the focus.
/// Dragging a row onto another moves it there. A grouped form is not a list, so `onMove` is not
/// available: the row is dragged and dropped as text carrying the row's own identity.
struct SettingsOrderRow<Icon: View>: View {
    @State private var isDropTarget = false

    static var columnWidth: CGFloat { 72 }
    static var height: CGFloat { 32 }

    let name: String
    /// Zero-based place in the list, and the list's length.
    let position: Int
    let count: Int
    /// What dragging the row carries, and what happens when another row is dropped on this one.
    let dragPayload: String
    let drop: (String) -> Bool
    let icon: Icon
    @Binding var menuBar: Bool
    @Binding var dashboard: Bool
    let move: (SettingsMoveDirection) -> Void

    init(
        name: String, position: Int, count: Int, dragPayload: String, drop: @escaping (String) -> Bool,
        @ViewBuilder icon: () -> Icon,
        menuBar: Binding<Bool>, dashboard: Binding<Bool>, move: @escaping (SettingsMoveDirection) -> Void
    ) {
        self.name = name
        self.position = position
        self.count = count
        self.dragPayload = dragPayload
        self.drop = drop
        self.icon = icon()
        _menuBar = menuBar
        _dashboard = dashboard
        self.move = move
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
                .frame(width: 16)
                .accessibilityHidden(true)
            icon
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
            Text(name)
                .font(DesignStyle.body)
                .lineLimit(1)
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            checkbox("Show \(name) in the menu bar", isOn: $menuBar)
            checkbox("Show \(name) in the dashboard", isOn: $dashboard)
        }
        .frame(height: Self.height)
        .settingsListRowHeight(Self.height)
        .background(isDropTarget ? Color.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
        .draggable(dragPayload)
        .dropDestination(for: String.self) { items, _ in
            guard let payload = items.first else { return false }
            return drop(payload)
        } isTargeted: { isDropTarget = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
        .accessibilityValue("\(position + 1) of \(count)")
        .accessibilityAction(named: SettingsMoveDirection.up.title) { move(.up) }
        .accessibilityAction(named: SettingsMoveDirection.down.title) { move(.down) }
        .contextMenu {
            ForEach(Self.menuItems(position: position, count: count), id: \.direction.title) { item in
                Button(item.direction.title) { move(item.direction) }.disabled(!item.isEnabled)
            }
        }
        .focusable()
        .onKeyPress(keys: [.upArrow, .downArrow], phases: [.down, .repeat]) { press in
            SettingsRowKeys.handle(press.key, modifiers: press.modifiers, move: move)
        }
    }

    /// The context menu: "Move Up" and "Move Down", each dimmed at the end of the list where it
    /// would do nothing.
    nonisolated static func menuItems(position: Int, count: Int) -> [SettingsMoveMenuItem] {
        [SettingsMoveMenuItem(direction: .up, isEnabled: position > 0),
         SettingsMoveMenuItem(direction: .down, isEnabled: position < count - 1)]
    }

    private func checkbox(_ label: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { EmptyView() }
            .labelsHidden()
            .toggleStyle(.checkbox)
            .accessibilityLabel(label)
            .frame(width: Self.columnWidth)
    }
}

/// The column heads over the two checkbox columns. Each checkbox carries its own full label, so
/// the heads are for the eye only.
struct SettingsOrderHeader: View {
    static var height: CGFloat { 24 }

    var body: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            Text("Menu bar").frame(width: SettingsOrderRow<EmptyView>.columnWidth)
            Text("Dashboard").frame(width: SettingsOrderRow<EmptyView>.columnWidth)
        }
        .font(DesignStyle.label)
        .foregroundStyle(.secondary)
        .frame(height: SettingsOrderHeader.height)
        .settingsListRowHeight(SettingsOrderHeader.height)
        .accessibilityHidden(true)
    }
}

/// The "Modules" group: the six modules in the saved order, with a checkbox for each surface.
struct SettingsModulesSection: View {
    @ObservedObject var model: SystemMonitorSettingsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated static let caption = "Drag to reorder. The menu bar shows up to three modules; AI keeps its place while a provider is shown, and the rest are counted as +N. On the dashboard AI is always first, and this order applies to the modules under it."

    var body: some View {
        Section {
            SettingsOrderHeader()
            ForEach(Array(model.orderedModules.enumerated()), id: \.element) { index, module in
                SettingsOrderRow(
                    name: module.listTitle, position: index, count: model.orderedModules.count,
                    dragPayload: SettingsDragPayload.text(for: module), drop: { drop($0, onto: module) },
                    icon: { Image(systemName: module.systemImage).foregroundStyle(.secondary) },
                    menuBar: visibility(module, .menuBar), dashboard: visibility(module, .dashboard),
                    move: { move(module, $0) })
            }
            SettingsFootnote(text: Self.caption)
            Menu("Use compact defaults") {
                Button("For the menu bar") { model.useCompactDefaults(surface: .menuBar) }
                Button("For the dashboard") { model.useCompactDefaults(surface: .dashboard) }
            }
            .fixedSize()
        } header: {
            SettingsGroupTitle("Modules")
        }
    }

    private func visibility(_ module: MonitorModuleID, _ surface: MonitorDisplaySurface) -> Binding<Bool> {
        Binding(
            get: { model.isVisible(module, surface: surface) },
            set: { model.setVisible(module, $0, surface: surface) })
    }

    /// A row dropped on another: the same list, moved to where it was dropped.
    private func drop(_ text: String, onto module: MonitorModuleID) -> Bool {
        guard let dragged = SettingsDragPayload.module(from: text),
              let source = model.orderedModules.firstIndex(of: dragged),
              let target = model.orderedModules.firstIndex(of: module),
              let move = SettingsDragPayload.move(from: source, onto: target) else { return false }
        withAnimation(MotionPolicy.animation(.easeInOut(duration: 0.2), reduceMotion: reduceMotion)) {
            model.moveModules(from: move.offsets, to: move.destination)
        }
        return true
    }

    /// The one step move: every way to move a row by one place ends here.
    private func move(_ module: MonitorModuleID, _ direction: SettingsMoveDirection) {
        let before = model.orderedModules.firstIndex(of: module)
        // The move publishes synchronously, so the animation applies to the reorder.
        withAnimation(MotionPolicy.animation(.easeInOut(duration: 0.2), reduceMotion: reduceMotion)) {
            model.moveModule(module, by: direction.offset)
        }
        guard let after = model.orderedModules.firstIndex(of: module), after != before else { return }
        SettingsAnnouncement.post(SettingsListPosition.announcement(
            name: module.listTitle, index: after, count: model.orderedModules.count))
    }
}

/// The "AI providers" group: the four providers in `aiOrder`, the order the menu bar and the
/// dashboard share.
struct SettingsProvidersSection: View {
    @ObservedObject var model: SystemMonitorSettingsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated static let caption = "Drag to reorder. The order is the same in the menu bar and on the dashboard."

    var body: some View {
        Section {
            SettingsOrderHeader()
            ForEach(Array(model.orderedProviders.enumerated()), id: \.element) { index, provider in
                SettingsOrderRow(
                    name: provider.displayName, position: index, count: model.orderedProviders.count,
                    dragPayload: SettingsDragPayload.text(for: provider), drop: { drop($0, onto: provider) },
                    icon: { ProviderBrandIcon(provider: provider, accessibility: .decorative).scaleEffect(16.0 / 18.0) },
                    menuBar: visibility(provider, .menuBar), dashboard: visibility(provider, .dashboard),
                    move: { move(provider, $0) })
            }
            SettingsFootnote(text: Self.caption)
        } header: {
            SettingsGroupTitle("AI providers")
        }
    }

    private func visibility(_ provider: ProviderID, _ surface: MonitorDisplaySurface) -> Binding<Bool> {
        Binding(
            get: { model.isVisible(provider, surface: surface) },
            set: { model.setAIProvider(provider, visible: $0, surface: surface) })
    }

    private func drop(_ text: String, onto provider: ProviderID) -> Bool {
        guard let dragged = SettingsDragPayload.provider(from: text),
              let source = model.orderedProviders.firstIndex(of: dragged),
              let target = model.orderedProviders.firstIndex(of: provider),
              let move = SettingsDragPayload.move(from: source, onto: target) else { return false }
        withAnimation(MotionPolicy.animation(.easeInOut(duration: 0.2), reduceMotion: reduceMotion)) {
            model.moveAIProviders(from: move.offsets, to: move.destination)
        }
        return true
    }

    private func move(_ provider: ProviderID, _ direction: SettingsMoveDirection) {
        let before = model.orderedProviders.firstIndex(of: provider)
        withAnimation(MotionPolicy.animation(.easeInOut(duration: 0.2), reduceMotion: reduceMotion)) {
            model.moveAIProvider(provider, by: direction.offset)
        }
        guard let after = model.orderedProviders.firstIndex(of: provider), after != before else { return }
        SettingsAnnouncement.post(SettingsListPosition.announcement(
            name: provider.displayName, index: after, count: model.orderedProviders.count))
    }
}

/// The "Network on the dashboard" group: the two address switches and their caption.
struct SettingsNetworkSection: View {
    @ObservedObject var model: SystemMonitorSettingsModel

    nonisolated static let caption = "Addresses appear in the dashboard only and are never exported. Public IP uses a fixed HTTPS endpoint and is cached for at least five minutes."

    var body: some View {
        Section {
            SettingsSwitchRow(title: "Show local IP addresses", isOn: Binding(
                get: { model.value.localIPEnabled }, set: { model.setLocalIPEnabled($0) }))
            SettingsSwitchRow(title: "Show public IP address", isOn: Binding(
                get: { model.value.publicIPEnabled }, set: { model.setPublicIPEnabled($0) }))
            SettingsFootnote(text: Self.caption)
        } header: {
            SettingsGroupTitle("Network on the dashboard")
        }
    }
}

enum SettingsAnnouncement {
    /// Says `text` to VoiceOver, and to nobody when it is off.
    @MainActor static func post(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}
