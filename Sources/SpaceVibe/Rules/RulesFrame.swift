import SwiftUI

/// The Rules region of the redesign's frame (RB-R4; RD-R10 Rules, RD26, RD-R2 Rules row, RD-R17 Honesty): the parts it hands
/// the frame. The filter row's agent dropdown picks the page: Claude Code's is editable (grid, rules, inspector, `Add Rule…`), every other
/// CLI's is read only in its own terms and has no inspector. The views share the page's one `RulesPageState`.
enum RulesFrame {
    @MainActor
    static func content(model: FrameModel) -> FramePageContent {
        let state = RulesPageState.of(model)
        let list = RulesListModel.from(model.store, view: state.view, file: model.router.route.scope, query: model.search.query)
        let controls = AnyView(RulesFilterRow(model: model, state: state))
        // Another CLI's page lists no rules, so it has nothing to search (the mock's `srch()` filters the rule table).
        guard list.isClaudePage else {
            return FramePageContent(filters: controls, body: AnyView(RulesReadOnlyList(model: model, state: state)))
        }
        let selected = list.row(model.router.route.selection)
        return FramePageContent(
            filters: controls,
            searchItems: Self.searchItems,
            headerButton: AnyView(RulesPrimaryButton(model: model, state: state)),
            body: AnyView(RulesList(model: model, state: state)),
            inspector: AnyView(RulesInspector(model: model, state: state)),
            overlayActions: selected.map { row in
                AnyView(RulesRowActionButtons(actions: actions(for: row, list: list, state: state), state: state, file: list.file))
            },
            dialog: state.shownAddDraft.map { draft in
                FrameDialog(id: "rules.add", cancel: { state.closeAdd() }) {
                    RulesAddSheet(state: state, draft: draft, fileName: RulesListModel.fileName(draft.file, projects: list.projects))
                }
            }
        )
    }

    static let searchItems = "rules"
    static let changeToAskTitle = "Change to Ask"
    static let removeTitle = "Remove Rule"
    static let addTitle = "Add Rule\u{2026}"

    /// A row's actions, one list for its context menu, accessibility actions, the Item menu and the row's cell (RD-R16): a
    /// whole-tool allow gets `Change to Ask` first; every rule of a file the page may write gets `Remove Rule`, red on a
    /// whole-tool allow (the mock's `rbtn('Remove Rule', { d: w })`). A file that cannot be read gets none.
    @MainActor
    static func actions(for row: RulesRuleRow, list: RulesListModel, state: RulesPageState) -> [FrameRowAction] {
        guard list.isWritable else { return [] }
        let pending = state.isPending(RulesPageState.removeControl(list.file))
        var out: [FrameRowAction] = []
        if row.isWideAllow {
            out.append(FrameRowAction(id: "changeToAsk", title: changeToAskTitle, shortcut: .changeToAsk) {
                state.change(row.rule, to: .ask, fileName: list.fileName)
            })
        }
        out.append(FrameRowAction(id: "remove", title: removeTitle, shortcut: .remove, isDestructive: row.isWideAllow, isEnabled: !pending) {
            state.remove(row.rule, fileName: list.fileName)
        })
        return out
    }

    /// The buttons the selected row draws in its 172 action cell: `Remove Rule` only, as in the mock; `Change to Ask` is the
    /// inspector dial's Ask and sits in the context menu and the Item menu.
    static func rowButtons(_ actions: [FrameRowAction]) -> [FrameRowAction] { actions.filter { $0.id == "remove" } }

    /// `Remove Rule`'s look: red on a whole-tool allow, otherwise the quiet button (the mock's `rbtn('Remove Rule', { q: !w,
    /// d: w })`).
    static func buttonKind(_ action: FrameRowAction) -> PushButtonStyle.Kind { action.isDestructive ? .destructive : .quiet }

    /// The header button once rules are ticked ("Remove 104"); the tooltip and VoiceOver say the whole thing.
    static func removeSelectedTitle(_ count: Int) -> String { "Remove \(NumberWording.count(count))" }

    /// "Remove 104 selected rules".
    static func removeSelectedHelp(_ count: Int) -> String { "Remove \(NumberWording.plural(count, "selected rule"))" }
}

/// The filter row: on Claude Code's page the Global / Project pills, then the agent dropdown at the right edge (the mock's
/// `drop('All agents')`; Rules shows one agent at a time, so it names the agent shown).
struct RulesFilterRow: View {
    let model: FrameModel
    let state: RulesPageState

    var body: some View {
        @Bindable var state = state
        let list = RulesListModel.from(model.store, view: state.view, file: model.router.route.scope, query: model.search.query)
        if list.isClaudePage {
            FilterPill("Global", isOn: list.isGlobal) { state.pick(scopeIsProject: false, projects: list.projects) }
            FilterPill("Project", isOn: !list.isGlobal) { state.pick(scopeIsProject: true, projects: list.projects) }
        }
        Spacer(minLength: 0)
        DropdownPill(list.cli.name) { state.isCLIMenuOpen.toggle() }
            .help("Choose the agent")
            .accessibilityLabel("Agent")
            .popover(isPresented: $state.isCLIMenuOpen, arrowEdge: .bottom) {
                MenuPanel(entries: CLIMenuEntries.picker(list.cliOptions, chosen: list.cli.id),
                          pick: { state.pick(cli: $0) }, close: { state.isCLIMenuOpen = false })
            }
    }
}

/// The header's button: `Add Rule…` on a file the page may write, or `Remove N` once rules are ticked (never primary,
/// RD-R9). The mock's one filled button sits in the panel, so this stays a neutral header button.
struct RulesPrimaryButton: View {
    let model: FrameModel
    let state: RulesPageState

    var body: some View {
        let list = RulesListModel.from(model.store, view: state.view, file: model.router.route.scope, query: model.search.query)
        switch list.primary {
        case .none:
            EmptyView()
        case .addRule:
            CommandButton(RulesFrame.addTitle, icon: .plus, size: .header) { state.openAdd() }
                .help("Add an Allow, Ask or Deny rule to \(list.fileName)")
        case .removeSelected(let count):
            CommandButton(RulesFrame.removeSelectedTitle(count), icon: .trash, size: .header,
                          isLoading: state.isPending(RulesPageState.removeControl(list.file))) {
                state.removeSelected(list.removal, fileName: list.fileName)
            }
            .help(RulesFrame.removeSelectedHelp(count))
            .accessibilityLabel(RulesFrame.removeSelectedHelp(count))
        }
    }
}

/// The selected row's buttons, with the write's pending state at the button (FE-L2): in the row's action cell and at the
/// top of the overlay inspector.
struct RulesRowActionButtons: View {
    let actions: [FrameRowAction]
    let state: RulesPageState
    let file: FrameScope

    var body: some View {
        ForEach(RulesFrame.rowButtons(actions)) { action in
            Button(action.title) { action.perform() }
                .buttonStyle(PushButtonStyle(RulesFrame.buttonKind(action), size: .small,
                                             isLoading: state.isPending(RulesPageState.removeControl(file))))
                .focusEffectDisabled()
                .disabled(!action.isEnabled)
                .help(action.tooltip)
        }
    }
}
