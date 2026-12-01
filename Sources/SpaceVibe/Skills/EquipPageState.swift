import Foundation
import Observation

/// The Skills or Subagents page's own state while the frame shows it (AR3): the view state (filter, CLI pick, ticks), the open
/// menu, legend, sheet and shared-file confirmation, and the writes they start. The list, the toolbar and the inspector are
/// separate views the frame places, so they share this one object: one per page per `FrameModel` (`FrameModel.pageState`),
/// made the first time the page draws.
@MainActor
@Observable
final class EquipPageState {
    /// Where an open shared-file confirmation is anchored: under the row's logo or under the inspector's tile.
    enum Anchor: Equatable, Sendable { case row, tile }

    struct SharedPrompt: Equatable, Sendable {
        let removal: EquipSharedRemoval
        let anchor: Anchor
    }

    let kind: EquipKind
    var view = EquipViewState()
    var isCLIMenuOpen = false
    var isLegendOpen = false
    var sheet: EquipSheetState?
    var shared: SharedPrompt?
    /// The inspector's long description shows in full.
    var isDescriptionExpanded = false

    @ObservationIgnored private weak var model: FrameModel?

    init(kind: EquipKind, model: FrameModel? = nil) {
        self.kind = kind
        self.model = model
    }

    static func of(_ model: FrameModel, kind: EquipKind) -> EquipPageState {
        model.pageState(EquipPageState.self, page: kind.page) { EquipPageState(kind: kind, model: model) }
    }

    // MARK: Reading

    /// The page's derivation now, from the store (observed) and this state.
    func list(now: Date = Date()) -> EquipListModel {
        guard let model else {
            return EquipListModel.make(kind: kind, world: FrameWorld(snapshot: FrameSnapshot(), now: now), loading: [], failed: [],
                                       failure: nil, view: view, now: now)
        }
        let store = model.store
        let built = store.stampedWorld(now: now)
        var failure: String?
        if case .failed(let message) = store.states[.loadout] { failure = message }
        let key = ListKey(world: built.stamp, view: view, query: model.search.query, loading: store.loading, failed: store.failedEmpty,
                          failure: failure)
        if let cachedList, cachedList.key == key { return cachedList.list }
        listBuilds += 1
        let list = EquipListModel.make(kind: kind, world: built.world, loading: key.loading, failed: key.failed, failure: failure,
                                       view: view, query: key.query, now: now)
        cachedList = (key, list)
        return list
    }

    /// What one list derivation depends on beside the kind: the world it came from (`FrameStore.stampedWorld`), the view state,
    /// the search and the store's loading and failed sources. The page's toolbar, list, panel and rows all ask for the list in one
    /// render; while these hold it is built once.
    private struct ListKey: Equatable {
        let world: Int
        let view: EquipViewState
        let query: FrameSearchQuery
        let loading: Set<FrameSource>
        let failed: Set<FrameSource>
        let failure: String?
    }

    @ObservationIgnored private var cachedList: (key: ListKey, list: EquipListModel)?
    /// How many lists were built (the tests count the cache's misses).
    @ObservationIgnored private(set) var listBuilds = 0

    var router: FrameRouter? { model?.router }
    var search: FrameSearch? { model?.search }
    var store: FrameStore? { model?.store }

    func isPending(_ control: String) -> Bool { model?.writes.isPending(control) ?? false }

    /// The row's CLIs whose logo or tile has a write running: that CLI's own toggle, or every one of the row while another
    /// write of it runs (a shared-file removal, the sheet, or a write started on another page: one busy key per row).
    func pendingToggles(_ row: EquipListRow) -> Set<String> {
        let ids = row.toggles.map(\.cli.id)
        let own = Set(ids.filter { isPending(EquipControl.toggle(row.id, $0)) })
        if own.isEmpty, model?.writes.isRowBusy(row.id) == true { return Set(ids) }
        return own
    }

    // MARK: View state

    func toggle(_ id: String) { view = view.toggling(id) }
    func toggleAll(_ ids: [String]) { view = view.togglingAll(ids) }
    func filter(_ filter: EquipFilter) { view = view.filtering(filter) }

    func scope(_ cli: String?) {
        view = view.scoping(cli)
        isCLIMenuOpen = false
    }

    /// `Select N Suggested` (RD41): shows the Never ran rows first when the page shows all, then ticks the suggested ones the
    /// page now shows; pressed again when all are ticked, it clears them (the mock's `selsug`).
    func selectSuggested() {
        if view.filter == .all { view = view.filtering(.neverRan) }
        toggleAll(list().suggested)
    }

    func select(_ id: String?) {
        if id != router?.route.selection { isDescriptionExpanded = false }
        router?.select(id)
    }

    /// The page closed: no sheet or confirmation waits for it.
    func closeOverlays() {
        sheet = nil
        shared = nil
        isCLIMenuOpen = false
        isLegendOpen = false
    }

    // MARK: Logo toggles and tiles

    /// A write on the row runs: any of its logos or tiles, or a shared-file removal of it.
    func isRowBusy(_ row: EquipListRow) -> Bool { !pendingToggles(row).isEmpty }

    /// A logo or tile pressed: copy, remove, or ask first when another CLI reads the file (RD-R11). Nothing changes on screen
    /// before the core answers (AR4). Returns the write's task (tests wait on it).
    ///
    /// While any write on the row runs, no press on it starts another: two logos turned off quickly would each be judged
    /// against the world before either landed, and together take the last copy without `Remove…` (D53). The press is judged
    /// again from the store's world now (a write's re-read lands before its pending ends), never from the row it was drawn
    /// with. The write's control is pending before this returns, so two presses in one main-actor turn cannot both pass.
    @discardableResult
    func press(_ drawn: CLIToggleState, on drawnRow: EquipListRow, from anchor: Anchor) -> Task<Void, Never>? {
        // An Undo that runs (a toast's, or the Journal window's) may change the row too: wait for it as for a write on it.
        guard let model, !isRowBusy(drawnRow), !model.writes.isUndoing, let row = list().row(drawnRow.id),
              let toggle = row.toggles.first(where: { $0.cli.id == drawn.cli.id }) else { return nil }
        let registry = model.store.snapshot.registry
        let control = EquipControl.toggle(row.id, toggle.cli.id)
        switch EquipToggles.intent(toggle, row: row.row, readers: row.readers) {
        case .none:
            return nil
        case .add(let cli):
            return run(.copyTo(row.row, targets: [cli], registry: registry, control: control))
        case .removeFrom(let cli):
            return run(.removeFrom(row.row, clis: [cli], registry: registry, control: control))
        case .removeMembers(_, let members):
            return run(.removeMembers([row.row], members: members, registry: registry, control: control))
        case .confirm(let removal):
            shared = SharedPrompt(removal: removal, anchor: anchor)
            return nil
        }
    }

    /// The Skills panel's "Add to" on a worth-adding row (RS-T7): copy the skill into each of `clis` that cannot read it, as the
    /// per-agent Add does. One agent is exactly that press (`press`: `loadout.copyTo`, its toast and Undo); several are one
    /// `loadout.copyTo` naming every target, so "All k agents" is one write with one toast and one Undo. An id whose tile would not
    /// add (it reads the skill now, has no folder of its own for it, or is not a toggle) is left out, judged from the store's
    /// world now. Nothing runs while a write on the row does.
    @discardableResult
    func add(_ drawn: EquipListRow, to clis: [String]) -> Task<Void, Never>? {
        guard let model, !isRowBusy(drawn), !model.writes.isUndoing, let row = list().row(drawn.id) else { return nil }
        let addable = row.toggles.filter { toggle in
            clis.contains(toggle.cli.id) && EquipToggles.intent(toggle, row: row.row, readers: row.readers) == .add(cli: toggle.cli.id)
        }
        if addable.count == 1 { return press(addable[0], on: row, from: .tile) }
        guard !addable.isEmpty else { return nil }
        return run(.copyTo(row.row, targets: addable.map(\.cli.id), registry: model.store.snapshot.registry, control: EquipControl.addAll(row.id)))
    }

    /// The confirmation's `Remove for N CLIs`, or with `copyFirst` its `Copy to …, then remove`: exactly the members it named,
    /// after the copy when there is one, as one press with one toast and one Undo (RD56, `FrameWrite.copyThenRemove`). The
    /// write is pending before this returns, so a second press in the same turn starts nothing.
    @discardableResult
    func confirmShared(copyFirst: Bool) -> Task<Void, Never>? {
        guard let model, let prompt = shared, let row = list().row(prompt.removal.rowID) else {
            shared = nil
            return nil
        }
        shared = nil
        let registry = model.store.snapshot.registry
        let removal = prompt.removal
        let control = EquipControl.shared(row.id)
        let copied = copyFirst ? removal.savable : []
        return run(copied.isEmpty
            ? .removeMembers([row.row], members: removal.members, registry: registry, control: control, shared: true)
            : .copyThenRemove(row.row, copyTo: copied, members: removal.members, registry: registry, control: control))
    }

    // MARK: Keep

    /// The Skills panel's Keep (RS-T6): `findings.keep` through the frame's write path (the same call Inbox's Keep makes), so it
    /// shows its toast with Undo and the skill stops counting as ready to decide once the store has re-read the Keep list. Not
    /// while a write of the row runs or an Undo does.
    @discardableResult
    func keep(_ row: EquipListRow) -> Task<Void, Never>? {
        guard let model, !isRowBusy(row), !model.writes.isUndoing else { return nil }
        return run(.keep(findingID: row.id, label: SkillPanelWording.kept))
    }

    // MARK: The per-CLI sheet

    /// `Add to…`, `Remove from…` (the ticked rows), `Remove N…` (the same, Remove mode) and an item's `Remove…`.
    func openSheet(_ mode: PerCLISheetModel.Mode, rows: [String]) {
        guard !rows.isEmpty else { return }
        shared = nil
        sheet = EquipSheetState(mode: mode, rowIDs: rows)
    }

    func sheetToggle(_ cli: String) {
        guard var next = sheet else { return }
        if next.ticked.contains(cli) { next.ticked.remove(cli) } else { next.ticked.insert(cli) }
        sheet = next
    }

    /// The Add to / Remove from switch: the lines mean something else, so the ticks clear.
    func sheetSwitch(_ mode: PerCLISheetModel.Mode) {
        guard let current = sheet else { return }
        sheet = EquipSheetState(mode: mode, rowIDs: current.rowIDs)
    }

    func cancelSheet() {
        guard !isPending(EquipControl.sheet(kind.page)) else { return }
        sheet = nil
    }

    /// The sheet's confirm, as one write with one toast and one Undo (RD56): a removal is one `loadout.removeMany`, or one
    /// `loadout.removeFrom` per row without a readers map; an add is one `loadout.copyTo` per row. The write is pending before
    /// this returns (`FrameWrites.start`), so a second press in the same turn starts nothing; the sheet waits for the answer.
    @discardableResult
    func confirmSheet() -> Task<Void, Never>? {
        guard let model, let current = sheet, !current.ticked.isEmpty else { return nil }
        guard let write = sheetWrite(current) else {
            close(current)
            return nil
        }
        guard let task = model.writes.start(write) else { return nil }
        return Task { @MainActor in
            _ = await task.value
            close(current)
        }
    }

    /// The Skills review's Remove (RS-T9): the sheet's removal with every installed agent ticked, for `ids` (those that can be
    /// written), as ONE write: one `loadout.removeMany` of exactly the folders `EquipSheet.removal` names (or, for rows without a
    /// readers map, the per-row fallback), one toast, one Undo. The review panel is the confirmation, so no sheet opens. Nil when
    /// nothing can be removed, a write on one of the rows runs, or an Undo does; else the write's task, true when the core answered
    /// without a refusal. Pending before this returns, as every press (`FrameWrites.start`).
    @discardableResult
    func removeEverywhere(_ ids: [String]) -> Task<Bool, Never>? {
        guard let model, !model.writes.isUndoing else { return nil }
        let current = list()
        let rows = ids.filter { current.row($0)?.isTickable == true }
        guard !rows.isEmpty else { return nil }
        let everyone = Set(model.store.snapshot.registry.map(\.id))
        guard let write = sheetWrite(EquipSheetState(mode: .remove, rowIDs: rows, ticked: everyone)) else { return nil }
        return model.writes.start(write)
    }

    /// The rows the sheet acted on leave the selection either way (a refusal said so in its toast), and it closes.
    private func close(_ current: EquipSheetState) {
        view = EquipViewState(filter: view.filter, cli: view.cli, ticked: view.ticked.subtracting(current.rowIDs))
        sheet = nil
    }

    /// What the sheet's confirm writes, nil when it would write nothing.
    private func sheetWrite(_ current: EquipSheetState) -> FrameWrite? {
        guard let model else { return nil }
        let list = list()
        let registry = model.store.snapshot.registry
        let order = list.clis.map(\.id)
        let control = EquipControl.sheet(kind.page)
        switch current.mode {
        case .add:
            let steps = EquipSheet.additions(current, rows: list.all, order: order)
            return steps.isEmpty ? nil : .addEach(steps, registry: registry, control: control)
        case .remove:
            if let removal = EquipSheet.removal(current, rows: list.all) {
                return removal.members.isEmpty ? nil : .removeMembers(removal.rows, members: removal.members, alsoReadBy: removal.alsoReadBy,
                                                                     registry: registry, control: control)
            }
            let steps = EquipSheet.removeFromEach(current, rows: list.all, order: order)
            return steps.isEmpty ? nil : .removeFromEach(steps, registry: registry, control: control)
        }
    }

    /// The press's write, its control pending at once (`FrameWrites.start`): the row is busy before this returns, so a second
    /// press in the same main-actor turn finds it busy (D53).
    private func run(_ write: FrameWrite) -> Task<Void, Never>? {
        guard let task = model?.writes.start(write) else { return nil }
        return Task { @MainActor in _ = await task.value }
    }
}
