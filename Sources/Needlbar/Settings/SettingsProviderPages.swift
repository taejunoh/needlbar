import AppKit
import NeedlbarClaudeStatusLineSupport
import NeedlbarCore
import SwiftUI

/// The four provider pages: a grouped form each. Groups follow section 6.4 of the dashboard
/// redesign spec; the controls and words are the ones the old Connection cards carried.
extension SettingsView {
    @ViewBuilder
    func providerPage(_ provider: ProviderID) -> some View {
        if provider == .claude {
            providerForm(provider)
                .onAppear { claudeStatusLineState = claudeStatusLineManager.recover() }
                .onReceive(claudeStatusLineTimer) { _ in
                    claudeStatusLineState = claudeStatusLineManager.recover()
                }
        } else {
            providerForm(provider)
        }
    }

    private func providerForm(_ provider: ProviderID) -> some View {
        Form {
            providerDisplayGroup(provider)
            switch provider {
            case .claude:
                claudeQuotaGroup
                claudeAutomaticChecksGroup
                claudeStatusLineGroup
            case .codex: codexConnectionGroup
            case .cursor: grokConnectionGroup
            case .gemini: geminiConnectionGroup
            }
            apiBillingGroup(provider)
        }
        .settingsFormAppearance()
    }

    // MARK: Display

    private func displayPreference(_ provider: ProviderID) -> AIProviderDisplayPreference {
        systemMonitorModel.value.ai[provider] ?? .defaults(for: provider)
    }

    func shownInText(_ provider: ProviderID) -> String {
        let preference = displayPreference(provider)
        return ProviderShownInText.text(menuBar: preference.menuBarVisible, dashboard: preference.dashboardVisible)
    }

    @ViewBuilder
    private func providerDisplayGroup(_ provider: ProviderID) -> some View {
        Section {
            Picker("Value", selection: Binding(
                get: { displayPreference(provider).metric },
                set: { systemMonitorModel.setAIProvider(provider, metric: $0) })
            ) {
                ForEach(AIProviderDisplayMetric.settingsOrder, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
            LabeledContent("Shown in") {
                HStack(spacing: 8) {
                    Text(shownInText(provider)).foregroundStyle(.secondary).textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: false)
                    // The provider's show toggles live in the first page's list.
                    Button("Change…") { navigation.page = .layout }
                }
            }
        } header: {
            SettingsGroupTitle("Display")
        }
    }

    // MARK: Claude quota

    /// "72%", "72% · Last known" or "Unavailable".
    nonisolated static func quotaValueText(percent: String?, isLastKnown: Bool) -> String {
        guard let percent else { return "Unavailable" }
        return isLastKnown ? "\(percent) · Last known" : percent
    }

    var claudeQuotaGroup: some View {
        Section {
            claudeQuotaRows
            SettingsFootnote(text: "Quota comes from Claude Code's /usage report, run on this Mac. Sign-in stays with Claude Code.")
        } header: {
            SettingsGroupTitle("Quota")
        }
    }

    /// The rows of the Quota group, from the figure the dashboard row draws from and the
    /// popover presentation's reasons and Fable window.
    @ViewBuilder var claudeQuotaRows: some View {
        let figure = claudeQuotaPresentation.figure
        let value = claudeQuotaPresentation.value
        LabeledContent("Quota", value: Self.quotaValueText(percent: figure.percent, isLastKnown: figure.isLastKnown))
            .textSelection(.enabled)
        if let awaiting = figure.awaitingText {
            Text(awaiting).font(.caption).foregroundStyle(.secondary)
        }
        if let reason = value.quotaFailureReasonText {
            SettingsReasonLines(reason: reason, detail: value.quotaFailureDetailText)
        }
        if let source = figure.sourceText {
            LabeledContent("Source", value: source)
        }
        if let lastChecked = figure.lastCheckedText {
            LabeledContent(figure.observationLabel, value: lastChecked)
        }
        if let fable = value.claudeFable {
            LabeledContent("Fable weekly", value: Self.quotaValueText(percent: fable.remaining, isLastKnown: fable.isLastKnown))
            if let checked = value.fableLastCheckedText {
                LabeledContent("Fable last checked", value: checked)
            }
        } else {
            LabeledContent("Fable weekly", value: Self.quotaValueText(percent: nil, isLastKnown: false))
        }
        if let reason = value.fableFailureReasonText {
            SettingsReasonLines(reason: reason, detail: value.quotaFailureDetailText)
        }
        claudeQuotaButtons
        if claudeUsageState.showsFailure {
            StatusText("Couldn't open Claude usage. Try again.", tone: .actionFailed)
        }
    }

    private var claudeQuotaButtons: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)
            if let checkNow = claudeCheckNowAction {
                Button { actions.checkClaudeNow() } label: { ClaudeCheckNowButtonLabel(action: checkNow, alignment: .center) }
                    .disabled(checkNow.isInFlight)
                    .accessibilityLabel(checkNow.currentTitle)
            }
            Button("View Claude usage") { claudeUsageState.openUsage(openClaudeUsage) }
        }
    }

    // MARK: Claude automatic checks and status line

    /// The opt-in for automatic `/usage` runs. Absent when the actions carry no
    /// preference, as in the acceptance build.
    @ViewBuilder var claudeAutomaticChecksRows: some View {
        if actions.claudeAutomaticChecksEnabled != nil {
            SettingsSwitchRow(title: ClaudeAutomaticChecksCopy.settingsToggle, isOn: Binding(
                get: { actions.claudeAutomaticChecksEnabled ?? false },
                set: { actions.setClaudeAutomaticChecksEnabled($0) }))
        }
    }

    @ViewBuilder var claudeAutomaticChecksGroup: some View {
        if let enabled = actions.claudeAutomaticChecksEnabled {
            Section {
                claudeAutomaticChecksRows
                SettingsFootnote(text: claudeAutomaticChecksCaption(enabled: enabled))
            } header: {
                SettingsGroupTitle("Automatic checks")
            }
        }
    }

    var claudeStatusLineGroup: some View {
        Section {
            SettingsSwitchRow(title: "Show Claude quota from Claude Code", isOn: Binding(
                get: {
                    switch claudeStatusLineState {
                    case .waitingForData, .connected: true
                    default: false
                    }
                },
                set: { setClaudeStatusLineEnabled($0) }))
            LabeledContent("Status", value: claudeStatusLineStatusText)
            if claudeStatusLineState == .configurationChanged {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Button("Reconnect") { setClaudeStatusLineEnabled(true) }
                    Button("Disconnect bridge") { setClaudeStatusLineEnabled(false) }
                }
            }
            if let claudeStatusLineError {
                StatusText(claudeStatusLineError, tone: .actionFailed)
            }
            SettingsFootnote(texts: [
                "Updates arrive when an active Claude Code session emits status-line data. The first value may take time to appear.",
                "Your existing status-line command is kept in a private local copy, including after disconnect, so delayed invocations can finish.",
            ])
        } header: {
            SettingsGroupTitle("Claude Code status line")
        }
    }

    // MARK: Connections

    var codexConnectionGroup: some View {
        Section {
            let state = actions.loginState(for: .codex)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                loginStatusLine(state)
                Spacer(minLength: 12)
                Button("Sign in with ChatGPT") { actions.connect(.codex) }
                    .disabled(isLoginInFlight(for: .codex))
            }
        } header: {
            SettingsGroupTitle("Connection")
        }
    }

    /// A failure is a status line with its symbol; every other state is plain secondary text.
    /// Cancelling is the user's own choice, so it stays plain.
    @ViewBuilder private func loginStatusLine(_ state: ProviderLoginState) -> some View {
        let text = ProviderLoginCopy.statusLine(for: state)
        if ProviderLoginCopy.dashboardFailureLine(for: state) != nil {
            StatusText(text, tone: .actionFailed)
        } else {
            Text(text).foregroundStyle(.secondary)
        }
    }

    var grokConnectionGroup: some View {
        Section {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Grok Build, formerly Cursor. Usage comes from an existing local Cursor cache. Quota is available in Grok Spending.")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 12)
                Button("Open Grok Spending", action: openCursorSpending)
            }
        } header: {
            SettingsGroupTitle("Connection")
        }
    }

    var geminiConnectionGroup: some View {
        Section {
            Text("Usage from Antigravity, including other models it runs. Remaining quota is not available.")
                .foregroundStyle(.secondary)
        } header: {
            SettingsGroupTitle("Connection")
        }
    }

    // MARK: API billing

    @ViewBuilder
    func apiBillingGroup(_ provider: ProviderID) -> some View {
        if let action = ProviderAPIBillingAction(provider: provider) {
            Section {
                SettingsSwitchRow(title: "Show API billing link", isOn: Binding(
                    get: { systemMonitorModel.value.ai[provider]?.apiBillingLinkVisible ?? false },
                    set: { systemMonitorModel.setAPIBillingLinkVisible($0, for: provider) }))
                SettingsFootnote(text: "\(action.providerLabel) · \(action.destination.absoluteString)")
            } header: {
                SettingsGroupTitle("API billing")
            }
        }
    }
}

/// A failed check's reason as a warning status line, with its detail wrapped under it.
struct SettingsReasonLines: View {
    let reason: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            StatusText(reason, tone: .needsAttention)
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
