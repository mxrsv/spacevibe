import SwiftUI

/// The Skills and Subagents pages of the dark mock (PT-R4; mock D1 to D14, S1 to S35, D42 to D47; `bodyC`, `rowAll`,
/// `railLint`, `railIdle` and `railSelect` in the mock's `build.mjs`): the hero row, the filter pills and the agent dropdown,
/// the ranked list card, and the right panel (one skill, the idle task lists, or the removal review). Both pages are this one
/// implementation with their `EquipKind` (`SkillsFrame`, `SubagentsFrame`); every part reads the page's one
/// `EquipPageState`.
enum EquipFrame {
    @MainActor
    static func content(_ kind: EquipKind, model: FrameModel) -> FramePageContent {
        let state = EquipPageState.of(model, kind: kind)
        let list = state.list()
        let failed: Bool = if case .failed = list.phase { true } else { false }
        return FramePageContent(
            // The read failed: one card and nothing else (mock S74).
            filters: failed || list.phase == .empty ? nil : AnyView(EquipFilterRow(state: state)),
            hero: failed ? nil : AnyView(EquipHeroRow(state: state)),
            searchItems: list.phase == .empty ? nil : kind.searchItems,
            headerButton: AnyView(EquipSelectButton(state: state)),
            body: AnyView(EquipListCard(state: state)),
            inspector: AnyView(EquipPanel(state: state)),
            ownsPanel: true,
            // As `EquipPanel` decides: one row or the review, else the (pending) task lists.
            panelIsIdle: list.phase != .normal || list.isScanning
                || (!list.view.isSelecting && list.row(model.router.route.selection) == nil),
            overlayActions: nil,
            dialog: state.sheet.map { _ in
                FrameDialog(id: "\(kind.page.rawValue).sheet", cancel: { state.cancelSheet() }) { EquipSheetDialog(state: state) }
            } ?? state.shared.map { _ in
                FrameDialog(id: "\(kind.page.rawValue).shared", cancel: { state.shared = nil }) { EquipSharedDialog(state: state) }
            })
    }

    /// A row's actions as its context-menu items, accessibility actions and the Item menu (RD-R16): `Add to…` and `Remove…`
    /// open the per-CLI sheet for that row. A plugin or project row has none: it is read-only.
    @MainActor
    static func actions(for row: EquipListRow, list: EquipListModel, state: EquipPageState) -> [FrameRowAction] {
        guard list.canRemove(row) else { return [] }
        let busy = state.isPending(EquipControl.sheet(list.kind.page))
        return [
            FrameRowAction(id: "addTo", title: "Add to…", shortcut: .addTo, isEnabled: !busy) { state.openSheet(.add, rows: [row.id]) },
            FrameRowAction(id: "remove", title: "Remove…", shortcut: .remove, isDestructive: true, isEnabled: !busy) {
                state.openSheet(.remove, rows: [row.id])
            },
        ]
    }

    /// The agent strip of a row (mock S9, S21, S31): one tile per agent the world reports that has the kind, in the fixed
    /// order; installed, missing (dimmed) or worth adding (the violet dashed ring of a Balance gap).
    static func strip(_ row: EquipListRow) -> [AgentLogoStrip.Entry] {
        row.toggles.compactMap { toggle in
            if case .notSupported = toggle.presence { return nil }
            let presence: AgentLogoTile.Presence = toggle.isOn ? .installed : row.gapCLIs.contains(toggle.cli.id) ? .worthAdding : .missing
            return AgentLogoStrip.Entry(name: toggle.cli.name, glyph: glyph(toggle.cli), presence: presence)
        }
    }

    static func glyph(_ cli: CLIIdentity) -> AgentTileGlyph {
        CoreLimitsCLI(rawValue: cli.id).map(AgentTileGlyph.mark) ?? .letter(of: cli.name)
    }
}

/// The hero row (`heroRow(heroTile(…), [tileB(…) x3])`, mock D2, D45, S11, S79 to S83): Installed, then In use, Never used
/// and Worth adding; on Subagents (`subagents.mjs`) In use, Never ran and In one agent only. Pending blocks while the first
/// scan counts; the search never changes them (AR3).
struct EquipHeroRow: View {
    let state: EquipPageState
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let list = state.list()
        let figures = list.figures
        let word = list.kind.plural.lowercased()
        let short = chrome.windowHeight > 0 && chrome.windowHeight < FrameRole.compactBelowHeight
        let compact = chrome.windowWidth < FrameRole.compactBelowWidth
        let pending = figures.inUse == nil
        let skills = list.kind.variant == .skills
        HeroTileRow(form: .at(windowWidth: chrome.windowWidth)) {
            HeroFigureTile(value: figures.installed.map(NumberWording.count), label: "Installed", unit: figures.installed == nil ? "" : word,
                           sub: figures.installed == nil ? "Counting \(word)" : "Across \(Self.agents(figures, namesThem: !skills))",
                           short: short)
        } first: {
            StatFigureTile(icon: .activity, label: "In use", value: figures.inUse.map(NumberWording.count),
                           unit: figures.installed.map { "of \(NumberWording.count($0))" } ?? "",
                           sub: pending ? "Waiting" : skills ? "\(NumberWording.count(figures.neverUsed ?? 0)) never used" : "Ran in the logs read",
                           compactSides: compact, hidesSub: short)
        } second: {
            StatFigureTile(icon: .moon, label: list.kind.neverTitle, value: figures.neverUsed.map(NumberWording.count), unit: pending ? "" : word,
                           sub: pending ? "Waiting" : skills ? "\(NumberWording.count(figures.readyToDecide ?? 0)) ready to decide"
                               : "\(NumberWording.count(figures.neverRanReadOnly ?? 0)) read-only",
                           compactSides: compact, hidesSub: short)
        } third: {
            if skills {
                let worth = figures.worthAdding ?? 0
                StatFigureTile(icon: .copyPlus, label: "Worth adding", value: figures.worthAdding.map(NumberWording.count), unit: pending ? "" : word,
                               sub: pending ? "Waiting" : worth > 0 ? "Missing somewhere" : "None missing",
                               tone: !pending && worth > 0 ? .violet : .plain, compactSides: compact, hidesSub: short)
            } else {
                StatFigureTile(icon: .copyPlus, label: "In one agent only", value: figures.oneAgentOnly.map(NumberWording.count),
                               unit: pending ? "" : word, sub: pending ? "Waiting" : Self.copyable(figures),
                               compactSides: compact, hidesSub: short)
            }
        }
    }

    /// Subagents' third tile sub: "Can be copied" when every one can, else how many can (a read-only one has no copy).
    static func copyable(_ figures: EquipFigures) -> String {
        let only = figures.oneAgentOnly ?? 0, copyable = figures.oneAgentCopyable ?? 0
        if copyable == 0 { return "None to copy" }
        return copyable == only ? "Can be copied" : "\(NumberWording.count(copyable)) can be copied"
    }

    /// "2 agents", or by name ("Claude Code and Codex", Subagents' `heroTile`) while three or fewer fit the line.
    static func agents(_ figures: EquipFigures, namesThem: Bool) -> String {
        namesThem && (1...3).contains(figures.agents) ? CLINames.sentence(figures.agentNames) : NumberWording.plural(figures.agents, "agent")
    }
}

/// The filter row (mock S5, S22): the four pills with their counts (none while the first scan counts), then the agent
/// dropdown at the right edge ("All agents", or the agent picked).
struct EquipFilterRow: View {
    let state: EquipPageState

    var body: some View {
        @Bindable var state = state
        let list = state.list()
        // Each agent's line counts what it carries ("13 skills", the mock's `overlay-menu`).
        let options = list.clis.map { cli in
            let held = list.all.filter { row in row.toggles.contains { $0.cli.id == cli.id && $0.isOn } }.count
            return CLIMenuEntries.Option(cli: CLIIdentity(id: cli.id, name: cli.name), isSupported: cli.supports.supports(list.kind.kind),
                                         count: list.phase == .normal ? NumberWording.plural(held, list.kind.noun.lowercased()) : nil)
        }
        ForEach(list.kind.filters, id: \.self) { filter in
            FilterPill(filter.title(list.kind), count: list.filterCount(filter), isOn: state.view.filter == filter) { state.filter(filter) }
        }
        Spacer(minLength: 0)
        DropdownPill(CLIMenuEntries.scopeTitle(options, scope: state.view.cli)) { state.isCLIMenuOpen.toggle() }
            .help("Choose the agents these lists cover")
            .accessibilityLabel("Agents shown")
            .anchoredOverlay(isPresented: state.isCLIMenuOpen, id: "equip.agents", placement: .menu(.trailing), onOutsideTap: { state.isCLIMenuOpen = false }) {
                MenuPanel(entries: CLIMenuEntries.scope(options, scope: state.view.cli),
                          pick: { id in state.scope(id == CLIMenuEntries.allID ? nil : id) },
                          close: { state.isCLIMenuOpen = false })
            }
    }
}

/// The per-CLI sheet (RD-R11 "Bulk and Remove…") as the page's dialog over the whole window (RD-R16): a row's `Add to…` and
/// `Remove…`, the panel's Remove and an agent's last copy.
struct EquipSheetDialog: View {
    let state: EquipPageState

    var body: some View {
        if let sheet = state.sheet {
            let list = state.list()
            PerCLISheet(model: EquipSheet.model(sheet, rows: list.all, kind: list.kind, clis: list.clis),
                        isWorking: state.isPending(EquipControl.sheet(list.kind.page)),
                        toggle: { state.sheetToggle($0) }, switchMode: { state.sheetSwitch($0) },
                        cancel: { state.cancelSheet() }, confirm: { state.confirmSheet() })
        }
    }
}

/// The shared-file confirmation (RD-R11 "Shared files") as the page's dialog over the whole window (`overlay-stop`'s card):
/// a row's logo, tile or an agent's trash in the panel turned off a copy whose file other agents read too.
struct EquipSharedDialog: View {
    let state: EquipPageState

    var body: some View {
        if let prompt = state.shared {
            let list = state.list()
            SharedFileConfirmation(itemName: list.row(prompt.removal.rowID)?.name ?? "this item", icon: list.kind.page.icon,
                                   wording: prompt.removal.wording,
                                   cancel: { state.shared = nil }, removeForAll: { state.confirmShared(copyFirst: false) },
                                   copyThenRemove: prompt.removal.savable.isEmpty ? nil : { state.confirmShared(copyFirst: true) })
        }
    }
}

/// The header's button (`btn('listChecks', 'Select')` / `btn('check', 'Done')`, mock S32, S47): select mode on and off; below 1100 pt
/// with rows ticked, `Review N` (`FrameSelectButton`).
/// Disabled while the rows are read or counted (mock S73) and when nothing can be listed.
struct EquipSelectButton: View {
    let state: EquipPageState

    var body: some View {
        let list = state.list()
        FrameSelectButton(isSelecting: list.view.isSelecting, ticked: list.picked.count, isDisabled: !list.canSelect,
                          selectHelp: "Tick \(list.kind.plural.lowercased()) to remove them") { state.setSelecting(!list.view.isSelecting) }
    }
}
