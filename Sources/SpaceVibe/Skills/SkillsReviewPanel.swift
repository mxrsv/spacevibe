import SwiftUI

/// The Skills panel in select mode (RS-T9; SP-R15, the mock's `skills-c-select` right half), whatever was selected before: the
/// title and how many skills are ticked, one row per ticked skill with the folders that go and the agents that read them, the
/// note that says what the removal does, and at the bottom "Remove N skills" and "Cancel". What each row and the note say is
/// `SkillsSelectModel`; Remove is `SkillsPageState.removeTicked`, which is the sheet's removal with every agent ticked: one
/// `loadout.removeMany`, one toast, one Undo. This review is the confirmation, so no per-agent sheet opens on top of it.
struct SkillsReviewPanel: View {
    let state: EquipPageState
    let page: SkillsPageState
    let ranked: SkillsRankedModel

    var body: some View {
        let model = SkillsSelectModel.make(ranked, ticked: state.view.ticked, registry: state.store?.snapshot.registry ?? [])
        VStack(alignment: .leading, spacing: 0) {
            header(model)
            PanelDivider()
            SpaceVibeScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(model.entries) { entry in
                        PanelReviewRow(name: entry.name,
                                       logos: entry.reach.map { AgentLogo(cli: $0.cli, isLit: $0.reach.isLit, help: $0.help) },
                                       fact: entry.fact, untickHelp: SkillsSelectModel.untickHelp) {
                            page.untick(entry.id, in: state)
                        }
                        PanelDivider()
                    }
                    if let note = model.note { PanelNoteBox(text: note) }
                }
            }
            PanelDivider()
            actions(model)
        }
    }

    private func header(_ model: SkillsSelectModel) -> some View {
        VStack(alignment: .leading, spacing: SpaceRole.step4) {
            Text(SkillsSelectModel.title)
                .typeRole(.pageTitle)
                .foregroundStyle(ColorRole.ink)
                .lineLimit(1)
                .frame(minHeight: SizeRole.controlSmall, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: model.subline)
                .typeRole(.quiet)
                .foregroundStyle(ColorRole.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SpaceRole.step16)
    }

    private func actions(_ model: SkillsSelectModel) -> some View {
        let busy = state.isPending(EquipControl.sheet(state.kind.page))
        return HStack(spacing: SpaceRole.step8) {
            Button { page.removeTicked(in: state) } label: { PushButtonLabel(model.removeTitle, icon: .trash, size: .small) }
                .buttonStyle(PushButtonStyle(.primary, size: .small, isLoading: busy))
                .focusEffectDisabled()
                .disabled(!model.canRemove)
                .help(model.canRemove ? "Remove the ticked skills from every agent that reads them" : model.subline)
            Button { page.stopSelecting(state) } label: { PushButtonLabel(SkillsSelectModel.cancel, size: .small) }
                .buttonStyle(PushButtonStyle(.control, size: .small))
                .focusEffectDisabled()
                .disabled(busy)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SpaceRole.step16)
        .padding(.vertical, SpaceRole.step12)
    }
}
