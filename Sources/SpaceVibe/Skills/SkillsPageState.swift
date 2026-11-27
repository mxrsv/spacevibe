import Foundation
import Observation

/// What the Skills page keeps beside its Equip state (AR3: never in the store): the filter pill chosen and the hidden "missing
/// somewhere" filter. The rows, selection, agent menu and sheet are the page's `EquipPageState`; this adds only the choices the
/// Equip page does not have.
///
/// The page opens with nothing selected (RS-T7, SP-R9): the right panel then holds the two task lists. There is no first-row
/// rule on Skills; a selection that a pill, the agent menu or the search hides is cleared, so the panel returns to the lists.
@MainActor
@Observable
final class SkillsPageState {
    var pill: SkillsPill = .all
    /// The fifth, hidden filter (RS-T7): the list shows exactly the skills some shown agent cannot read, whatever their sessions.
    /// The "See all N skills that are missing somewhere" link turns it on, and choosing any pill turns it off (`choosePill`).
    private(set) var showsMissing = false

    /// Select mode (RS-T9, SP-R15): rows show checkboxes, a click ticks instead of selecting, and the right panel is the removal
    /// review. The ticks are the Equip view state's (`EquipViewState.ticked`), the same ones Subagents uses for its removal; the
    /// write is the same `loadout.removeMany` (`EquipPageState.removeEverywhere`). Changing the agent menu clears the ticks, as it
    /// does there; a pill or the search does not, and the review lists every ticked skill whatever the list shows.
    private(set) var isSelecting = false
    /// Which select session this is: raised each time select mode is entered, so a write started in one session can tell, when it
    /// finishes, that select mode was left and entered again since (and leaves the new session's ticks alone).
    private(set) var session = 0

    /// The toolbar's Select / Done.
    func toggleSelecting(_ state: EquipPageState) {
        if isSelecting {
            stopSelecting(state)
        } else {
            session += 1
            isSelecting = true
        }
    }

    /// Done, Cancel, Esc or a finished removal: select mode ends and the ticks go.
    func stopSelecting(_ state: EquipPageState) {
        isSelecting = false
        state.view = EquipViewState(filter: state.view.filter, cli: state.view.cli)
    }

    /// Esc: leaves select mode. False when the page is not in it, so the frame's own Esc goes on.
    func escape(_ state: EquipPageState) -> Bool {
        guard isSelecting else { return false }
        stopSelecting(state)
        return true
    }

    /// A click on a row, or Space on the row the arrows reached, in select mode: ticks it or takes the tick off. A row that
    /// cannot be ticked does nothing.
    func tick(_ id: String, in state: EquipPageState) {
        guard isSelecting, let row = state.ranked().rows.first(where: { $0.id == id }), SkillsSelectModel.tick(row).canTick else { return }
        state.toggle(id)
    }

    /// The review's "take out of the selection".
    func untick(_ id: String, in state: EquipPageState) {
        guard state.view.ticked.contains(id) else { return }
        state.toggle(id)
    }

    /// The review's Remove: every ticked skill, in every agent that has it, as one write with one Undo. When it was done, select
    /// mode ends and the page shows its task lists again; when the core refused (its toast says so), the ticks stay for another try.
    /// Nothing starts while a write on one of the ticked skills runs. A write that finishes after select mode was left and entered
    /// again changes nothing of the new session.
    @discardableResult
    func removeTicked(in state: EquipPageState) -> Task<Void, Never>? {
        guard isSelecting else { return nil }
        let review = state.review(state.ranked())
        guard review.canRemove, let task = state.removeEverywhere(review.ids) else { return nil }
        let started = session
        return Task { @MainActor in
            guard await task.value, isSelecting, session == started else { return }
            stopSelecting(state)
            state.select(nil)
        }
    }

    /// A pill chosen: it replaces the hidden filter.
    func choosePill(_ pill: SkillsPill) {
        self.pill = pill
        showsMissing = false
    }

    /// The task list's link: the list shows the skills that are missing somewhere, and no pill is chosen.
    func showMissing() { showsMissing = true }

    /// The panel's close control: nothing is selected and the panel shows the task lists again.
    func close(_ state: EquipPageState) { state.select(nil) }

    /// A row chosen by a click or a key in the list.
    func choose(_ id: String?, in state: EquipPageState) { state.select(id) }

    /// A row chosen in the panel's task lists, which list skills whatever the pill, the agent menu or the search say: whatever
    /// hides the row is reset first, or the page would clear the selection at once.
    func reveal(_ id: String, in state: EquipPageState) {
        let ranked = state.ranked()
        let visible = Set(state.list().visible.map(\.id))
        if !visible.contains(id) {
            state.scope(nil)
            state.search?.clear()
        }
        let inPill = (showsMissing ? ranked.rowsMissingSomewhere : ranked.rows(pill)).contains { $0.id == id }
        if !inPill { choosePill(.all) }
        state.select(id)
    }

    static func of(_ model: FrameModel) -> SkillsPageState {
        model.pageState(SkillsPageState.self, page: .skills) { SkillsPageState() }
    }
}

extension EquipPageState {
    /// The select-mode review now: the ticked skills, with those that have a write running that this review did not start.
    func review(_ ranked: SkillsRankedModel) -> SkillsSelectModel {
        let ownWrite = isPending(EquipControl.sheet(kind.page))
        let busy = ownWrite ? [] : Set(ranked.rows.filter { view.ticked.contains($0.id) && isRowBusy($0.item) }.map(\.id))
        return SkillsSelectModel.make(ranked, ticked: view.ticked, registry: store?.snapshot.registry ?? [], busy: busy)
    }

    /// The Skills page's ranked derivation now: the Equip rows, the store's Keep list and the log window of the last usage scan.
    func ranked(now: Date = Date()) -> SkillsRankedModel {
        SkillsRankedModel.make(from: list(now: now), kept: store?.appliedFacts.findings.kept ?? [],
                               windows: store?.snapshot.usageWindows, now: now)
    }
}
