import Foundation
import Observation

/// The Skills or Subagents page's own state while the frame shows it (AR3): the view state (pill, agent pick, ticks, select
/// mode), the open menus, sheet and shared-file confirmation, whether the panel was closed, and the writes they start. The
/// hero, the list, the header button and the panel are separate views the frame places, so they share this one object: one
/// per page per `FrameModel` (`FrameModel.pageState`), made the first time the page draws.
@MainActor
@Observable
final class EquipPageState {
    /// Where the press that asks came from: a list row's logo (none today: the rows draw a passive strip) or the panel's agent
    /// row. The confirmation is drawn under the panel's agent row either way.
    enum Anchor: Equatable, Sendable { case row, tile }

    struct SharedPrompt: Equatable, Sendable {
        let removal: EquipSharedRemoval
        let anchor: Anchor
    }

    let kind: EquipKind
    var view = EquipViewState()
    var isCLIMenuOpen = false
    var sheet: EquipSheetState?
    var shared: SharedPrompt?
    /// The panel's × was pressed (mock D14 O2): nothing is selected and the panel shows the two task lists (mock S28) until a
    /// row is picked again; the first-row rule (RD44) waits meanwhile.
    var isPanelClosed = false
    /// The Worth adding task row whose `Add To` menu is open.
    var addMenuRow: String?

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
        return EquipListModel.from(model.store, kind: kind, view: view, query: model.search.query, now: now)
    }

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

    /// The header's `Select` / `Done` (mock S32): select mode on or off; leaving it drops every tick.
    func setSelecting(_ on: Bool) { view = view.selecting(on) }

    /// A row's `Remove` in the panel (the Never used task list, a never used row's `Remove N Folders`): select mode with only
    /// that row ticked, so the removal review names what goes before anything is written.
    func review(_ id: String) {
        view = EquipViewState(filter: view.filter, cli: view.cli, ticked: [id], isSelecting: true)
    }

    func scope(_ cli: String?) {
        view = view.scoping(cli)
        isCLIMenuOpen = false
    }

    /// The Never used list's "Select the N ready to decide" (RD41): select mode on the Never used pill with the suggested rows
    /// ticked, so the removal review lists them; pressed again when all are ticked, it clears them (the mock's `selsug`).
    func selectSuggested() {
        if view.filter != .neverRan { view = view.filtering(.neverRan) }
        view.isSelecting = true
        toggleAll(list().suggested)
    }

    /// `Clear Selection` in the `N selected` head: every tick goes, the filter and the CLI pick stay.
    func clearSelection() { view.ticked = [] }

    func select(_ id: String?) {
        if id != nil { isPanelClosed = false }
        router?.select(id)
    }

    /// The panel's ×: nothing selected, the task lists show (mock S28, D14 O2).
    func closePanel() {
        isPanelClosed = true
        router?.select(nil)
    }

    /// The page closed: no sheet or confirmation waits for it.
    func closeOverlays() {
        sheet = nil
        shared = nil
        isCLIMenuOpen = false
        addMenuRow = nil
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
                return removal.members.isEmpty ? nil : .removeMembers(removal.rows, members: removal.members, registry: registry, control: control)
            }
            let steps = EquipSheet.removeFromEach(current, rows: list.all, order: order)
            return steps.isEmpty ? nil : .removeFromEach(steps, registry: registry, control: control)
        }
    }

    // MARK: Task rows and the removal review

    /// Keep on a Never used row (RD26): the same `findings.keep` Inbox's Keep writes, journaled, with Undo on its toast. The row
    /// stays Never used; it is only no longer suggested.
    @discardableResult
    func keep(_ id: String) -> Task<Void, Never>? {
        guard let row = list().row(id), row.isNeverRan else { return nil }
        return run(.keep(findingID: row.id, label: "Kept \(row.name). It is no longer suggested for removal."))
    }

    /// A Worth adding row's `Add To` pick: `loadout.copyTo` into that agent's own folder, the write the panel's Add does.
    @discardableResult
    func addTo(_ id: String, cli: String) -> Task<Void, Never>? {
        addMenuRow = nil
        guard let row = list().row(id), let toggle = row.toggles.first(where: { $0.cli.id == cli }) else { return nil }
        return press(toggle, on: row, from: .tile)
    }

    /// The control `Remove N Folders` shows pending at.
    static func reviewControl(_ page: FramePage) -> String { "equip.review:\(page.rawValue)" }

    /// `Remove N Folders` (mock S32, S105): the ticked rows shown, whole, as one `loadout.removeMany` with one toast and one
    /// Undo (`RowRemoval.members` names every member that shares a file, so the engine takes what the review named). The
    /// review is the confirmation: it named the folders and every agent that loses them. Nothing changes on screen before the
    /// core answers (AR4); accepted, select mode ends; refused, the ticks stay and the toast says why.
    @discardableResult
    func removeTicked() -> Task<Void, Never>? {
        guard let model else { return nil }
        let world = model.store.world()
        let list = list()
        let rows = world.removalSet(selected: Set(list.picked.map(\.id)), shown: list.visible.map(\.row))
        guard !rows.isEmpty else { return nil }
        let write = FrameWrite.removeMany(rows, ids: RowRemoval.members(rows, in: world), registry: world.snapshot.registry,
                                          control: Self.reviewControl(kind.page))
        guard let task = model.writes.start(write) else { return nil }
        let ids = Set(rows.map(\.id))
        return Task { @MainActor in
            let removed = await task.value
            if removed, !ids.isDisjoint(with: self.view.ticked) { self.view = self.view.selecting(false) }
        }
    }

    /// The press's write, its control pending at once (`FrameWrites.start`): the row is busy before this returns, so a second
    /// press in the same main-actor turn finds it busy (D53).
    private func run(_ write: FrameWrite) -> Task<Void, Never>? {
        guard let task = model?.writes.start(write) else { return nil }
        return Task { @MainActor in _ = await task.value }
    }
}
