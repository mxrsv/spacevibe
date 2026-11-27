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
    /// The Skills page's ranked derivation now: the Equip rows, the store's Keep list and the log window of the last usage scan.
    func ranked(now: Date = Date()) -> SkillsRankedModel {
        SkillsRankedModel.make(from: list(now: now), kept: store?.appliedFacts.findings.kept ?? [],
                               windows: store?.snapshot.usageWindows, now: now)
    }
}
