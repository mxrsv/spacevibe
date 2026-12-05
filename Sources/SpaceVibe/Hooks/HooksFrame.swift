import SwiftUI

/// The Hooks page of the dark mock (PT-R4; `src/pages/hooks.mjs`, mock S36 to S49, S70, D17, D42): the hero row (Dead, then
/// With errors, Never ran and Total), the filter pills and the agent dropdown, the list card grouped by event, and the right
/// panel (one Hook, the idle task lists, or the select-mode review). Every part reads the page's one `HooksPageState`.
enum HooksFrame {
    @MainActor
    static func content(model: FrameModel) -> FramePageContent {
        let state = HooksPageState.of(model)
        let list = state.list()
        let failed: Bool = if case .failed = list.phase { true } else { false }
        return FramePageContent(
            // The read failed with nothing read before: the failed card alone (mock S74).
            filters: failed || list.phase == .empty ? nil : AnyView(HooksFilterRow(state: state)),
            hero: failed ? nil : AnyView(HooksHeroRow(state: state)),
            searchItems: failed || list.phase == .empty ? nil : searchItems,
            headerButton: AnyView(HooksSelectButton(state: state)),
            body: AnyView(HooksListCard(state: state)),
            inspector: AnyView(HooksPanel(state: state)),
            ownsPanel: true,
            // As `HooksPanel` decides: one Hook or the review, else the task lists.
            panelIsIdle: list.phase != .normal || (!list.view.isSelecting && list.row(model.router.route.selection) == nil),
            overlayActions: nil)
    }

    static let searchItems = "hooks"

    /// A row's actions as its context-menu items, accessibility actions and the Item menu (RD-R16): `Remove Hook` on a Hook
    /// the page may write (Hooks never ask: Undo), and `Copy Command` (⇧⌘C) on every Hook, which writes nothing.
    @MainActor
    static func actions(for row: HooksListRow, state: HooksPageState, toasts: ToastCenter) -> [FrameRowAction] {
        var out: [FrameRowAction] = []
        if row.isWritable {
            out.append(FrameRowAction(id: "remove", title: HooksPanelFacts.removeTitle, shortcut: .remove, isDestructive: true,
                                      isEnabled: !state.isPending(HooksRemoval.control(for: row))) { state.remove(row) })
        }
        out.append(FrameRowAction(id: copyID, title: copyTitle, shortcut: .copyCommand) { state.copyCommand(row, toasts: toasts) })
        return out
    }

    static let copyID = "copyCommand"
    static let copyTitle = "Copy Command"

    /// The agent tile of a row: its CLI's mark.
    static func agent(_ row: HooksListRow, cli: CoreRegistryCLI?) -> AgentLogoStrip.Entry {
        let name = cli?.name ?? row.cli
        return AgentLogoStrip.Entry(name: name, glyph: EquipFrame.glyph(CLIIdentity(id: row.cli, name: name)), presence: .installed)
    }
}

/// The hero row (`heroRow(heroTile(dead, 'Dead', 'hooks', 'Script file missing', 'a'), [With errors, Never ran, Total])`):
/// the dead Hooks, the same figure the sidebar shows (AR3), then the Hooks with errors in the last 7 days, the never ran
/// ones and every Hook per agent. Pending blocks while the scan judges the rows.
struct HooksHeroRow: View {
    let state: HooksPageState
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let figures = state.list().figures
        let short = chrome.windowHeight > 0 && chrome.windowHeight < FrameRole.compactBelowHeight
        let compact = chrome.windowWidth < FrameRole.compactBelowWidth
        let pending = figures.dead == nil
        HeroTileRow(form: .at(windowWidth: chrome.windowWidth)) {
            let dead = figures.dead ?? 0
            HeroFigureTile(value: figures.dead.map(NumberWording.count), label: "Dead", unit: pending ? "" : word(dead),
                           sub: pending ? "Judging hooks" : dead > 0 ? "Script file missing" : "No script missing",
                           tone: dead > 0 ? .amber : .plain, short: short)
        } first: {
            let failing = figures.failing ?? 0
            StatFigureTile(icon: .warning, label: "With errors",
                           value: figures.failingUnknown ? "–" : figures.failing.map(NumberWording.count),
                           unit: pending || figures.failingUnknown ? "" : word(failing),
                           sub: pending ? "Waiting" : figures.failingUnknown ? "Not counted by the core" : "Errored in 7 days",
                           tone: !pending && failing > 0 ? .red : .plain, compactSides: compact, hidesSub: short)
        } second: {
            let never = figures.neverRan ?? 0
            StatFigureTile(icon: .moon, label: "Never ran", value: figures.neverRan.map(NumberWording.count),
                           unit: pending ? "" : word(never),
                           sub: pending ? "Waiting" : never == 0 ? "Every hook ran" : figures.neverRanAllProject ? "Project \(word(never))" : "Zero runs in the logs",
                           compactSides: compact, hidesSub: short)
        } third: {
            StatFigureTile(icon: .hooks, label: "Total", value: figures.total.map(NumberWording.count),
                           unit: figures.total.map(word) ?? "", sub: figures.total == nil ? "Reading" : figures.perAgentLine,
                           compactSides: compact, hidesSub: short)
        }
    }

    private func word(_ count: Int) -> String { count == 1 ? "hook" : "hooks" }
}

/// The filter row (`pill('All · 9', true)`, Dead, With errors, Never ran, then `drop('All agents')` at the right edge): the
/// four pills with their counts (none while the scan judges the rows), then the agent dropdown (every shown agent in the
/// fixed order, one without Hooks listed disabled).
struct HooksFilterRow: View {
    let state: HooksPageState

    var body: some View {
        @Bindable var state = state
        let list = state.list()
        ForEach(HooksFilter.allCases, id: \.self) { filter in
            FilterPill(filter.title, count: list.count(filter), isOn: state.view.filter == filter) { state.filter(filter) }
        }
        Spacer(minLength: 0)
        DropdownPill(CLIMenuEntries.scopeTitle(list.cliOptions, scope: state.view.cli)) { state.isCLIMenuOpen.toggle() }
            .help("Choose the agents these lists cover")
            .accessibilityLabel("Agents shown")
            .anchoredOverlay(isPresented: state.isCLIMenuOpen, id: "hooks.agents", placement: .menu(.trailing), onOutsideTap: { state.isCLIMenuOpen = false }) {
                MenuPanel(entries: CLIMenuEntries.scope(list.cliOptions, scope: state.view.cli),
                          pick: { id in state.filter(cli: id == CLIMenuEntries.allID ? nil : id) },
                          close: { state.isCLIMenuOpen = false })
            }
    }
}

/// The header's button (`btn('listChecks', 'Select')` / `btn('check', 'Done')`, mock S32, S47): select mode on and off.
/// Disabled while the rows are read or judged, and when no Hook can be written.
struct HooksSelectButton: View {
    let state: HooksPageState

    var body: some View {
        let list = state.list()
        let selecting = list.view.isSelecting
        CommandButton(selecting ? "Done" : FrameHeaderButton.selectTitle, icon: selecting ? .check : .listChecks, size: .header) {
            state.setSelecting(!selecting)
        }
        .disabled(!(list.canSelect || selecting))
        .help(selecting ? "Leave select mode" : "Tick hooks to remove several at once")
    }
}
