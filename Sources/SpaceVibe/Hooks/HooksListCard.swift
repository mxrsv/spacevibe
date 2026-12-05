import SwiftUI

/// The Hooks list column (`section.card.all-card` in `src/pages/hooks.mjs`): the card head "All hooks · by event" with
/// "Runs · errors", then each event's quiet label and its Hook rows in firing order, and the foot naming the agents without
/// Hooks (mock S38). A row is exactly agent tile, the command's name in monospace with its marker and matcher, the runs and
/// the errors of the last 7 days. By state: skeleton runs and the reading foot while the scan counts (S73), the stale banner
/// over the list after a failed refresh (S75), the failed card alone (S74), the empty card.
struct HooksListCard: View {
    let state: HooksPageState
    @Environment(FrameChrome.self) private var chrome
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        let list = state.list()
        let router = state.router ?? FrameRouter()
        content(list)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .frameListKeys(rows: list.visible.map(\.id), router: router, chrome: chrome) { state.select($0) }
            // RD44 and mock S70: the page opens on the first dead Hook shown, else the first row, and selects again whenever
            // the pill, the agent pick or the search hides the selected one; after the panel's × nothing is selected until a
            // row is picked. Select mode shows the review instead.
            .frameFirstRowSelection(page: .hooks, rows: state.isPanelClosed || list.view.isSelecting ? [] : list.openingOrder,
                                    router: router) { state.select($0) }
            // Space ticks the selected row in select mode, as its checkbox does.
            .onKeyPress(.space) {
                guard let id = list.spaceTicks(router.route.selection) else { return .ignored }
                state.toggle(id)
                return .handled
            }
            .onDisappear { state.isCLIMenuOpen = false }
    }

    @ViewBuilder
    private func content(_ list: HooksListModel) -> some View {
        switch list.phase {
        case .failed(let message):
            ReadFailedCard(title: "Hooks could not be read", reason: message) {
                CommandButton("Try Again", icon: .arrowClockwise, tone: .primary) { refresh() }
            }
        case .empty:
            ListCard(HooksListModel.listTitle) {
                PageEmptyState(icon: .hooks, title: HooksListModel.emptyTitle, text: HooksListModel.emptyText)
            }
            .hugsRows()
        case .loading:
            pendingCard(list, rows: PendingRole.skeletonNameWidths.count)
        case .normal:
            rowsCard(list)
        }
    }

    /// The first read (mock S73): skeleton rows and the reading foot.
    private func pendingCard(_ list: HooksListModel, rows: Int) -> some View {
        ListCard(HooksListModel.listTitle, caption: HooksListModel.listCaption) {
            ForEach(0..<rows, id: \.self) { index in
                ListRowSurface("Reading", hairlineAbove: index > 0, action: {}) {
                    RankedSkeletonColumns(index: index, agents: 1)
                }
                .allowsHitTesting(false)
            }
        } foot: {
            ReadingFoot(step: "your agents' settings files")
        }
    }

    private func rowsCard(_ list: HooksListModel) -> some View {
        ListCard(HooksListModel.listTitle, caption: HooksListModel.listCaption) {
            if list.isSearchMiss, let search = state.search {
                FrameSearchNoMatch(items: HooksFrame.searchItems, search: search)
            } else if let line = list.noMatch {
                Text(line)
                    .typeRole(.bodyText)
                    .foregroundStyle(ColorRole.ink3)
                    .frame(maxWidth: .infinity, minHeight: SizeRole.listRow, alignment: .leading)
                    .padding(.horizontal, SpaceRole.step8)
            }
            let lit = litRows(list)
            ForEach(Array(list.groups.enumerated()), id: \.element.id) { index, group in
                HookEventHead(event: group.event, count: NumberWording.count(group.rows.count), isFirst: index == 0)
                ForEach(Array(group.rows.enumerated()), id: \.element.id) { rowIndex, row in
                    rowView(row, list: list, hairline: RowHairline.above(isFirst: rowIndex == 0, isLit: lit.contains(row.id),
                                                                       previousIsLit: rowIndex > 0 && lit.contains(group.rows[rowIndex - 1].id)))
                }
            }
        } banner: {
            banners(list)
        } foot: {
            foot(list)
        }
    }

    @ViewBuilder
    private func banners(_ list: HooksListModel) -> some View {
        if list.isStale {
            StaleBanner("Showing the last reading. The last refresh failed.") {
                CommandButton("Try Again", icon: .arrowClockwise) { refresh() }
            }
        }
        ForEach(list.unreadable, id: \.id) { cli in
            StaleBanner("\(cli.name)’s hook settings could not be read, so its hooks show as unknown, not zero.") {
                CommandButton("Try Again", icon: .arrowClockwise) { refresh() }
            }
        }
    }

    @ViewBuilder
    private func foot(_ list: HooksListModel) -> some View {
        if list.isScanning {
            ReadingFoot(step: "session logs", verb: "Counting runs")
        } else if let line = list.notSupportedLine {
            Text(line)
                .typeRole(.quiet)
                .foregroundStyle(ColorRole.ink3)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(line)
                .padding(.top, PendingRole.footTop)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { PanelHairline() }
        }
    }

    /// The rows drawn lit (selected or ticked): no hairline above them or under them.
    private func litRows(_ list: HooksListModel) -> Set<String> {
        if list.view.isSelecting { return Set(list.removal.map(\.id)) }
        return Set([state.router?.route.selection].compactMap { $0 })
    }

    private func rowView(_ row: HooksListRow, list: HooksListModel, hairline: Bool) -> some View {
        let selecting = list.view.isSelecting
        let isSelected = !selecting && state.router?.route.selection == row.id
        let isTicked = selecting && list.view.ticked.contains(row.id) && row.isWritable
        let actions = HooksFrame.actions(for: row, state: state, toasts: toasts)
        let holder = list.holder(of: row)
        let tick = selecting ? ListRowSurface<HookRowColumns>.Tick(isChecked: isTicked, isDisabled: !row.isWritable) {
            state.toggle(row.id)
        } : nil
        return ListRowSurface(HooksRowWording.spoken(row, cli: holder?.name), selection: isTicked ? .ticked : isSelected ? .selected : .none,
                              hairlineAbove: hairline, tick: tick, action: {
            if selecting {
                if row.isWritable { state.toggle(row.id) }
            } else {
                state.select(row.id)
                chrome.pointerSelected()
                chrome.openInspector()
            }
        }) {
            HookRowColumns(agent: HooksFrame.agent(row, cli: holder), name: row.label, marker: Self.marker(row),
                           markerHelp: Self.markerHelp(row), matcher: row.matcher, runs: Self.runs(row, cli: holder?.name),
                           errors: row.isFailing ? row.errorsLastWeek.map(NumberWording.count) : nil,
                           errorsHelp: row.errorsLastWeek.map { "\(NumberWording.plural($0, "error")) in the last 7 days" } ?? "")
        }
        .frameRowActions(actions)
        .frameSelectedRowActions(isSelected ? actions : nil)
    }

    static func marker(_ row: HooksListRow) -> HookRowMarker? {
        if row.isDead { return .dead }
        return row.readOnly == nil || row.readOnly == .notClaudeCode ? nil : .readOnly
    }

    static func markerHelp(_ row: HooksListRow) -> String {
        if row.isDead { return "Script missing: the command points at a file that no longer exists" }
        switch row.readOnly {
        case .project(let name): return "Project hook (\(name)): read-only"
        case .plugin: return "From a plugin: read-only"
        case .notClaudeCode, nil: return ""
        }
    }

    static func runs(_ row: HooksListRow, cli: String?) -> HookRowRuns {
        switch row.runs {
        case .count(let n): .runs(NumberWording.count(n), isIdle: n == 0)
        case .unmeasurable: .word("unmeasurable", help: "\(cli ?? "This agent") does not log hook runs, so runs and errors cannot be measured")
        case .unknown: .word("unknown", help: "The hook file could not be read, so its runs are not known")
        case .pending: .pending
        }
    }

    private func refresh() {
        Task { await state.store?.refresh(force: true) }
    }
}
