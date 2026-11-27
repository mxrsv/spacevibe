import Foundation
import Observation

/// What the Skills page keeps beside its Equip state (AR3: never in the store): the filter pill chosen. The rows, selection,
/// agent menu and sheet are the page's `EquipPageState`; this adds only the one choice the Equip page does not have.
@MainActor
@Observable
final class SkillsPageState {
    var pill: SkillsPill = .all
    /// RD44: the page opens with its first row selected. Only the `idle` shot turns it off, to draw the mock's nothing-selected
    /// state; whether that becomes the opening state is for the task that builds the idle panel (RS-T7).
    var opensOnFirstRow = true

    /// The panel's close control (RS-T6): nothing is selected. The first-row rule would select the first row again at once, so it
    /// rests until the person chooses a row.
    func close(_ state: EquipPageState) {
        opensOnFirstRow = false
        state.select(nil)
    }

    /// A row chosen by a click or a key: the first-row rule applies again (a filter that hides it selects the first).
    func choose(_ id: String?, in state: EquipPageState) {
        opensOnFirstRow = true
        state.select(id)
    }

    static func of(_ model: FrameModel) -> SkillsPageState {
        model.pageState(SkillsPageState.self, page: .skills) { SkillsPageState() }
    }
}

extension EquipPageState {
    /// The Skills page's ranked derivation now: the Equip rows and the store's Keep list.
    func ranked(now: Date = Date()) -> SkillsRankedModel {
        SkillsRankedModel.make(from: list(now: now), kept: store?.appliedFacts.findings.kept ?? [])
    }
}
