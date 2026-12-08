import AppKit
import SwiftUI

/// The list column of Skills and Subagents (`section.card.all-card`, mock D4 to D8, D14 O6, S18 to S23, S32, S37): the card
/// head "All skills · most used first" / "Sessions", then one fixed 40 pt row per item, scrolling inside the card. A row is
/// exactly rank tile, name (with its lock or clock marker), agent strip, meter and count; idle rows are dimmed, an unknown
/// count is "–". Select mode adds the checkbox column. By state: skeleton rows and the reading foot while the first scan
/// counts (S73), the stale banner over the list after a failed refresh (S75), the failed card alone (S74).
struct EquipListCard: View {
    let state: EquipPageState
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let list = state.list()
        content(list)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            // ↑↓ select through the page's own `select`, as a click does.
            .frameListKeys(rows: list.visible.map(\.id), router: state.router ?? FrameRouter(), chrome: chrome) { state.select($0) }
            // RD44: the first shown row is selected on opening and whenever the pill, the agent pick or the search hides the
            // selected one; after the panel's × nothing is selected until a row is picked (mock S28, D14 O2).
            .frameFirstRowSelection(page: list.kind.page, rows: state.isPanelClosed ? [] : list.visible.map(\.id),
                                    router: state.router ?? FrameRouter()) { state.select($0) }
            // Space ticks the selected row in select mode, as its checkbox does.
            .onKeyPress(.space) {
                guard list.view.isSelecting, let id = list.spaceTicks(state.router?.route.selection) else { return .ignored }
                state.toggle(id)
                return .handled
            }
            .onDisappear { state.closeOverlays() }
    }

    @ViewBuilder
    private func content(_ list: EquipListModel) -> some View {
        switch list.phase {
        case .failed(let message):
            ReadFailedCard(title: "\(list.kind.plural) could not be read", reason: message) {
                CommandButton("Try Again", icon: .arrowClockwise, tone: .primary) { refresh() }
            }
        case .empty:
            ListCard(title(list)) {
                PageEmptyState(icon: list.kind.page.icon, title: list.emptyTitle, text: list.emptyText)
            }
        case .loading:
            pendingCard(list, rows: PendingRole.skeletonNameWidths.count)
        case .normal:
            if list.isScanning {
                pendingCard(list, rows: list.all.count)
            } else {
                rowsCard(list)
            }
        }
    }

    private func title(_ list: EquipListModel) -> String { "All \(list.kind.plural.lowercased())" }

    /// The scan counts (mock S73): skeleton rows and the reading foot; the card head names no order yet.
    private func pendingCard(_ list: EquipListModel, rows: Int) -> some View {
        let agents = list.clis.filter { $0.supports.supports(list.kind.kind) }.count
        return ListCard(title(list), caption: "Sessions") {
            ForEach(0..<rows, id: \.self) { index in
                ListRowSurface("Counting", hairlineAbove: index > 0, action: {}) {
                    RankedSkeletonColumns(index: index, agents: agents)
                }
                .allowsHitTesting(false)
            }
        } foot: {
            ReadingFoot(step: list.phase == .loading ? "your agent folders" : "session logs")
        }
    }

    private func rowsCard(_ list: EquipListModel) -> some View {
        ListCard("\(title(list)) · most used first", caption: "Sessions") {
            if list.isSearchMiss, let search = state.search {
                FrameSearchNoMatch(items: list.kind.searchItems, search: search)
            } else if list.visible.isEmpty {
                Text(list.noMatch)
                    .typeRole(.bodyText)
                    .foregroundStyle(ColorRole.ink3)
                    .frame(maxWidth: .infinity, minHeight: SizeRole.listRow, alignment: .leading)
                    .padding(.horizontal, SpaceRole.step8)
            }
            let lit = litRows(list)
            ForEach(Array(list.visible.enumerated()), id: \.element.id) { index, row in
                rowView(row, list: list, hairline: RowHairline.above(isFirst: index == 0, isLit: lit.contains(row.id),
                                                                       previousIsLit: index > 0 && lit.contains(list.visible[index - 1].id)))
            }
        } banner: {
            if list.isStale {
                StaleBanner("Showing the last reading. The last refresh failed.") {
                    CommandButton("Try Again", icon: .arrowClockwise) { refresh() }
                }
            }
        } foot: {
            if let note = Self.unsupportedNote(list) { ListFootNote(note) }
        }
    }

    /// Subagents' list foot (mock S38, S41): the agents the registry reports without the kind, never drawn as missing. Nil
    /// when every agent shown has it, and always on Skills (its mock has no foot).
    static func unsupportedNote(_ list: EquipListModel) -> String? {
        guard list.kind.variant == .subagents, !list.unsupported.isEmpty else { return nil }
        return "\(CLINames.sentence(list.unsupported.map(\.name))): \(list.kind.plural.lowercased()) not supported yet"
    }

    /// The rows drawn lit (selected or ticked): no hairline above them or under them.
    private func litRows(_ list: EquipListModel) -> Set<String> {
        if list.view.isSelecting { return Set(list.picked.map(\.id)) }
        return Set([state.router?.route.selection].compactMap { $0 })
    }

    private func rowView(_ row: EquipListRow, list: EquipListModel, hairline: Bool) -> some View {
        let selecting = list.view.isSelecting
        let isSelected = !selecting && state.router?.route.selection == row.id
        let isTicked = selecting && list.view.ticked.contains(row.id) && row.isTickable
        let actions = EquipFrame.actions(for: row, list: list, state: state)
        let marker = EquipPanelFacts.marker(row, now: Date())
        let tick = selecting ? ListRowSurface<RankedRowColumns<AgentLogoStrip>>.Tick(isChecked: isTicked, isDisabled: !row.isTickable) {
            state.toggle(row.id)
        } : nil
        return ListRowSurface(EquipRowWording.spoken(row), selection: isTicked ? .ticked : isSelected ? .selected : .none,
                              hairlineAbove: hairline, tick: tick, action: {
            if selecting {
                if row.isTickable { state.toggle(row.id) }
            } else {
                state.select(row.id)
                chrome.pointerSelected()
                chrome.openInspector()
            }
        }) {
            RankedRowColumns(rank: row.rank, name: row.name, marker: marker?.icon, markerHelp: marker?.help ?? "", usage: row.usage,
                             largest: list.maxTotal) {
                AgentLogoStrip(entries: EquipFrame.strip(row))
            }
        }
        .help(row.name)
        .frameRowActions(actions)
        .frameSelectedRowActions(isSelected ? actions : nil)
    }

    private func refresh() {
        Task { await state.store?.refresh(force: true) }
    }
}

/// A row's spoken label, pure for the tests.
enum EquipRowWording {
    /// What VoiceOver reads for the row: "pdf-extract, never used, 0 sessions"; "review-pr, rank 2, 24 sessions, read-only".
    static func spoken(_ row: EquipListRow) -> String {
        var parts = [row.name]
        if row.isPending {
            parts.append("counting sessions")
        } else {
            if let rank = row.rank { parts.append("rank \(rank)") }
            switch row.usage {
            case .used(let n): parts.append(NumberWording.plural(n, "session"))
            case .idle: parts.append("never used, 0 sessions")
            case .unknown: parts.append("sessions not known")
            }
            if row.isWorthAdding { parts.append("worth adding") }
        }
        if row.isReadOnly { parts.append("read-only") }
        return parts.joined(separator: ", ")
    }
}
