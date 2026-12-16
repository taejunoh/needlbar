import AppKit
import SwiftUI

public enum SystemDashboardPanelSizing {
    static let width: CGFloat = 320
    static let minimumHeight: CGFloat = 180
    public static let fallbackHeight: CGFloat = 680
    static let verticalScreenAllowanceInset: CGFloat = 24
    static let resizeEpsilon: CGFloat = 0.5

    static func height(
        naturalContentHeight: CGFloat?,
        visibleScreenHeight: CGFloat
    ) -> CGFloat {
        guard visibleScreenHeight.isFinite, visibleScreenHeight > 0 else {
            return 0
        }
        let allowance = max(0, visibleScreenHeight - verticalScreenAllowanceInset)
        guard allowance > 0 else { return 0 }

        let candidate: CGFloat
        if let naturalContentHeight,
           naturalContentHeight.isFinite,
           naturalContentHeight > 0 {
            candidate = naturalContentHeight
        } else {
            candidate = fallbackHeight
        }
        let effectiveMinimum = min(minimumHeight, allowance)
        return min(max(effectiveMinimum, candidate), allowance)
    }

    static func shouldResize(current: CGFloat, proposed: CGFloat) -> Bool {
        current.isFinite
            && proposed.isFinite
            && abs(current - proposed) >= resizeEpsilon
    }
}

@MainActor
final class SystemDashboardPopoverLayout: ObservableObject {
    @Published var height: CGFloat
    @Published var quotaDetailsExpanded = false
    /// "Additional addresses" under the Network row, open.
    @Published var additionalAddressesExpanded = false

    init(height: CGFloat) {
        self.height = height
    }

    /// False, and nothing changes, when the value is already `expanded`.
    @discardableResult
    func setQuotaDetailsExpanded(_ expanded: Bool) -> Bool {
        guard quotaDetailsExpanded != expanded else { return false }
        quotaDetailsExpanded = expanded
        return true
    }

    /// Same rule for the addresses: false, and nothing changes, when it already is `expanded`. The
    /// caller tells the controller, which resizes the panel, as for Quota details.
    @discardableResult
    func setAdditionalAddressesExpanded(_ expanded: Bool) -> Bool {
        guard additionalAddressesExpanded != expanded else { return false }
        additionalAddressesExpanded = expanded
        return true
    }
}

@MainActor
enum SystemDashboardPopoverMeasurement {
    static func naturalHeight(
        for model: SystemDashboardModel,
        layout: SystemDashboardPopoverLayout? = nil,
        billingState: DashboardAPIBillingLinkState = .init(),
        claudeUsageState: DashboardClaudeUsageLinkState = .init()
    ) -> CGFloat? {
        let controller = NSHostingController(
            rootView: SystemDashboardPopoverView(
                measuring: model,
                layout: layout,
                billingState: billingState,
                claudeUsageState: claudeUsageState
            )
        )
        controller.view.layoutSubtreeIfNeeded()
        let measured = controller.view.fittingSize.height
        guard measured.isFinite, measured > 0 else { return nil }
        return measured
    }
}
