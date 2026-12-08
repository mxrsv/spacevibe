import SwiftUI

/// The Rules page of the dark mock (PT-R4; `pages/rules.mjs`, mock S39, S42, S48, S49, D18, D19): the hero row (Wide allows,
/// then Rules, Files and Codex), the filter pills and the agent dropdown, the file list card (one row per Claude Code rule
/// file, then the read-only agents), and the right panel (one file with its capabilities and rules, Codex's read-only summary,
/// or the wide allows when nothing is selected). Every part reads the page's one `RulesPageState`.
enum RulesFrame {
    @MainActor
    static func content(model: FrameModel) -> FramePageContent {
        let state = RulesPageState.of(model)
        let list = state.list()
        let failed: Bool = if case .failed = list?.phase { true } else { false }
        return FramePageContent(
            // The read failed: one card and nothing else (mock S74).
            filters: failed ? nil : AnyView(RulesFilterRow(state: state)),
            hero: failed ? nil : AnyView(RulesHeroRow(state: state)),
            searchItems: searchItems,
            headerButton: AnyView(RulesSelectButton(state: state)),
            body: AnyView(RulesListCard(state: state)),
            inspector: AnyView(RulesPanel(state: state)),
            ownsPanel: true,
            // As `RulesPanel` decides: one file or a read-only agent, else the wide allows.
            panelIsIdle: list?.phase != .normal || (list?.shown == nil && list?.shownReadOnly == nil),
            overlayActions: nil,
            dialog: state.shownAddDraft.map { draft in
                FrameDialog(id: "rules.add", cancel: { state.closeAdd() }) {
                    RulesAddSheet(state: state, draft: draft, fileName: RulesListModel.fileName(draft.file, projects: list?.projects ?? []))
                }
            }
        )
    }

    static let searchItems = "rules"

    /// The verdicts as the dropdowns list them.
    static let verdictOptions: [(id: String, title: String)] = CoreVerdict.allCases.map { ($0.rawValue, PermissionDial.title($0)) }

    /// "Remove 3 Rules" (Title Case, PT9), the select mode's button.
    static func removeTitle(_ count: Int) -> String { "Remove \(NumberWording.count(count)) \(count == 1 ? "Rule" : "Rules")" }
}

/// The hero row (`heroRow(heroTile(…), [tileB(…) x3])`, mock D18, S82): Wide allows, then Rules, Files and Codex. Pending
/// blocks while the global file is read; the search never changes them (AR3).
struct RulesHeroRow: View {
    let state: RulesPageState
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let figures = state.list()?.figures ?? RulesFigures()
        let short = chrome.windowHeight > 0 && chrome.windowHeight < FrameRole.compactBelowHeight
        let compact = chrome.windowWidth < FrameRole.compactBelowWidth
        let pending = figures.rules == nil
        HeroTileRow(form: .at(windowWidth: chrome.windowWidth)) {
            HeroFigureTile(value: figures.wide.map(NumberWording.count), label: "Wide allows",
                           unit: figures.wide == 1 ? "rule" : "rules", sub: pending ? "Reading rule files" : figures.wideWhere,
                           tone: (figures.wide ?? 0) > 0 ? .amber : .plain, short: short)
        } first: {
            StatFigureTile(icon: .rules, label: "Rules", value: figures.rules.map(NumberWording.count), unit: pending ? "" : "in Claude Code",
                           sub: pending ? "Waiting" : figures.askDeny, compactSides: compact, hidesSub: short)
        } second: {
            StatFigureTile(icon: .fileText, label: "Files", value: figures.files.map(NumberWording.count),
                           unit: pending ? "" : figures.files == 1 ? "rule file" : "rule files",
                           sub: pending ? "Waiting" : figures.filesSplit, compactSides: compact, hidesSub: short)
        } third: {
            StatFigureTile(icon: .terminalWindow, label: "Codex", value: pending ? nil : figures.codexRules.map(NumberWording.count) ?? "\u{2013}",
                           unit: pending || figures.codexRules == nil ? "" : figures.codexRules == 1 ? "command rule" : "command rules",
                           sub: pending ? "Waiting" : figures.hasCodex ? (figures.codexRules == nil ? "Not read" : figures.codexSub) : "Not reported",
                           compactSides: compact, hidesSub: short)
        }
    }
}

/// The filter row (mock S39): the five pills with their counts (none while the global file is read), then the agent dropdown
/// at the right edge ("All agents", or the agent picked).
struct RulesFilterRow: View {
    let state: RulesPageState

    var body: some View {
        @Bindable var state = state
        if let list = state.list() {
            let pending = list.phase != .normal
            ForEach(RulesFileFilter.allCases, id: \.self) { filter in
                FilterPill(filter.title, count: pending ? nil : list.filterCount(filter), isOn: state.view.filter == filter) {
                    state.filter(filter)
                }
            }
            Spacer(minLength: 0)
            let options = list.agents.map { CLIMenuEntries.Option(cli: CLIIdentity(id: $0.id, name: $0.name), isSupported: true) }
            DropdownPill(list.agentTitle) { state.isCLIMenuOpen.toggle() }
                .help("Choose the agents the list covers")
                .accessibilityLabel("Agents shown")
                .anchoredOverlay(isPresented: state.isCLIMenuOpen, id: "rules.agents", placement: .menu(.trailing), onOutsideTap: { state.isCLIMenuOpen = false }) {
                    MenuPanel(entries: CLIMenuEntries.scope(options, scope: state.view.cli),
                              pick: { id in state.scope(id == CLIMenuEntries.allID ? nil : id) },
                              close: { state.isCLIMenuOpen = false })
                }
        }
    }
}

/// The header's button (`btn('listChecks', 'Select')` / `Done`, mock S47): the panel's rules take a checkbox. Disabled while
/// no file whose rules may be written is shown.
struct RulesSelectButton: View {
    let state: RulesPageState

    var body: some View {
        let list = state.list()
        let selecting = state.view.isSelecting
        CommandButton(selecting ? "Done" : FrameHeaderButton.selectTitle, icon: selecting ? .check : .listChecks, size: .header) {
            state.setSelecting(!selecting)
        }
        .disabled(!selecting && !(list?.canSelect ?? false))
        .help(selecting ? "Leave select mode" : list?.canSelect == true ? "Tick rules to remove them" : "Select a rule file to tick its rules")
    }
}
