import SwiftUI

/// The Inbox hero row (`heroRow(hero, [job tiles])`, mock S62 to S64, S84, D45): the hero "Need you" with every open finding,
/// then Clean up, Control and Watch, which are the list's filters. The hero has no selected look; the job tile that filters
/// wears the active look. Clear: the hero alone (mock `inbox-clear`). Pending blocks while the first read counts.
struct InboxHeroRow: View {
    let page: InboxPage
    let state: InboxPageState
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let short = chrome.windowHeight > 0 && chrome.windowHeight < FrameRole.compactBelowHeight
        let compact = chrome.windowWidth < FrameRole.compactBelowWidth
        HeroTileRow(form: .at(windowWidth: chrome.windowWidth)) {
            HeroFigureTile(value: page.hero.value, label: page.hero.label, unit: page.hero.unit, sub: page.hero.sub, short: short)
        } first: {
            tile(0, compact: compact, short: short)
        } second: {
            tile(1, compact: compact, short: short)
        } third: {
            tile(2, compact: compact, short: short)
        }
    }

    @ViewBuilder
    private func tile(_ index: Int, compact: Bool, short: Bool) -> some View {
        if !page.isClear, page.tiles.indices.contains(index) {
            let tile = page.tiles[index]
            let isOn = page.only == tile.job
            StatFigureTile(icon: tile.icon, label: tile.job.title, value: tile.value, unit: tile.unit, sub: tile.sub,
                           compactSides: compact, hidesSub: short,
                           filter: tile.value == nil ? nil : TileFilter(
                               isOn: isOn,
                               help: isOn ? "Showing \(tile.job.title) only. Select again to show all" : "Show \(tile.job.title) only",
                               action: { state.filter(tile.job) }))
        }
    }
}

/// The Inbox list column (`section.card.all-card`, mock S53 to S62, S104): the card head "Needs you · by job" (or "Control
/// only · 4 of 12") with the agent dropdown, then the groups by job, each led by its severity glyph, title, count and
/// `Select N Suggested`, then the finding rows; the kept foot "N kept · Show" under them. By state: skeleton rows and the
/// reading foot while the first read counts, the failed card alone, the band over the list for an unreadable folder, one quiet
/// sentence and the kept foot when nothing needs the owner (S59). The shared-file confirmation is the page's dialog.
struct InboxListCard: View {
    let page: InboxPage
    let selection: String?
    let state: InboxPageState
    let actions: InboxActions
    let now: Date

    @Environment(FrameChrome.self) private var chrome
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        let actions = actions.using(toasts)
        content(actions)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .frameListKeys(rows: page.order, router: actions.model.router, chrome: chrome) { actions.select($0) }
            // RD44: the first shown row is selected on opening and whenever the filter, the search, Keep or a removal hides the
            // selected one; after the panel's × nothing is selected until a row is picked.
            .frameFirstRowSelection(page: .inbox, rows: state.isPanelClosed ? [] : page.order, router: actions.model.router) {
                actions.select($0)
            }
            .onKeyPress(.space) { actions.toggleTick(actions.model.router.route.selection) ? .handled : .ignored }
    }

    @ViewBuilder
    private func content(_ actions: InboxActions) -> some View {
        switch page.banner {
        case .failed(let sentence):
            ReadFailedCard(title: "Inbox could not be read", reason: sentence) {
                CommandButton("Try Again", icon: .arrowClockwise, tone: .primary) { actions.tryAgain() }
            }
        case .scanning:
            ListCard(page.listTitle) {
                ForEach(0..<PendingRole.skeletonNameWidths.count, id: \.self) { index in
                    ListRowSurface("Reading", hairlineAbove: index > 0, action: {}) {
                        RankedSkeletonColumns(index: index, agents: actions.world.clis.count)
                    }
                    .allowsHitTesting(false)
                }
            } foot: {
                ReadingFoot(step: "your agent folders")
            }
        default:
            if page.isClear {
                clearCard(actions)
            } else {
                rowsCard(actions)
            }
        }
    }

    /// Nothing needs the owner (mock S59, `inbox-clear`): one quiet sentence and the kept foot, the card as tall as they are.
    private func clearCard(_ actions: InboxActions) -> some View {
        ListCard("") {
            Text("Nothing needs you right now.")
                .typeRole(.pageText)
                .foregroundStyle(ColorRole.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, SpaceRole.step8)
                .padding(.top, SpaceRole.step6)
                .padding(.bottom, SpaceRole.step20)
        } banner: {
            banner(actions)
        } foot: {
            keptFoot(actions)
        }
        .hugsRows()
    }

    private func rowsCard(_ actions: InboxActions) -> some View {
        ListCard(page.listTitle) {
            if page.isSearchMiss {
                FrameSearchNoMatch(items: InboxPage.searchItems, search: actions.model.search)
            } else if page.groups.isEmpty {
                Text("No findings for this agent.")
                    .typeRole(.bodyText)
                    .foregroundStyle(ColorRole.ink3)
                    .frame(maxWidth: .infinity, minHeight: SizeRole.listRow, alignment: .leading)
                    .padding(.horizontal, SpaceRole.step8)
            }
            ForEach(Array(page.groups.enumerated()), id: \.element.id) { index, group in
                ListGroupHead(group.title, count: NumberWording.count(group.rows.count), isFirst: index == 0) {
                    FindingSeverityGlyph(mark: group.mark)
                } trail: {
                    if !group.suggested.isEmpty { pick(group.suggested) }
                }
                ForEach(Array(group.rows.enumerated()), id: \.element.id) { rowIndex, row in
                    rowView(row, hairline: hairline(group.rows, at: rowIndex), actions: actions)
                }
            }
        } banner: {
            banner(actions)
        } foot: {
            keptFoot(actions)
        }
        .headControl { InboxAgentPicker(state: state, world: actions.world) }
    }

    @ViewBuilder
    private func banner(_ actions: InboxActions) -> some View {
        if case .unreadable = page.banner, let detail = page.banner?.detail {
            StaleBanner(detail) {
                CommandButton("Try Again", icon: .arrowClockwise) { actions.tryAgain() }
            }
        }
    }

    @ViewBuilder
    private func keptFoot(_ actions: InboxActions) -> some View {
        if !page.kept.isEmpty {
            KeptFoot(count: page.kept.count, isOpen: page.showsKept, toggle: { state.showsKept.toggle() }) {
                ForEach(Array(page.kept.enumerated()), id: \.element.id) { index, row in
                    let pending = actions.isPending(.stopKeeping, row)
                    rowSurface(row, hairline: index > 0 && !isLit(page.kept[index - 1].id) && !isLit(row.id), actions: actions) {
                        FindingRowColumns(icon: row.kind.icon, kindWord: row.kind.word, name: row.title, isMono: row.isMono, isQuiet: true,
                                          strip: Self.strip(row)) {
                            CommandButton("Stop keeping", isLoading: pending) { actions.perform(.stopKeeping, on: row) }
                                .disabled(pending)
                        }
                    }
                }
            }
        }
    }

    /// A row draws its hairline above unless it is the first of its group, or it or the row above is lit.
    private func hairline(_ rows: [InboxRowModel], at index: Int) -> Bool {
        RowHairline.above(isFirst: index == 0, isLit: isLit(rows[index].id), previousIsLit: index > 0 && isLit(rows[index - 1].id))
    }

    private func isLit(_ id: String) -> Bool { selection == id || page.ticked.contains(id) }

    private func rowView(_ row: InboxRowModel, hairline: Bool, actions: InboxActions) -> some View {
        rowSurface(row, hairline: hairline, actions: actions) {
            FindingRowColumns(icon: row.kind.icon, kindWord: row.kind.word, name: row.title, isMono: row.isMono, strip: Self.strip(row)) {
                FindingFact(row.fact)
            }
        }
    }

    /// One row on the shared surface: selected, ticked (removable rows show their checkbox while any row is ticked, after
    /// `Select N Suggested` or Space), the row's actions in its context menu and the Item menu.
    private func rowSurface<Columns: View>(_ row: InboxRowModel, hairline: Bool, actions: InboxActions,
                                           @ViewBuilder columns: () -> Columns) -> some View {
        let isTicked = page.ticked.contains(row.id)
        let isSelected = selection == row.id
        let list = actions.rowActions(row)
        let tick = row.isRemovable && !page.ticked.isEmpty
            ? ListRowSurface<Columns>.Tick(isChecked: isTicked) { state.toggleTick(row.id) } : nil
        return ListRowSurface("\(row.kind.word) · \(row.title) · \(row.evidence)",
                              selection: isSelected ? .selected : isTicked ? .ticked : .none, hairlineAbove: hairline, tick: tick,
                              action: {
                                  actions.select(row.id)
                                  chrome.pointerSelected()
                                  chrome.openInspector()
                              }, content: columns)
            .frameRowActions(list)
            .frameSelectedRowActions(isSelected ? list : nil)
    }

    /// `Select N Suggested`, or `Clear Selection` once every suggested row is ticked (the mock's `selsug`).
    @ViewBuilder
    private func pick(_ ids: [String]) -> some View {
        if ids.allSatisfy(page.ticked.contains) {
            CommandButton("Clear selection") { state.pickSuggested(ids) }
        } else {
            CommandButton("Select \(NumberWording.count(ids.count)) suggested") { state.pickSuggested(ids) }
        }
    }

    /// The row's agent tiles (mock S53, S60): who has it, or the agent a Balance finding says cannot read it, dimmed.
    static func strip(_ row: InboxRowModel) -> [AgentLogoStrip.Entry] {
        row.agents.map { agent in
            AgentLogoStrip.Entry(name: agent.name, glyph: EquipFrame.glyph(CLIIdentity(id: agent.id, name: agent.name)),
                                 presence: agent.isMissing ? .missing : .installed, note: agent.isMissing ? "cannot read it" : nil)
        }
    }
}

/// The agent dropdown at the right of the list card's head (`drop('All agents')`, mock S62): narrows the list and the kept
/// rows to the findings of one agent the world reports; the hero and the tiles keep counting every finding.
struct InboxAgentPicker: View {
    let state: InboxPageState
    let world: FrameWorld

    var body: some View {
        @Bindable var state = state
        let options = world.clis.map { CLIMenuEntries.Option(cli: CLIIdentity(id: $0.id, name: $0.name), isSupported: true) }
        let scope = world.shownScope(state.cli)
        DropdownPill(CLIMenuEntries.scopeTitle(options, scope: scope)) { state.isCLIMenuOpen.toggle() }
            .help("Choose the agents the findings cover")
            .accessibilityLabel("Agents shown")
            .anchoredOverlay(isPresented: state.isCLIMenuOpen, id: "inbox.agents", placement: .menu(.trailing), onOutsideTap: { state.isCLIMenuOpen = false }) {
                MenuPanel(entries: CLIMenuEntries.scope(options, scope: scope),
                          pick: { id in state.scope(id == CLIMenuEntries.allID ? nil : id) },
                          close: { state.isCLIMenuOpen = false })
            }
    }
}

/// The header's button (mock S47): `Select`, disabled until a row is ticked, then `Remove N` with the trash glyph and the
/// real count (RD-R2), never primary (RD-R9); pending while the removal runs. Disabled while nothing can be ticked.
struct InboxRemoveButton: View {
    let page: InboxPage
    let actions: InboxActions
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        let count = page.ticked.count
        let title = page.primary.title ?? FrameHeaderButton.selectTitle
        CommandButton(title, icon: count == 0 ? .listChecks : .trash, size: .header, isLoading: actions.writes.isPending("removeMany")) {
            actions.using(toasts).removeTicked()
        }
        .disabled(count == 0)
        .help(count == 0 ? "Select suggested Clean up rows with Select N Suggested, or tick a row with Space" : title)
    }
}
