import NeedlbarCore
import SwiftUI
import UniformTypeIdentifiers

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
    /// What is left of a row's 36 to 37 pt above and below the 32 pt content (about 2.5 pt each).
    static let rowEdgeGap: CGFloat = 3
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

/// Which order list a dragged row belongs to.
enum SettingsOrderListKind: Equatable {
    case modules, providers
}

/// The row being dragged. A drag's own data would have to be read back from the pasteboard, and a
/// type of our own that the system does not declare comes back from it with nothing in it (an
/// Info.plist declaration would fix that, but a test process has none). So the identity stays in
/// this process: `begin` is called when the drag starts, a drop reads `current`, and the item on
/// the pasteboard is only a marker of a declared type that is offered to this process alone.
///
/// Nothing tells this process that a drag was cancelled (Esc, or a drop on nothing), so the state
/// outlives it until it expires. While a drag is held over a row of its list, every update
/// renews it, so a slow drag does not run out; a cancelled one is gone `lifetime` after the last
/// update.
@MainActor
final class SettingsDragState {
    static let shared = SettingsDragState()

    struct Dragged: Equatable {
        let list: SettingsOrderListKind
        let id: String
        var startedAt: Date
    }

    /// A drag that nobody dropped, cancelled or held over a row in this long is not a drag any more.
    static let lifetime: TimeInterval = 120

    private(set) var current: Dragged?

    func begin(_ list: SettingsOrderListKind, id: String, at now: Date = .now) {
        current = Dragged(list: list, id: id, startedAt: now)
    }

    func end() { current = nil }

    /// Starts the drag's lifetime again, when it is a recent drag of a row of `list`: what a drag
    /// held over a row of its list does at each update.
    func renew(_ list: SettingsOrderListKind, at now: Date = .now) {
        guard id(for: list, at: now) != nil else { return }
        current?.startedAt = now
    }

    /// The id being dragged, when it is a row of `list` and the drag is recent.
    func id(for list: SettingsOrderListKind, at now: Date = .now) -> String? {
        guard let current, current.list == list, now.timeIntervalSince(current.startedAt) < Self.lifetime else { return nil }
        return current.id
    }
}

/// What a row puts on the pasteboard when it is dragged: a marker of a type the system declares
/// (a property list), offered to this process only, so nothing readable reaches another app and
/// nothing another app drags in has the marker and the state of a drag of ours. A text or a row
/// of another kind of drag is not this type, but a file can be: a `.plist` or an `.entitlements`
/// file conforms to it. A drop therefore also refuses anything that carries a file URL (see
/// `SettingsRowDropDelegate`); the row's own item never has one.
enum SettingsDragPayload {
    /// The marker's type.
    static let markerType = UTType.propertyList

    /// The item a dragged row puts on the pasteboard.
    static func itemProvider() -> NSItemProvider {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: markerType.identifier, visibility: .ownProcess) { completion in
            completion(Data(), nil)
            return nil
        }
        return provider
    }

    /// The arguments of the model's `moveModules(from:to:)` for dropping the row at `source` on the
    /// row at `target`: dragged down it lands after the target, dragged up before it. Nil when the
    /// row is dropped on itself.
    static func move(from source: Int, onto target: Int) -> (offsets: IndexSet, destination: Int)? {
        guard source != target else { return nil }
        return (IndexSet(integer: source), source < target ? target + 1 : target)
    }
}

/// Takes a dragged row of one list: it accepts only the marker type while a row of this list is
/// being dragged and nothing is a file (a property-list file conforms to the marker type), lights
/// the row only then, and hands the dragged row's id to `accept`. Each update of a drag held over
/// the row renews the drag and sets the highlight from the same check, so a drag that has gone
/// stale stops being lit as soon as it is.
struct SettingsRowDropDelegate: DropDelegate {
    let list: SettingsOrderListKind
    @Binding var isTargeted: Bool
    let accept: @MainActor (String) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        !info.hasItemsConforming(to: [.fileURL])
            && info.hasItemsConforming(to: [SettingsDragPayload.markerType])
            && MainActor.assumeIsolated { SettingsDragState.shared.id(for: list) != nil }
    }
    func dropEntered(info: DropInfo) { isTargeted = validateDrop(info: info) }
    func dropUpdated(info: DropInfo) -> DropProposal? {
        let valid = validateDrop(info: info)
        isTargeted = valid
        guard valid else { return DropProposal(operation: .cancel) }
        MainActor.assumeIsolated { SettingsDragState.shared.renew(list) }
        return DropProposal(operation: .move)
    }
    func dropExited(info: DropInfo) { isTargeted = false }

    func performDrop(info: DropInfo) -> Bool {
        isTargeted = false
        guard validateDrop(info: info) else { return false }
        let id = MainActor.assumeIsolated { () -> String? in
            defer { SettingsDragState.shared.end() }
            return SettingsDragState.shared.id(for: list)
        }
        guard let id else { return false }
        accept(id)
        return true
    }
}

enum SettingsListPosition {
    /// What VoiceOver says after a move: "CPU, 2 of 6". `index` counts from zero.
    static func announcement(name: String, index: Int, count: Int) -> String {
        "\(name), \(index + 1) of \(count)"
    }
}

/// How the focused row is drawn: an outline and a quiet fill, since the system's ring would land
/// on whichever checkbox the focus reached. The outline is black or white at 55% (75% with
/// Increase Contrast) in the active window: about 4.6:1 on `#F2F2F2` and 4.7:1 on `#393939`,
/// over the 3:1 a focus indicator needs. In a window that is not the active one it is dimmed by
/// half, as the system dims the title and the selection there.
enum SettingsRowFocusStyle {
    static func outlineOpacity(increasedContrast: Bool, isActive: Bool) -> Double {
        let opacity = increasedContrast ? 0.75 : 0.55
        return isActive ? opacity : opacity * inactiveFactor
    }
    static let inactiveFactor = 0.5
    static let fillOpacity = 0.06
    static let dropFillOpacity = 0.08
    static let lineWidth: CGFloat = 1.5
    static let cornerRadius: CGFloat = 6
    /// How far the outline and fill reach past the row's content on each side, so the outline
    /// clears the grip and the last column.
    static let outset: CGFloat = 6
    /// The row's tooltip: the ways to move it.
    static let tooltip = "Drag to reorder, or press ⌥⌘↑ or ⌥⌘↓."
}

private struct SettingsFocusedRowNameKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    /// The name of a row to draw as focused whatever the real focus is. Only a test or a render
    /// sets it, to draw the focused row offscreen; the app never does.
    var settingsFocusedRowName: String? {
        get { self[SettingsFocusedRowNameKey.self] }
        set { self[SettingsFocusedRowNameKey.self] = newValue }
    }
}

/// One row of an order list: a grip, the icon, the name and a checkbox for each surface. For
/// VoiceOver the row is its focus target (the clear view behind the checkboxes) plus the two
/// checkboxes, each with its own full label: the target carries the name, the position as the
/// value ("3 of 6"), the tooltip's words as its hint and the two move actions. There is no container
/// around them with the name too, which would be read a second time, and the target is what
/// keyboard focus lands on, so VoiceOver follows it and reads the name. The same two moves are in
/// the context menu and on ⌥⌘↑ and ⌥⌘↓ while the row, or a checkbox in it, has the focus. Dragging a row onto another of its list moves it there. A grouped form is
/// not a list, so `onMove` is not available: the row is dragged as an item of the list's private
/// type and dropped through a drop delegate.
///
/// The content is 32 high and everything that reacts (drag, drop, context menu, focus and the
/// highlight) is attached to it with the whole rectangle as its shape; only then is the content
/// reported shorter (`settingsListRowHeight`) so the form's row is not 52. The checkboxes keep
/// their own clicks. The tooltip is on the part of the row that has no checkbox, so it is not
/// the checkboxes' accessibility help.
struct SettingsOrderRow<Icon: View>: View {
    private enum FocusPart: Hashable { case row, menuBar, dashboard }

    @State private var isDropTarget = false
    @FocusState private var focus: FocusPart?
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.settingsFocusedRowName) private var focusedRowName

    static var columnWidth: CGFloat { 72 }
    /// The space between the row's parts, and so between its two checkbox columns. The column
    /// heads use the same, which is what keeps them over their checkboxes.
    static var spacing: CGFloat { 8 }
    static var height: CGFloat { 32 }

    let name: String
    /// Zero-based place in the list, and the list's length.
    let position: Int
    let count: Int
    /// The list this row is in, its identity there, and what happens when the row of that list
    /// with the given identity is dropped on this one.
    let list: SettingsOrderListKind
    let dragID: String
    let drop: @MainActor (String) -> Void
    let icon: Icon
    @Binding var menuBar: Bool
    @Binding var dashboard: Bool
    let move: (SettingsMoveDirection) -> Void

    init(
        name: String, position: Int, count: Int, list: SettingsOrderListKind, dragID: String,
        drop: @escaping @MainActor (String) -> Void,
        @ViewBuilder icon: () -> Icon,
        menuBar: Binding<Bool>, dashboard: Binding<Bool>, move: @escaping (SettingsMoveDirection) -> Void
    ) {
        self.name = name
        self.position = position
        self.count = count
        self.list = list
        self.dragID = dragID
        self.drop = drop
        self.icon = icon()
        _menuBar = menuBar
        _dashboard = dashboard
        self.move = move
    }

    var body: some View {
        HStack(spacing: Self.spacing) {
            // Everything but the checkboxes: this is what has the tooltip. On the whole row it would
            // be every checkbox's help as well.
            HStack(spacing: Self.spacing) {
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
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .help(SettingsRowFocusStyle.tooltip)
            checkbox("Show \(name) in the menu bar", isOn: $menuBar, part: .menuBar)
            checkbox("Show \(name) in the dashboard", isOn: $dashboard, part: .dashboard)
        }
        .frame(height: Self.height)
        .background {
            RoundedRectangle(cornerRadius: SettingsRowFocusStyle.cornerRadius)
                .fill(Color.primary.opacity(fillOpacity))
                .padding(.horizontal, -SettingsRowFocusStyle.outset)
        }
        .overlay {
            if showsFocus {
                RoundedRectangle(cornerRadius: SettingsRowFocusStyle.cornerRadius)
                    .strokeBorder(
                        Color.primary.opacity(SettingsRowFocusStyle.outlineOpacity(
                            increasedContrast: contrast == .increased, isActive: controlActiveState != .inactive)),
                        lineWidth: SettingsRowFocusStyle.lineWidth)
                    .padding(.horizontal, -SettingsRowFocusStyle.outset)
                    .allowsHitTesting(false)
            }
        }
        // The reacting area is the whole row: the 32 pt content and the gap above and below it up
        // to the next row, the whole width, empty middle included.
        .padding(.vertical, SettingsFormMetrics.rowEdgeGap)
        .contentShape(Rectangle())
        // The row's own focus target sits behind the checkboxes, not around them: a click on the
        // row then focuses the row, where a focusable container hands the focus to its first
        // checkbox and the system draws its ring there. Keys from the row or from a checkbox
        // reach `onKeyPress` below, which is on their common parent. The target is the row's
        // accessibility element too: name, position, move actions, and the tooltip's words as
        // its hint, which VoiceOver reads after the name.
        .background {
            Color.clear
                .contentShape(Rectangle())
                .focusable()
                .focused($focus, equals: .row)
                .focusEffectDisabled()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(name)
                .accessibilityHint(SettingsRowFocusStyle.tooltip)
                .accessibilityValue("\(position + 1) of \(count)")
                .accessibilityAction(named: SettingsMoveDirection.up.title) { move(.up) }
                .accessibilityAction(named: SettingsMoveDirection.down.title) { move(.down) }
        }
        .onTapGesture { focus = .row }
        .onKeyPress(keys: [.upArrow, .downArrow], phases: [.down, .repeat]) { press in
            SettingsRowKeys.handle(press.key, modifiers: press.modifiers, move: move)
        }
        .onDrag {
            MainActor.assumeIsolated { SettingsDragState.shared.begin(list, id: dragID) }
            return SettingsDragPayload.itemProvider()
        }
        .onDrop(of: [SettingsDragPayload.markerType], delegate: SettingsRowDropDelegate(
            list: list, isTargeted: $isDropTarget, accept: drop))
        .contextMenu {
            ForEach(Self.menuItems(position: position, count: count), id: \.direction.title) { item in
                Button(item.direction.title) { move(item.direction) }.disabled(!item.isEnabled)
            }
        }
        .settingsListRowHeight(Self.height)
    }

    /// The row, or a checkbox in it, has the focus.
    private var showsFocus: Bool { focus != nil || focusedRowName == name }

    private var fillOpacity: Double {
        if isDropTarget { return SettingsRowFocusStyle.dropFillOpacity }
        return showsFocus ? SettingsRowFocusStyle.fillOpacity : 0
    }

    /// The context menu: "Move Up" and "Move Down", each dimmed at the end of the list where it
    /// would do nothing.
    nonisolated static func menuItems(position: Int, count: Int) -> [SettingsMoveMenuItem] {
        [SettingsMoveMenuItem(direction: .up, isEnabled: position > 0),
         SettingsMoveMenuItem(direction: .down, isEnabled: position < count - 1)]
    }

    private func checkbox(_ label: String, isOn: Binding<Bool>, part: FocusPart) -> some View {
        Toggle(isOn: isOn) { EmptyView() }
            .labelsHidden()
            .toggleStyle(.checkbox)
            .accessibilityLabel(label)
            .focused($focus, equals: part)
            .focusEffectDisabled(false)
            .frame(width: Self.columnWidth)
    }
}

/// The column heads over the two checkbox columns. Each checkbox carries its own full label, so
/// the heads are for the eye only.
struct SettingsOrderHeader: View {
    static var height: CGFloat { 24 }

    var body: some View {
        HStack(spacing: SettingsOrderRow<EmptyView>.spacing) {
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

/// An item of the "Use compact defaults" pull-down: the surface it resets.
struct SettingsCompactDefaultsItem: Identifiable {
    let title: String
    let surface: MonitorDisplaySurface
    var id: String { title }

    static let all = [
        SettingsCompactDefaultsItem(title: "For the menu bar", surface: .menuBar),
        SettingsCompactDefaultsItem(title: "For the dashboard", surface: .dashboard),
    ]

    @MainActor func apply(to model: SystemMonitorSettingsModel) {
        model.useCompactDefaults(surface: surface)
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
                    list: .modules, dragID: module.rawValue,
                    drop: { drop($0, onto: module) },
                    icon: { Image(systemName: module.systemImage).foregroundStyle(.secondary) },
                    menuBar: visibility(module, .menuBar), dashboard: visibility(module, .dashboard),
                    move: { move(module, $0) })
            }
            SettingsFootnote(text: Self.caption)
            Menu("Use compact defaults") {
                ForEach(SettingsCompactDefaultsItem.all) { item in
                    Button(item.title) { item.apply(to: model) }
                }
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
    private func drop(_ id: String, onto module: MonitorModuleID) {
        guard let dragged = MonitorModuleID(rawValue: id),
              let source = model.orderedModules.firstIndex(of: dragged),
              let target = model.orderedModules.firstIndex(of: module),
              let move = SettingsDragPayload.move(from: source, onto: target) else { return }
        withAnimation(MotionPolicy.animation(.easeInOut(duration: 0.2), reduceMotion: reduceMotion)) {
            model.moveModules(from: move.offsets, to: move.destination)
        }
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
                    list: .providers, dragID: provider.rawValue,
                    drop: { drop($0, onto: provider) },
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

    private func drop(_ id: String, onto provider: ProviderID) {
        guard let dragged = ProviderID(rawValue: id),
              let source = model.orderedProviders.firstIndex(of: dragged),
              let target = model.orderedProviders.firstIndex(of: provider),
              let move = SettingsDragPayload.move(from: source, onto: target) else { return }
        withAnimation(MotionPolicy.animation(.easeInOut(duration: 0.2), reduceMotion: reduceMotion)) {
            model.moveAIProviders(from: move.offsets, to: move.destination)
        }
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
    /// Says `text` to VoiceOver, and to nobody when it is off. A test replaces it to read what
    /// would have been said.
    @MainActor static var post: (String) -> Void = { AccessibilityNotification.Announcement($0).post() }
}
