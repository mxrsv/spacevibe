import SwiftUI

/// The Skills region of the redesign's frame (RS-T4 to RS-T6): the stat tiles, the filter pills and the ranked list of
/// `SkillsRankedPage`, and the right panel `SkillPanel`, with the Equip state behind them for the rows, the selection, the sheet
/// and the writes. Subagents stays on `EquipFrame` and its `EquipInspector`.
enum SkillsFrame {
    /// The `?` text: the page in the new words (SP-R16: agents, never CLIs).
    static let help = "Every skill, the agents that can read it and how many sessions used it, most used first. "
        + "Never used means no session used it; Worth adding means a much-used skill some agent cannot read."

    @MainActor
    static func content(model: FrameModel) -> FramePageContent {
        let state = EquipPageState.of(model, kind: .skills)
        let page = SkillsPageState.of(model)
        let list = state.list()
        return FramePageContent(
            help: help,
            toolbarControls: list.phase == .empty ? nil : AnyView(SkillsToolbarControls(state: state)),
            // The mock draws no search on the empty page.
            searchItems: list.phase == .empty ? nil : EquipKind.skills.searchItems,
            // Select / Done (RS-T9): the fixed-width slot, so the search field never moves between the two.
            primary: list.phase == .normal ? AnyView(SkillsSelectButton(state: state, page: page)) : nil,
            body: AnyView(SkillsRankedPage(state: state, page: page)),
            inspector: AnyView(SkillPanel(state: state, page: page)),
            inspectorOwnsLayout: true,
            overlayActions: nil,
            dialog: state.sheet.map { _ in
                FrameDialog(id: "\(EquipKind.skills.page.rawValue).sheet", cancel: { state.cancelSheet() }) { EquipSheetDialog(state: state) }
            },
            escape: { page.escape(state) })
    }
}

extension EquipKind {
    static let skills = EquipKind(page: .skills, kind: .skill, noun: "Skill", folderWord: "skills")
}
