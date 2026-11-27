import SwiftUI

/// The Skills region of the redesign's frame (RS-T4, RS-T5): the stat tiles, the filter pills and the ranked list of
/// `SkillsRankedPage`, with the Equip state behind it for the rows, the selection and the inspector (`EquipInspector`, the sheet
/// and the writes, unchanged). Subagents stays on `EquipFrame`.
enum SkillsFrame {
    /// The `?` text: the page in the new words (SP-R16: agents, never CLIs).
    static let help = "Every skill, the agents that can read it and how many sessions used it, most used first. "
        + "Never ran means no session used it; Worth adding means a much-used skill some agent cannot read."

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
            primary: nil,
            body: AnyView(SkillsRankedPage(state: state, page: page)),
            inspector: AnyView(EquipInspector(state: state)),
            overlayActions: nil,
            dialog: state.sheet.map { _ in
                FrameDialog(id: "\(EquipKind.skills.page.rawValue).sheet", cancel: { state.cancelSheet() }) { EquipSheetDialog(state: state) }
            })
    }
}

extension EquipKind {
    static let skills = EquipKind(page: .skills, kind: .skill, noun: "Skill", folderWord: "skills")
}
