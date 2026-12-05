import AppKit
import SwiftUI

/// What every pane of the Settings page reads and how it reports back: the preferences it edits, the store's facts, the
/// clock, the frame's toast (a refused setting, a copied command) and the Journal window.
@MainActor
struct SettingsPaneContext {
    let facts: SettingsFacts
    let now: Date
    let cli: CLIPreferences
    let glance: GlancePreferences
    let countdown: LimitsCountdownPreferences
    let loginItem: LoginItem
    /// The data folder Settings › Data shows (`SettingsDataWording.dataFolder()`).
    let dataFolder: URL
    let toast: (String, ToastTone) -> Void
    let showJournal: () -> Void
}

// MARK: List

/// The list card (`.all-card` "Settings · by area", mock D49: the page's left half): one 56 pt row per pane with its kind
/// tile, name and summary; the Updates row carries the update badge while a check runs, found an update or failed. The
/// header search filters the panes by name and summary.
struct SettingsListCard: View {
    let selection: SettingsPane
    let update: SettingsUpdateRow
    var search: FrameSearch?
    var select: (SettingsPane) -> Void = { _ in }

    var body: some View {
        let panes = SettingsPane.matching(search?.query ?? FrameSearchQuery(""))
        ListCard("Settings · by area", caption: NumberWording.plural(panes.count, "area")) {
            if panes.isEmpty, let search, !search.query.isEmpty {
                FrameSearchNoMatch(items: "settings", search: search)
            }
            ForEach(Array(panes.enumerated()), id: \.element) { index, pane in
                let isLit = pane == selection
                let previousLit = index > 0 && panes[index - 1] == selection
                ListRowSurface(pane.title, height: .twoLine, selection: isLit ? .selected : .none,
                               hairlineAbove: RowHairline.above(isFirst: index == 0, isLit: isLit, previousIsLit: previousLit),
                               action: { select(pane) }) {
                    SettingsPaneRowColumns(pane: pane, badge: pane == .updates ? update.badge : nil)
                }
            }
        }
        .hugsRows()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// One pane row (`li.pn`): the kind tile, the name over the summary, the badge at the end.
private struct SettingsPaneRowColumns: View {
    let pane: SettingsPane
    let badge: SettingsUpdateRow.Badge?
    @Environment(\.listRowLight) private var light

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            KindTile(icon: pane.icon, word: pane.title)
            VStack(alignment: .leading, spacing: SpaceRole.step2) {
                Text(pane.title)
                    .typeRole(light.isSelected ? .bodyMedium : .bodyText)
                    .foregroundStyle(ColorRole.ink)
                    .lineLimit(1)
                Text(pane.summary)
                    .typeRole(.quiet)
                    .foregroundStyle(ColorRole.ink3)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let badge { SettingsUpdateBadge(badge: badge) }
        }
    }
}

/// The Updates row's badge (`U[state].tag`): violet Update available, grey Checking…, amber Check failed.
struct SettingsUpdateBadge: View {
    let badge: SettingsUpdateRow.Badge

    var body: some View {
        switch badge {
        case .available: ToneBadge("Update available", tone: .violet, icon: .download)
        case .checking: ToneBadge("Checking\u{2026}", tone: .grey, icon: .arrowClockwise)
        case .failed: ToneBadge("Check failed", tone: .amber, icon: .warning)
        }
    }
}

// MARK: Panel

/// The right panel (`detail(pane)`): the pane's title section, then one section per row (a hairline between), as
/// settings.png draws them. Limits adds the capture's copy commands as the panel's action group.
struct SettingsPanel: View {
    let pane: SettingsPane
    let context: SettingsPaneContext
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        if pane == .limits {
            RightPanel(scrolls: true, isSheet: isSheet) { sections } actions: {
                PanelActionGroup { SettingsCaptureActions(context: context) }
            }
        } else {
            RightPanel(scrolls: true, isSheet: isSheet) { sections }
        }
    }

    @ViewBuilder
    private var sections: some View {
        PanelTitleSection(icon: pane.icon, title: pane.title, subLine: pane.panelLine)
        switch pane {
        case .general: SettingsGeneralPane(context: context)
        case .clis: SettingsCLIsPane(context: context)
        case .limits: SettingsLimitsPane(context: context)
        case .data: SettingsDataPane(context: context)
        case .updates: SettingsUpdatesPane(context: context)
        }
    }
}

// MARK: General

/// Open at login, Appearance and the Session widget switch (GW18). Appearance is the frame's look, Glass or Solid (PT5); the
/// theme choice is hidden while the app is dark only (PT4). The widget is the v5 store (`GlancePreferences`), so the app keeps
/// one stored value.
private struct SettingsGeneralPane: View {
    let context: SettingsPaneContext
    @Environment(AppearanceStore.self) private var appearance
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let login = context.loginItem.status
        SettingsRow(LoginItemWording.title, detail: Self.loginDetail(login)) {
            if login == .needsApproval {
                CommandButton(LoginItemWording.openSettings) { context.loginItem.openSystemSettings() }
            }
            TrackSwitch(LoginItemWording.title, isOn: login.isOn, isDisabled: !login.canChange) {
                if let refusal = context.loginItem.set(!login.isOn) { context.toast(refusal, .danger) }
            }
        }
        // Read from macOS on appearance, on the page's timeline and when the app comes forward, so a choice made in System
        // Settings › Login Items shows here without leaving the page.
        .loginItemStatusFollows(context.loginItem, now: context.now)
        lookRow
        SettingsRow(Self.widget, detail: Self.widgetDetail) {
            TrackSwitch(Self.widget, isOn: context.glance.isEnabled) { context.glance.isEnabled.toggle() }
        }
    }

    private var lookRow: some View {
        let glassUsable = MaterialLook.glassAvailable && !reduceTransparency
        let shown = MaterialLook.decide(preferred: appearance.look, glassAvailable: MaterialLook.glassAvailable,
                                        reduceTransparency: reduceTransparency)
        return SettingsRow(Self.appearanceTitle, detail: glassUsable ? Self.glassDetail : Self.glassOffDetail) {
            FilterPill("Glass", isOn: shown == .glass) { appearance.look = .glass }
                .disabled(!glassUsable)
                .opacity(glassUsable ? 1 : OpacityRole.disabled)
                .help(glassUsable ? "" : Self.glassOffDetail)
            FilterPill("Solid", isOn: shown == .solid) { appearance.look = .solid }
        }
    }

    static let appearanceTitle = "Appearance"
    static let glassDetail = "Glass lets the desktop show through the sidebar; Solid keeps it opaque."
    static let glassOffDetail = "Glass needs macOS 26 with Reduce Transparency off, so the window draws Solid."
    static let widget = "Session widget"
    static let widgetDetail = "A small strip over every app that shows running and waiting sessions; drag it to any corner or edge"

    static func loginDetail(_ status: LoginItemStatus) -> String {
        switch status {
        case .off, .on: LoginItemWording.detail
        case .needsApproval: LoginItemWording.needsApproval
        case .unavailable(let reason): reason
        }
    }
}

// MARK: CLIs

/// Show and Balance per CLI (RB-R8, "Pinning", "Show guard") as table rows, in registry order, then the footnote.
private struct SettingsCLIsPane: View {
    let context: SettingsPaneContext

    var body: some View {
        let registry = context.facts.registry
        let rows = SettingsCLIRow.rows(registry: registry, preferences: context.cli, installed: context.facts.installedForBalance)
        if rows.isEmpty {
            SettingsFootnote("No CLIs yet. SpaceVibe lists them once it has read the registry.")
        } else {
            VStack(spacing: 0) {
                DataTableRow(.header) {
                    Text("CLI").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Show").frame(width: TableColumnWidth.settingsSwitch, alignment: .leading)
                    Text("Balance").frame(width: TableColumnWidth.settingsSwitch, alignment: .leading)
                }
                ForEach(rows) { row in SettingsCLITableRow(row: row, registry: registry, context: context) }
            }
        }
        SettingsFootnote(SettingsCLIRow.footnote(pinCount: context.cli.pins(in: registry, installed: context.facts.installedForBalance).count))
    }
}

private struct SettingsCLITableRow: View {
    let row: SettingsCLIRow
    let registry: [CoreRegistryCLI]
    let context: SettingsPaneContext

    var body: some View {
        DataTableRow {
            HStack(spacing: SpaceRole.step8) {
                AgentLogoTile(row.cli.name, glyph: CoreLimitsCLI(rawValue: row.id).map(AgentTileGlyph.mark) ?? .letter(of: row.cli.name))
                Text(row.cli.name)
                Text(row.supports).typeRole(.quiet).foregroundStyle(ColorRole.ink3).truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(row.supports)
            TrackSwitch("Show \(row.cli.name)", isOn: row.isShown, isDisabled: !row.canChangeShow) {
                if let refusal = context.cli.setShown(!row.isShown, for: row.id, in: registry) {
                    context.toast(SettingsCLIRow.refusal(refusal, name: row.cli.name), .danger)
                }
            }
            .frame(width: TableColumnWidth.settingsSwitch, alignment: .leading)
            TrackSwitch("Compare \(row.cli.name) in Balance", isOn: row.isPinned, isDisabled: !row.canChangePin) {
                let change = context.cli.changePin(!row.isPinned, for: row.id, in: registry, installed: context.facts.installedForBalance)
                if let refusal = change.refusal {
                    context.toast(SettingsCLIRow.refusal(refusal, name: row.cli.name), .danger)
                } else if let note = SettingsCLIRow.pinNote(change, registry: registry) {
                    // A second switch moved with this one (RD55): said in place, so the change is never silent.
                    context.toast(note, .info)
                }
            }
            .frame(width: TableColumnWidth.settingsSwitch, alignment: .leading)
        }
    }
}

// MARK: Limits

/// The Weekly countdown lead (RD33, `LimitsCountdownPreferences`: the v5 key) and the status-line capture's state (RD24): the
/// app copies its commands (the panel's action group, `SettingsCaptureActions`), never runs them (S-R4).
private struct SettingsLimitsPane: View {
    let context: SettingsPaneContext

    var body: some View {
        SettingsRow(SettingsLimitsWording.weeklyCountdown, detail: SettingsLimitsWording.weeklyCountdownDetail) {
            FrameSegmentedControl(segments: WeeklyCountdownLead.allCases.map { FrameSegment(id: String($0.rawValue), title: $0.title) },
                                  selection: String(context.countdown.weeklyLead.rawValue),
                                  label: SettingsLimitsWording.weeklyCountdown, size: .small) { id in
                if let lead = Int(id).flatMap(WeeklyCountdownLead.init(rawValue:)) { context.countdown.weeklyLead = lead }
            }
        }
        SettingsRow(SettingsLimitsWording.capture, detail: SettingsLimitsWording.snapshot(context.facts, now: context.now)) { EmptyView() }
            .help(SettingsLimitsWording.failure(context.facts) ?? "")
        SettingsFootnote(SettingsLimitsWording.footnote)
    }
}

/// Copy Install Command and Copy Remove Command (RD24): the commands go to the clipboard and the toast says so.
private struct SettingsCaptureActions: View {
    let context: SettingsPaneContext

    var body: some View {
        CommandButton(SettingsLimitsWording.copyInstall, icon: .copy) { copy(remove: false) }
        CommandButton(SettingsLimitsWording.copyRemove, icon: .copy) { copy(remove: true) }
    }

    private func copy(remove: Bool) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(SettingsLimitsWording.command(remove: remove), forType: .string)
        context.toast(LimitsPage.copiedMessage, .info)
    }
}

// MARK: Data

/// The data folder, the Journal and SpaceVibe's trash, with no Empty (RD25).
private struct SettingsDataPane: View {
    let context: SettingsPaneContext

    var body: some View {
        let trash = SettingsDataWording.trashFolder(in: context.dataFolder)
        let hasTrash = FileManager.default.fileExists(atPath: trash.path)
        SettingsRow(SettingsDataWording.dataFolder, detail: SettingsDataWording.shown(context.dataFolder)) {
            finderButton(context.dataFolder)
        }
        SettingsRow(SettingsDataWording.journal, detail: SettingsDataWording.journalDetail(context.facts)) {
            CommandButton(SettingsDataWording.showJournal, icon: .clockCounterClockwise, action: context.showJournal)
        }
        SettingsRow(SettingsDataWording.trash, detail: SettingsDataWording.trashDetail) {
            finderButton(trash)
                .disabled(!hasTrash)
                .help(hasTrash ? "" : SettingsDataWording.trashMissing)
        }
    }

    private func finderButton(_ folder: URL) -> some View {
        CommandButton(SettingsDataWording.revealInFinder, icon: .folderOpen) {
            NSWorkspace.shared.activateFileViewerSelecting([folder])
        }
    }
}

// MARK: Updates

/// What the last check found with Check Now (View Update once one is found), and Sparkle's daily check, over
/// `UpdateController` (S-R5: Sparkle is the only request; a build without a feed URL makes none and says so). Opening the
/// pane never starts a check.
private struct SettingsUpdatesPane: View {
    let context: SettingsPaneContext
    @Environment(UpdateController.self) private var updates

    var body: some View {
        let row = SettingsUpdateRow.of(updates.status, lastCheck: updates.lastCheck, version: updates.version,
                                       isRunning: updates.isRunning, now: context.now)
        SettingsRow(row.name, detail: row.line) {
            switch row.action {
            case .viewUpdate:
                CommandButton(SettingsUpdateRow.viewUpdate, icon: .download, tone: .primary) { updates.checkForUpdates() }
            case .checkNow(let isEnabled, let isLoading):
                CommandButton(SettingsUpdateRow.checkNow, icon: .arrowClockwise, isLoading: isLoading) { updates.checkNow() }
                    .disabled(!isEnabled)
            }
        }
        SettingsRow(SettingsUpdateRow.automatic, detail: SettingsUpdateRow.automaticDetail) {
            TrackSwitch(SettingsUpdateRow.automatic, isOn: updates.automaticChecks, isDisabled: !updates.isRunning) {
                updates.automaticChecks.toggle()
            }
        }
    }
}

// MARK: Rows

/// One Settings row (the mock's `.sr`): the name at 13/500 over a quiet line, the control at the end, 20 apart, at least 40
/// high. The panel puts a hairline between rows.
struct SettingsRow<Control: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder var control: Control

    init(_ title: String, detail: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
    }

    var body: some View {
        HStack(spacing: SpaceRole.step20) {
            VStack(alignment: .leading, spacing: SpaceRole.step2) {
                Text(title)
                    .typeRole(.bodyMedium)
                    .foregroundStyle(ColorRole.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .typeRole(.quiet)
                        .foregroundStyle(ColorRole.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: PanelRole.settingDetailMaxWidth, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            HStack(spacing: SpaceRole.step8) { control }
                .fixedSize()
        }
        .frame(maxWidth: .infinity, minHeight: SizeRole.listRow, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

/// The quiet sentence under a pane's rows.
struct SettingsFootnote: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .typeRole(.quiet)
            .foregroundStyle(ColorRole.ink3)
            .fixedSize(horizontal: false, vertical: true)
    }
}
