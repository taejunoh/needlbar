import Combine
import NeedlbarCore
import SwiftUI

/// The two display surfaces the layout and module pages edit. The "Alerts" tab is gone:
/// alerts are one global switch on the Notifications page.
enum SettingsStudioTab: String, CaseIterable, Identifiable {
    case menuBar = "Menu bar", dashboard = "Dashboard"
    var id: Self { self }
    var surface: MonitorDisplaySurface {
        switch self { case .menuBar: .menuBar; case .dashboard: .dashboard }
    }
}

/// `.module` stays until the Menu Bar & Dashboard page and System Info replace the module pages.
enum SettingsStudioPage: Hashable {
    case layout, module(MonitorModuleID), provider(ProviderID), notifications, data
    /// The page's name: the sidebar row and the window title.
    var title: String {
        switch self {
        case .layout: "Menu Bar & Dashboard"
        case let .module(id): id.title
        case let .provider(id): id.displayName
        case .notifications: "Notifications"
        case .data: "Data & Privacy"
        }
    }
    /// The surface picker of the pages that still edit one surface at a time.
    var tabs: [SettingsStudioTab] {
        switch self {
        case .layout, .module: SettingsStudioTab.allCases
        case .provider, .notifications, .data: []
        }
    }
    /// The sidebar icon, or nil for a provider, which draws its brand icon.
    var systemImage: String? {
        switch self {
        case .layout: "rectangle.3.group"
        case let .module(id): id.systemImage
        case .provider: nil
        case .notifications: "bell"
        case .data: "lock.shield"
        }
    }
}

struct SettingsSidebarSection: Identifiable {
    let id: Int
    /// A header, or nil for a group of rows without one.
    let title: String?
    let pages: [SettingsStudioPage]
}

extension SettingsStudioPage {
    /// Every page, in the order the sidebar lists it. The five module pages sit under "System"
    /// until the Menu Bar & Dashboard page and System Info replace them.
    static var sidebarSections: [SettingsSidebarSection] {
        [
            SettingsSidebarSection(id: 0, title: nil, pages: [.layout]),
            SettingsSidebarSection(
                id: 1, title: "System",
                pages: MonitorModuleID.allCases.filter { $0 != .ai }.map(SettingsStudioPage.module)),
            SettingsSidebarSection(
                id: 2, title: "AI providers", pages: ProviderID.allCases.map(SettingsStudioPage.provider)),
            SettingsSidebarSection(id: 3, title: nil, pages: [.notifications, .data]),
        ]
    }

    static var sidebarPages: [SettingsStudioPage] { sidebarSections.flatMap(\.pages) }
}

/// The page the window shows. The window controller owns one so the selection outlives the
/// view and its title can follow it: Settings keeps its page while the app runs.
@MainActor
final class SettingsNavigation: ObservableObject {
    @Published var page: SettingsStudioPage = .layout
}

/// The "Shown in" line of a provider page.
enum ProviderShownInText {
    static func text(menuBar: Bool, dashboard: Bool) -> String {
        switch (menuBar, dashboard) {
        case (true, true): "Menu bar and dashboard"
        case (true, false): "Menu bar"
        case (false, true): "Dashboard"
        case (false, false): "Hidden"
        }
    }
}

extension MonitorModuleID {
    var title: String {
        switch self {
        case .cpu: "CPU"
        case .memory: "RAM"
        case .disk: "Disk"
        case .network: "Network"
        case .battery: "Battery"
        case .ai: "AI usage"
        }
    }

    var systemImage: String {
        switch self {
        case .cpu: "cpu"
        case .memory: "memorychip"
        case .disk: "internaldrive"
        case .network: "network"
        case .battery: "battery.100"
        case .ai: "sparkles"
        }
    }
}

extension AIProviderDisplayMetric {
    var title: String {
        switch self {
        case .usage: "Usage"
        case .remaining: "Remaining"
        case .cost: "Cost"
        case .connectionStatus: "Connection"
        }
    }
}

extension AIProviderDisplayMetric {
    /// The order of the "Value" pop-up on a provider page.
    static let settingsOrder: [AIProviderDisplayMetric] = [.remaining, .usage, .cost, .connectionStatus]
}
