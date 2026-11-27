import SwiftUI

/// The Skills panel with nothing selected (RS-T7; SP-R9, the mock's `skills-c-idle` right half): two task lists in one continuous
/// surface split by hairlines, "Never ran" and "Worth adding", then the link to every skill missing somewhere. What each list
/// holds and which buttons a row gets is `SkillsIdleModel`; this view draws it.
///
/// Every button is a write the selected-skill panel already has: Keep is `findings.keep` (`EquipPageState.keep`), Remove opens the
/// per-agent sheet (`openSheet(.remove…)`), and "Add to" copies through `EquipPageState.add` (the per-agent Add's `press`, or one
/// `loadout.copyTo` for several agents). A click on a name selects the skill (`SkillsPageState.reveal`), and the detail panel's
/// close control brings these lists back.
struct SkillsIdlePanel: View {
    let state: EquipPageState
    let page: SkillsPageState
    let ranked: SkillsRankedModel

    var body: some View {
        let model = SkillsIdleModel.make(ranked, kept: state.store?.appliedFacts.findings.kept ?? [], now: Date())
        SpaceVibeScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PanelSectionHead(title: SkillsIdleModel.neverRanTitle, trailing: model.neverRanCount)
                if let line = model.neverRanLine {
                    PanelQuietLine(text: line)
                }
                ForEach(model.neverRan) { entry in neverRanRow(entry) }
                PanelDivider().padding(.top, SpaceRole.step8)
                PanelSectionHead(title: SkillsIdleModel.worthTitle, trailing: model.worthCount)
                if let line = model.worthLine {
                    PanelQuietLine(text: line)
                }
                ForEach(model.worth) { entry in worthRow(entry) }
                if let seeAll = model.seeAll {
                    PanelLinkRow(title: seeAll) { page.showMissing() }
                }
            }
            .padding(.bottom, SpaceRole.step8)
        }
    }

    // MARK: Never ran

    private func neverRanRow(_ entry: SkillsIdleModel.NeverRan) -> some View {
        PanelTaskRow(name: entry.name, logos: entry.agents, note: entry.added, spoken: entry.spoken, choose: { page.reveal(entry.id, in: state) }) {
            switch entry.decision {
            case .decide:
                HStack(spacing: SpaceRole.step6) {
                    Button { state.keep(entry.row.item) } label: { PushButtonLabel(SkillPanelWording.keep, size: .small) }
                        .buttonStyle(PushButtonStyle(.control, size: .small, isLoading: state.isPending("keep:\(entry.id)")))
                        .focusEffectDisabled()
                        .disabled(entry.row.item.isPending)
                        .help("Keep it: stop suggesting its removal")
                    Button { state.openSheet(.remove, rows: [entry.id]) } label: { PushButtonLabel(SkillPanelWording.remove, size: .small) }
                        .buttonStyle(PushButtonStyle(.control, size: .small, isLoading: state.isPending(EquipControl.sheet(state.kind.page))))
                        .focusEffectDisabled()
                        .disabled(entry.row.item.isPending || entry.removeBlock != nil)
                        .help(entry.removeBlock ?? "Choose the agents to remove it from")
                }
            case .tooNew:
                PanelStatusMark(text: SkillsIdleModel.Decision.tooNew.mark ?? "", icon: .clock, help: entry.decision.help)
            case .readOnly:
                PanelStatusMark(text: entry.decision.mark ?? "", icon: .lockSimple, help: entry.decision.help)
            case .kept:
                PanelStatusMark(text: SkillsIdleModel.Decision.kept.mark ?? "", help: entry.decision.help)
            }
        }
    }

    // MARK: Worth adding

    private func worthRow(_ entry: SkillsIdleModel.Worth) -> some View {
        PanelTaskRow(name: entry.name, logos: entry.agents, note: entry.sessions, spoken: entry.spoken, choose: { page.reveal(entry.id, in: state) }) {
            if let title = entry.buttonTitle {
                SkillsAddButton(entry: entry, title: title, isBusy: !state.pendingToggles(entry.row.item).isEmpty) { clis in
                    state.add(entry.row.item, to: clis)
                }
            }
        }
    }
}

/// The small "Add to" button of a worth-adding row: with one agent that cannot read the skill it names it ("Add to Codex") and adds
/// at once; with more it opens a menu of those agents and "All k agents".
private struct SkillsAddButton: View {
    let entry: SkillsIdleModel.Worth
    let title: String
    let isBusy: Bool
    let add: ([String]) -> Void

    @State private var isOpen = false

    var body: some View {
        Button {
            if entry.hasMenu { isOpen.toggle() } else { add(entry.targets.map(\.id)) }
        } label: {
            HStack(spacing: SpaceRole.step6) {
                if isBusy { PendingMark() } else { SpaceVibeIcon(frame: .plus, size: .small) }
                Text(title)
                if entry.hasMenu { FrameGlyph(.caretDown, side: SizeRole.icon12, ink: ColorRole.controlQuietInk) }
            }
        }
        .buttonStyle(PushButtonStyle(.control, size: .small, isActive: isOpen))
        .focusEffectDisabled()
        .disabled(isBusy)
        .help(entry.hasMenu ? "Choose the agents to add it to" : title)
        .accessibilityLabel(entry.hasMenu ? "Add \(entry.name) to an agent" : "\(title): \(entry.name)")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            MenuPanel(entries: entry.menu,
                      pick: { id in
                          isOpen = false
                          add(entry.targets(forPick: id).map(\.id))
                      },
                      close: { isOpen = false })
        }
    }
}
