import Combine
import NeedlbarCore
import SwiftUI

/// The pages of the Settings window: eight, as the sidebar lists them. There is no page per
/// module: visibility lives in the Menu Bar & Dashboard page's lists and the hardware facts in
/// System Info.
enum SettingsStudioPage: Hashable {
    case layout, provider(ProviderID), notifications, data, systemInfo
    /// The page's name: the sidebar row and the window title.
    var title: String {
        switch self {
        case .layout: "Menu Bar & Dashboard"
        case let .provider(id): id.displayName
        case .notifications: "Notifications"
        case .data: "Data & Privacy"
        case .systemInfo: "System Info"
        }
    }
    /// The sidebar icon, or nil for a provider, which draws its brand icon.
    var systemImage: String? {
        switch self {
        case .layout: "rectangle.3.group"
        case .provider: nil
        case .notifications: "bell"
        case .data: "lock.shield"
        case .systemInfo: "info.circle"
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
    /// Every page, in the order the sidebar lists it.
    static var sidebarSections: [SettingsSidebarSection] {
        [
            SettingsSidebarSection(id: 0, title: nil, pages: [.layout]),
            SettingsSidebarSection(
                id: 1, title: "AI providers", pages: ProviderID.allCases.map(SettingsStudioPage.provider)),
            SettingsSidebarSection(id: 2, title: nil, pages: [.notifications, .data, .systemInfo]),
        ]
    }

    static var sidebarPages: [SettingsStudioPage] { sidebarSections.flatMap(\.pages) }
}

/// The page the window shows. The window controller owns one so the selection outlives the
/// view and its title can follow it: Settings keeps its page while the app runs.
@MainActor
final class SettingsNavigation: ObservableObject {
    @Published var page: SettingsStudioPage = .layout
    /// A list row to draw as focused whatever the real focus is. Only a test or a render sets it.
    @Published var focusedRowName: String?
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
    /// The name in the Menu Bar & Dashboard lists and in the preview caption: "AI", where `title`
    /// says "AI usage".
    var listTitle: String { self == .ai ? "AI" : title }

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
