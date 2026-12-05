import SwiftUI

/// The Skills and Subagents regions of the redesign's frame (RB-R2; RD14–RD16, RD21/D53, RD31, RD-R11, RD-R12, RD-R13, RD-A6;
/// the mock's `pageEquip`, `src/c-inbox-equip.js`): the parts one page hands the frame. Both pages are this one implementation
/// with their `EquipKind` (`SkillsFrame`, `SubagentsFrame`). The list, the filter row's `All / Never ran` pills and agent
/// dropdown, the header's `Select` / `Remove N…`, and the panel share the page's one `EquipPageState`.
enum EquipFrame {
    @MainActor
    static func content(_ kind: EquipKind, model: FrameModel) -> FramePageContent {
        let state = EquipPageState.of(model, kind: kind)
        let list = state.list()
        return FramePageContent(
            filters: list.phase == .empty ? nil : AnyView(EquipFilterRow(state: state)),
            // The mock draws no search on the empty page (`mid` is empty there).
            searchItems: list.phase == .empty ? nil : kind.searchItems,
            headerButton: AnyView(EquipRemoveSelectedButton(state: state)),
            body: AnyView(EquipList(state: state)),
            inspector: AnyView(EquipInspector(state: state)),
            // The rows draw no action buttons (their logos are the actions, as the mock's), so the overlay repeats none.
            overlayActions: nil,
            dialog: state.sheet.map { _ in
                FrameDialog(id: "\(kind.page.rawValue).sheet", cancel: { state.cancelSheet() }) { EquipSheetDialog(state: state) }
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
}

/// The filter row (`system.md` section 2 "Filter row"): `All · N` and `Never ran · N` as filter pills (the counts of the rows
/// the agent pick leaves, before the search; none while the first scan counts), then the agent dropdown at the right edge
/// ("All agents", or the agent picked).
struct EquipFilterRow: View {
    let state: EquipPageState

    var body: some View {
        @Bindable var state = state
        let list = state.list()
        let options = list.clis.map { CLIMenuEntries.Option(cli: CLIIdentity(id: $0.id, name: $0.name), isSupported: $0.supports.supports(list.kind.kind)) }
        ForEach(EquipFilter.allCases, id: \.self) { filter in
            FilterPill(filter.title, count: list.filterCount(filter), isOn: state.view.filter == filter) { state.filter(filter) }
        }
        Spacer(minLength: 0)
        DropdownPill(CLIMenuEntries.scopeTitle(options, scope: state.view.cli)) { state.isCLIMenuOpen.toggle() }
            .help("Choose the agents these lists cover")
            .accessibilityLabel("Agents shown")
            .popover(isPresented: $state.isCLIMenuOpen, arrowEdge: .bottom) {
                MenuPanel(heading: CLIMenuEntries.scopeHeading, entries: CLIMenuEntries.scope(options, scope: state.view.cli),
                          pick: { id in state.scope(id == CLIMenuEntries.allID ? nil : id) },
                          close: { state.isCLIMenuOpen = false })
            }
    }
}

/// The per-CLI sheet (RD-R11 "Bulk and Remove…") as the page's dialog over the whole window (RD-R16).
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

/// The header's button (`head(…, btn('listChecks', 'Select'))`): `Select` while no row is ticked, disabled, as the rows'
/// boxes do the selecting; `Remove N…` once rows are ticked, which opens the per-CLI sheet for the ticked rows shown, so it
/// names who loses them before anything is written. Empty while the first scan runs or the page is empty.
struct EquipRemoveSelectedButton: View {
    let state: EquipPageState

    var body: some View {
        let list = state.list()
        if let title = list.primaryTitle {
            let picked = list.picked
            CommandButton(title,
                          icon: picked.isEmpty ? .listChecks : .trash, size: .header,
                          isLoading: state.isPending(EquipControl.sheet(list.kind.page))) {
                state.openSheet(.remove, rows: picked.map(\.id))
            }
            .disabled(picked.isEmpty)
            .help(picked.isEmpty ? FrameHeaderButton.selectHelp : title)
        }
    }
}
