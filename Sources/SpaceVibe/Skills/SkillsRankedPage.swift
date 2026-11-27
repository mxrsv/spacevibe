import AppKit
import SwiftUI

/// The Skills page's content (RS-T4, RS-T5; SP-R1 to SP-R8; the mock's `skills-c`): the four stat tiles, the filter pills and the
/// ranked list in one card. The Equip state serves the rows, the selection, the agent menu and the inspector; the pill is the page's
/// own (`SkillsPageState`). The states around the list (first read, unreadable, nothing installed, scanning) are the Equip
/// page's, in the same words.
struct SkillsRankedPage: View {
    let state: EquipPageState
    let page: SkillsPageState
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let list = state.list()
        let ranked = state.ranked()
        let shown = shownRows(list: list, ranked: ranked)
        Group {
            switch list.phase {
            case .loading:
                banner { StatusBanner(.scanning(progress: nil), title: EquipListModel.loadingTitle) }
            case .failed(let message):
                banner { StatusBanner(.problem(.critical), title: "\(list.kind.plural) could not be read", detail: message) { tryAgain } }
            case .empty:
                PageEmptyState(icon: list.kind.page.icon, title: list.emptyTitle, text: list.emptyText) { EmptyView() }
            case .normal:
                normal(list: list, ranked: ranked, shown: shown)
            }
        }
        // ↑↓ select through the page's own `select`, as a click does.
        .frameListKeys(rows: shown.map(\.id), router: state.router ?? FrameRouter(), chrome: chrome) { page.choose($0, in: state) }
        // RS-T7: no first-row rule here (RD44 does not apply to Skills): the page opens with nothing selected, so the panel shows its
        // task lists. A selection stays while the list shows it; when the pill, the agent menu or the search hides it, it clears.
        .frameFirstRowSelection(page: list.kind.page, rows: shown.map(\.id).filter { $0 == state.router?.route.selection },
                                router: state.router ?? FrameRouter()) {
            state.select($0)
        }
        // Space ticks the row the arrows reached while select mode is on (RS-T9); outside it the key is left alone.
        .onKeyPress(.space) {
            guard page.isSelecting, let id = state.router?.route.selection else { return .ignored }
            page.tick(id, in: state)
            return .handled
        }
        .onDisappear {
            state.closeOverlays()
            page.stopSelecting(state)
        }
    }

    /// The rows the list draws: the pill's (or, with the hidden filter on, the skills missing somewhere), among those the agent menu
    /// and the search leave (`EquipListModel.visible`), in rank order.
    private func shownRows(list: EquipListModel, ranked: SkillsRankedModel) -> [SkillsRankedRow] {
        let visible = Set(list.visible.map(\.id))
        return (page.showsMissing ? ranked.rowsMissingSomewhere : ranked.rows(page.pill)).filter { visible.contains($0.id) }
    }

    private func banner<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SpaceRole.step12) { content() }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var tryAgain: some View {
        Button { Task { await state.store?.refresh(force: true) } } label: { PushButtonLabel("Try Again", icon: .arrowClockwise, size: .small) }
            .buttonStyle(PushButtonStyle(.control, size: .small))
            .focusEffectDisabled()
    }

    private func normal(list: EquipListModel, ranked: SkillsRankedModel, shown: [SkillsRankedRow]) -> some View {
        VStack(alignment: .leading, spacing: SpaceRole.step16) {
            if list.isScanning { StatusBanner(.scanning(progress: nil), title: EquipListModel.scanningTitle) }
            ForEach(list.unreadable) { cli in
                StatusBanner(.problem(.attention), title: "\(cli.name) folder could not be read",
                             detail: "\(rootName(cli, list)) could not be read, so every \(cli.name) figure is Unmeasurable here, not zero.") { tryAgain }
            }
            // Four tiles across while each has room for its label and a two-line note, else two rows of two (RS-T7, fix C).
            StatTileGrid {
                ForEach(ranked.tiles, id: \.label) { tile in
                    FrameStatTile(icon: tile.icon, label: tile.label, figure: tile.figure, unit: tile.unit, note: tile.note,
                                  emphasis: tile.emphasis)
                }
            }
            HStack(spacing: SpaceRole.step8) {
                // The hidden "missing somewhere" filter (RS-T7) chooses no pill; any pill turns it off.
                ForEach(SkillsPill.allCases, id: \.self) { pill in
                    FramePill(title: pill.title, count: ranked.figure(pill).map(NumberWording.count),
                              isChosen: page.pill == pill && !page.showsMissing) {
                        page.choosePill(pill)
                    }
                }
            }
            if list.isSearchMiss, let search = state.search {
                FrameSearchNoMatch(items: list.kind.searchItems, search: search)
            } else {
                card(list: list, ranked: ranked, shown: shown)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The CLI's folder as the user knows it (`~/.codex`), from the roots `loadout.rows` reports.
    private func rootName(_ cli: CoreRegistryCLI, _ list: EquipListModel) -> String {
        guard let root = list.roots[cli.id] else { return "The \(cli.name) folder" }
        return (root as NSString).abbreviatingWithTildeInPath
    }

    // MARK: The list card

    private func card(list: EquipListModel, ranked: SkillsRankedModel, shown: [SkillsRankedRow]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(heading(ranked)).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                Spacer(minLength: SpaceRole.step12)
                Text(SkillsRankedWording.column(windowDays: ranked.windowDays)).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
            }
            .lineLimit(1)
            .padding(.horizontal, SpaceRole.step20)
            .padding(.vertical, SpaceRole.step12)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            SpaceVibeScrollView {
                VStack(alignment: .leading, spacing: SpaceRole.step2) {
                    if shown.isEmpty {
                        Text(page.showsMissing ? SkillsRankedWording.noneMissing(agent: agentName(list))
                                : SkillsRankedWording.noMatch(pill: page.pill, agent: agentName(list)))
                            .typeRole(.quiet)
                            .foregroundStyle(ColorRole.ink3)
                            .padding(.horizontal, SpaceRole.step20)
                            .padding(.vertical, SpaceRole.step8)
                    }
                    ForEach(shown) { row in
                        rankedRow(row, top: ranked.top, list: list)
                    }
                }
                .padding(.horizontal, SpaceRole.step8)
                .padding(.bottom, SpaceRole.step8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .groupSurface()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(heading(ranked))
    }

    /// "All skills · most used first", or "Missing somewhere · 9" while the hidden filter is on.
    private func heading(_ ranked: SkillsRankedModel) -> String {
        page.showsMissing ? SkillsRankedWording.missingHeading(count: ranked.counts.missingSomewhere) : SkillsRankedWording.heading
    }

    private func agentName(_ list: EquipListModel) -> String? {
        list.view.cli.flatMap { id in list.clis.first { $0.id == id }?.name }
    }

    private func rankedRow(_ row: SkillsRankedRow, top: Int, list: EquipListModel) -> some View {
        let selecting = page.isSelecting
        let tick = SkillsSelectModel.tick(row)
        let isTicked = selecting && tick.canTick && state.view.ticked.contains(row.id)
        // In select mode a row is ticked, never "open in the panel": the ring (open in the panel) is off, and the raised fill
        // alone says ticked.
        let isSelected = !selecting && state.router?.route.selection == row.id
        let actions = EquipFrame.actions(for: row.item, list: list, state: state)
        let check = selecting
            ? ItemRowCheck(value: isTicked ? .on : .off, label: "Select \(row.name)",
                                                  toggle: { page.tick(row.id, in: state) }, isEnabled: tick.canTick, help: tick.help)
            : nil
        return ItemRow(label: row.spoken, height: .ranked, isSelected: isSelected || isTicked,
                       isKeyboardFocused: chrome.keyboardRow == row.id, check: check, select: {
            if selecting {
                page.tick(row.id, in: state)
            } else {
                page.choose(row.id, in: state)
                chrome.pointerSelected()
                chrome.openInspector()
            }
        }) {
            HStack(spacing: SpaceRole.step12) {
                RankTile(row.rank, isSelected: isSelected || isTicked)
                name(row)
                    .frame(maxWidth: .infinity, alignment: .leading)
                AgentLogoStrip(logos: row.reach.map { AgentLogo(cli: $0.cli, isLit: $0.reach.isLit, help: $0.help) })
                RankedSessionsCell(Self.sessions(row, top: top))
            }
        }
        .selectionStyle(isTicked ? .raised : .ring)
        .frameRowActions(selecting ? [] : actions)
        .frameSelectedRowActions(isSelected ? actions : nil)
    }

    /// The name, dimmed on a skill that has no rank, then the lock of a plugin's skill, the folder of a project's and the clock of a new one.
    private func name(_ row: SkillsRankedRow) -> some View {
        HStack(spacing: SpaceRole.step6) {
            MiddleTruncatedText(row.name)
                .typeRole(.bodyText)
                .foregroundStyle(row.rank == nil ? ColorRole.ink3 : ColorRole.ink)
                .help(row.name)
            if row.isLocked {
                FrameGlyph(.lockSimple, side: SizeRole.icon12, ink: ColorRole.ink3, label: Self.lockHelp)
                    .help(Self.lockHelp)
            }
            if row.isProject {
                // A project's skill and a user skill can share a name: the folder glyph, and the project's name on hover.
                let help = SkillsRankedRow.projectHelp(row.projectName)
                FrameGlyph(.folderSimple, side: SizeRole.icon12, ink: ColorRole.ink3, label: help)
                    .help(help)
            }
            if row.isRecentlyAdded {
                FrameGlyph(.clock, side: SizeRole.icon12, ink: ColorRole.ink3, label: Self.clockHelp)
                    .help(Self.clockHelp)
            }
        }
    }

    static let lockHelp = "Owned by a plugin: SpaceVibe does not change it"
    static let clockHelp = "Added recently: too new to judge"

    /// The cell's value: a meter against the busiest skill, bright for the medals.
    static func sessions(_ row: SkillsRankedRow, top: Int) -> RankedSessionsCell.Value {
        switch row.sessions {
        case .count(let n): .count(n, share: RankedSessionsCell.share(total: n, top: top), bright: (row.rank.map(RankTile.isMedal)) ?? false)
        case .zero: .zero
        case .unknown: .unknown
        case .pending: .pending
        }
    }
}

/// The Select / Done button in the toolbar's fixed-width slot (RS-T9; the mock's `skills-c-select` top right): "Select" turns select
/// mode on, "Done" turns it off and clears the ticks. The slot holds one width, so the search field beside it does not move.
struct SkillsSelectButton: View {
    let state: EquipPageState
    let page: SkillsPageState

    var body: some View {
        let selecting = page.isSelecting
        Button { page.toggleSelecting(state) } label: {
            PushButtonLabel(selecting ? SkillsSelectModel.doneButton : SkillsSelectModel.selectButton,
                            icon: selecting ? .check : .checkCircle)
        }
        .buttonStyle(PushButtonStyle(.control, isActive: selecting))
        .focusEffectDisabled()
        .help(selecting ? "Leave select mode (Esc)" : "Choose several skills to remove")
        .accessibilityValue(selecting ? "On" : "Off")
    }
}

/// The Skills toolbar's own control: the agent menu (SP-R1; the Equip toolbar's `All / Never ran` is gone, the pills filter, and
/// removing several is Select, `SkillsSelectButton`).
struct SkillsToolbarControls: View {
    let state: EquipPageState

    var body: some View {
        @Bindable var state = state
        let list = state.list()
        let options = list.clis.map { CLIMenuEntries.Option(cli: CLIIdentity(id: $0.id, name: $0.name), isSupported: $0.supports.supports(list.kind.kind)) }
        let chosen = options.first { $0.cli.id == state.view.cli }?.cli
        MenuTrigger(title: CLIMenuEntries.scopeTitle(options, scope: state.view.cli, allTitle: CLIMenuEntries.allAgentsTitle),
                    lead: chosen.map { .cli($0) } ?? .none, isOpen: state.isCLIMenuOpen, label: "Agents shown") {
            state.isCLIMenuOpen.toggle()
        }
        .help("Choose the agents this list covers")
        .popover(isPresented: $state.isCLIMenuOpen, arrowEdge: .bottom) {
            MenuPanel(heading: CLIMenuEntries.scopeHeading,
                      entries: CLIMenuEntries.scope(options, scope: state.view.cli, allTitle: CLIMenuEntries.allAgentsTitle),
                      pick: { id in state.scope(id == CLIMenuEntries.allID ? nil : id) },
                      close: { state.isCLIMenuOpen = false })
        }
    }
}
