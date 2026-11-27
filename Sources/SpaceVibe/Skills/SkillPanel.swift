import SwiftUI

/// The right panel of the Skills page (RS-T6; SP-R3, SP-R10 to SP-R14, the mock's `skills-c`, `skills-c-unused` and
/// `skills-c-add` right half): for a selected skill one continuous surface in sections split by hairlines: the title row with
/// the kind icon, the name, its rank and a close control, the state words, the description, the key figures, one row per agent
/// and, pinned to the bottom, the buttons. Nothing selected: the two task lists of `SkillsIdlePanel` (RS-T7).
///
/// What each button writes is the app's existing write path, never a new one: an agent's Add and trash press the same toggle as
/// the tile grid (`EquipPageState.press`: `loadout.copyTo`, `removeFrom`, `removeMany`, the shared-file confirmation, the
/// toast, Undo); `Remove` and `Remove…` open the per-agent sheet; `Keep` is `findings.keep` (`EquipPageState.keep`). What the
/// panel offers and says is `SkillPanelModel`.
struct SkillPanel: View {
    let state: EquipPageState
    let page: SkillsPageState

    var body: some View {
        let selection = state.router?.route.selection
        let ranked = state.ranked()
        if page.isSelecting {
            // Select mode (RS-T9): the removal review, whatever was selected before.
            SkillsReviewPanel(state: state, page: page, ranked: ranked)
        } else if let row = ranked.rows.first(where: { $0.id == selection }) {
            SkillPanelBody(row: row,
                           model: SkillPanelModel.make(row, kept: state.store?.appliedFacts.findings.kept ?? [], now: Date(),
                                                       windowDays: ranked.windowDays),
                           state: state, page: page)
        } else {
            SkillsIdlePanel(state: state, page: page, ranked: ranked)
        }
    }
}

private struct SkillPanelBody: View {
    let row: SkillsRankedRow
    let model: SkillPanelModel
    let state: EquipPageState
    let page: SkillsPageState
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpaceVibeScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    PanelDivider()
                    if let description = model.description {
                        self.description(description)
                        PanelDivider()
                    }
                    PanelFigureRow(figures: model.figures.map { ($0.label, $0.value, $0.unit) })
                        .padding(SpaceRole.step16)
                    PanelDivider()
                    agents
                }
            }
            PanelDivider()
            actions
        }
    }

    // MARK: Title

    private var header: some View {
        VStack(alignment: .leading, spacing: SpaceRole.step4) {
            HStack(alignment: .top, spacing: SpaceRole.step8) {
                FrameGlyph(state.kind.page.icon, side: SizeRole.icon20, ink: state.kind.page.categoryTone)
                    .frame(minHeight: SizeRole.controlSmall)
                Text(verbatim: model.name)
                    .typeRole(.pageTitle)
                    .foregroundStyle(ColorRole.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: SizeRole.controlSmall, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if let rank = model.rank {
                    RankTile(rank).frame(minHeight: SizeRole.controlSmall)
                }
                Button {
                    chrome.closeOverlays()
                    page.close(state)
                } label: {
                    SpaceVibeIcon(frame: .x, size: .control)
                }
                .buttonStyle(PushButtonStyle(.quiet, size: .small))
                .focusEffectDisabled()
                .help(SkillPanelWording.close)
                .accessibilityLabel(SkillPanelWording.close)
            }
            Text(verbatim: model.subline)
                .typeRole(.quiet)
                .foregroundStyle(ColorRole.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SpaceRole.step16)
    }

    // MARK: Description

    private func description(_ text: String) -> some View {
        let long = EquipInspectorFacts.isLong(text)
        return VStack(alignment: .leading, spacing: SpaceRole.step4) {
            Text(verbatim: text)
                .typeRole(.bodyText)
                .foregroundStyle(ColorRole.ink2)
                .lineLimit(long && !state.isDescriptionExpanded ? EquipInspectorFacts.clampedLines : nil)
                .fixedSize(horizontal: false, vertical: true)
            if long {
                Button(state.isDescriptionExpanded ? "Less" : "More") { state.isDescriptionExpanded.toggle() }
                    .buttonStyle(PushButtonStyle(.link, size: .small))
                    .focusEffectDisabled()
            }
        }
        .padding(SpaceRole.step16)
    }

    // MARK: Agents

    private var agents: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: SpaceRole.step8) {
                Text(SkillPanelWording.agentColumn)
                Spacer(minLength: SpaceRole.step8)
                Text(SkillPanelWording.sessionsColumn).padding(.trailing, BlockRole.panelHeadInset)
            }
            .typeRole(.quiet)
            .foregroundStyle(ColorRole.ink3)
            .lineLimit(1)
            .padding(.vertical, SpaceRole.step8)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            ForEach(model.agents) { agent in
                PanelDivider()
                agentRow(agent)
            }
        }
        .padding(.horizontal, SpaceRole.step16)
        .padding(.bottom, SpaceRole.step8)
    }

    private func agentRow(_ agent: SkillPanelModel.Agent) -> some View {
        PanelAgentRow(cli: agent.cli, source: agent.source.text, tone: agent.source.tone, sourceIsPath: agent.source.isPath,
                      measure: agent.measure, action: agent.action,
                      isBusy: state.pendingToggles(row.item).contains(agent.id)) {
            press(agent)
        }
        .popover(isPresented: isAsking(agent.id), arrowEdge: .bottom) { confirmation }
    }

    /// The same press as the agent's tile: copy, remove, or the shared-file confirmation first.
    private func press(_ agent: SkillPanelModel.Agent) {
        guard let toggle = row.item.toggles.first(where: { $0.cli.id == agent.id }) else { return }
        state.press(toggle, on: row.item, from: .tile)
    }

    /// The shared-file confirmation of a trash pressed on a file other agents read too, anchored under that agent's row.
    private var prompt: EquipPageState.SharedPrompt? {
        guard let prompt = state.shared, prompt.anchor == .tile, prompt.removal.rowID == row.id else { return nil }
        return prompt
    }

    private func isAsking(_ cli: String) -> Binding<Bool> {
        Binding(get: { prompt?.removal.cli == cli }, set: { if !$0, prompt != nil { state.shared = nil } })
    }

    @ViewBuilder
    private var confirmation: some View {
        if let prompt {
            SharedFileConfirmation(wording: prompt.removal.wording.saying("agent"), cancel: { state.shared = nil },
                                   removeForAll: { state.confirmShared(copyFirst: false) },
                                   copyThenRemove: prompt.removal.savable.isEmpty ? nil : { state.confirmShared(copyFirst: true) })
        }
    }

    // MARK: Buttons

    private var actions: some View {
        HStack(spacing: SpaceRole.step8) {
            ForEach(model.leading, id: \.self) { leadingButton($0) }
            Spacer(minLength: SpaceRole.step8)
            HStack(spacing: SpaceRole.step6) {
                ForEach(model.trailing, id: \.self) { iconButton($0) }
            }
        }
        .padding(.horizontal, SpaceRole.step16)
        .padding(.vertical, SpaceRole.step12)
    }

    @ViewBuilder
    private func leadingButton(_ kind: SkillPanelModel.Leading) -> some View {
        switch kind {
        case .remove(let isFilled):
            Button { state.openSheet(.remove, rows: [row.id]) } label: {
                PushButtonLabel(SkillPanelWording.remove, icon: .trash, size: .small)
            }
            .buttonStyle(PushButtonStyle(isFilled ? .primary : .control, size: .small,
                                         isLoading: state.isPending(EquipControl.sheet(state.kind.page))))
            .focusEffectDisabled()
            .disabled(row.item.isPending || model.removeBlock != nil)
            .help(model.removeBlock ?? "Choose the agents to remove it from")
        case .keep:
            Button { state.keep(row.item) } label: {
                PushButtonLabel(SkillPanelWording.keep, icon: .pushPin, size: .small)
            }
            .buttonStyle(PushButtonStyle(.control, size: .small, isLoading: state.isPending("keep:\(row.id)")))
            .focusEffectDisabled()
            .disabled(row.item.isPending)
            .help("Keep it: stop suggesting its removal")
        }
    }

    @ViewBuilder
    private func iconButton(_ kind: SkillPanelModel.Trailing) -> some View {
        switch kind {
        case .openFile:
            iconButton(.fileText, help: SkillPanelWording.openFile) {
                if let file = model.file { SkillFileOpening.perform(file: file) }
            }
        case .showInFinder:
            iconButton(.folderOpen, help: SkillPanelWording.showInFinder) {
                if let folder = model.folder { SkillFileOpening.reveal(folder: folder) }
            }
        case .remove:
            iconButton(.trash, help: model.removeBlock ?? SkillPanelWording.removeIcon, isDisabled: row.item.isPending || model.removeBlock != nil,
                       isLoading: state.isPending(EquipControl.sheet(state.kind.page))) {
                state.openSheet(.remove, rows: [row.id])
            }
        }
    }

    private func iconButton(_ icon: FrameIcon, help: String, isDisabled: Bool = false, isLoading: Bool = false,
                            perform: @escaping () -> Void) -> some View {
        Button(action: perform) { SpaceVibeIcon(frame: icon, size: .control) }
            .buttonStyle(PushButtonStyle(.icon, size: .small, isLoading: isLoading))
            .focusEffectDisabled()
            .disabled(isDisabled)
            .help(help)
            .accessibilityLabel(help)
    }
}
