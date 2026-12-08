import SwiftUI

/// The list column of Rules (`section.card.rl-card`, mock S39, S42, S48): the card head "Rule files" / "Each file stands
/// alone", the column head, one 40 pt row per Claude Code rule file (its rules counted by verdict, its wide allows in amber),
/// then apart under a hairline the agents whose rules are a read-only summary, and the foot naming the agents with no rules
/// support. By state: skeleton rows and the reading foot while the global file is read (S73), the stale banner over the list
/// after a failed refresh (S75), the failed card alone (S74).
struct RulesListCard: View {
    let state: RulesPageState
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        if let list = state.list() {
            content(list)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                // ↑↓ select through the page's own `select`, as a click does.
                .frameListKeys(rows: list.visibleIDs, router: state.router ?? FrameRouter(), chrome: chrome) { state.select($0) }
                // RD44: the first shown row is selected on opening and whenever the pill, the agent pick or the search hides the
                // selected one; after the panel's × nothing is selected until a row is picked.
                .frameFirstRowSelection(page: .rules, rows: state.isPanelClosed ? [] : list.visibleIDs,
                                        router: state.router ?? FrameRouter()) { state.select($0) }
                // The capability preview and a sheet the route hid never come back on the next visit.
                .onDisappear { state.pageLeft() }
        }
    }

    @ViewBuilder
    private func content(_ list: RulesListModel) -> some View {
        switch list.phase {
        case .failed(let message):
            ReadFailedCard(title: "Rules could not be read", path: RulesListModel.fileName(.global, projects: []), reason: message) {
                CommandButton("Try Again", icon: .arrowClockwise, tone: .primary) { refresh() }
            }
        case .loading:
            ListCard("Rule files", caption: "Each file stands alone") {
                RuleFileColumnHead()
                ForEach(0..<Self.skeletonRows, id: \.self) { index in
                    ListRowSurface("Reading", hairlineAbove: index > 0, action: {}) {
                        RuleFileSkeletonColumns(index: index)
                    }
                    .allowsHitTesting(false)
                }
            } foot: {
                ReadingFoot(step: "your rule files")
            }
        case .normal:
            rowsCard(list)
        }
    }

    static let skeletonRows = 5

    private func rowsCard(_ list: RulesListModel) -> some View {
        ListCard("Rule files", caption: "Each file stands alone") {
            if list.isSearchMiss, let search = state.search {
                FrameSearchNoMatch(items: RulesFrame.searchItems, search: search)
            } else {
                if !list.visibleFiles.isEmpty { RuleFileColumnHead() }
                let selected = state.router?.route.selection
                ForEach(Array(list.visibleFiles.enumerated()), id: \.element.id) { index, file in
                    let previous = index > 0 ? list.visibleFiles[index - 1].id : nil
                    fileRow(file, selected: selected,
                            hairline: RowHairline.above(isFirst: index == 0, isLit: file.id == selected, previousIsLit: previous == selected))
                }
                if !list.visibleReadOnly.isEmpty {
                    if !list.visibleFiles.isEmpty { ReadOnlyListDivider() }
                    ForEach(Array(list.visibleReadOnly.enumerated()), id: \.element.id) { index, row in
                        let previous = index > 0 ? list.visibleReadOnly[index - 1].id : nil
                        readOnlyRow(row, selected: selected,
                                    hairline: RowHairline.above(isFirst: index == 0, isLit: row.id == selected, previousIsLit: previous == selected))
                    }
                }
            }
        } banner: {
            if list.isStale {
                StaleBanner("Showing the last reading. The last refresh failed.") {
                    CommandButton("Try Again", icon: .arrowClockwise) { refresh() }
                }
            }
        } foot: {
            if let line = list.unsupportedLine {
                ListCardFootNote(text: line)
            }
        }
    }

    private func fileRow(_ file: RulesFileRow, selected: String?, hairline: Bool) -> some View {
        ListRowSurface(RulesRowWording.spoken(file), selection: file.id == selected ? .selected : .none, hairlineAbove: hairline,
                       action: { pick(file.id) }) {
            RuleFileRowColumns(name: file.name, scope: file.scopeWord, total: file.total, allow: file.count(.allow), ask: file.count(.ask),
                               deny: file.count(.deny), wide: file.wide)
        }
        .help(RulesRowWording.help(file))
    }

    private func readOnlyRow(_ row: RulesReadOnlyRow, selected: String?, hairline: Bool) -> some View {
        ListRowSurface("\(row.name), read-only summary", selection: row.id == selected ? .selected : .none, hairlineAbove: hairline,
                       action: { pick(row.id) }) {
            ReadOnlyAgentRowColumns(name: row.name, glyph: EquipFrame.glyph(CLIIdentity(id: row.page.cli.id, name: row.name)))
        }
        .help("\(row.name) \u{00B7} read-only summary")
    }

    private func pick(_ id: String) {
        state.select(id)
        chrome.pointerSelected()
        chrome.openInspector()
    }

    private func refresh() {
        Task { await state.store?.refresh(force: true) }
    }
}

/// A file row's words, pure for the tests.
enum RulesRowWording {
    /// What VoiceOver reads: "spacevibe-academy, shared, 6 rules, 2 allow, 3 ask, 1 deny, 2 wide allows".
    static func spoken(_ file: RulesFileRow) -> String {
        var parts = [file.name, file.scopeWord]
        if let total = file.total {
            parts.append(NumberWording.plural(total, "rule"))
            for verdict in CoreVerdict.allCases { parts.append("\(NumberWording.count(file.count(verdict) ?? 0)) \(verdict.rawValue)") }
        } else {
            parts.append("rules not known")
        }
        if file.wide > 0 { parts.append(NumberWording.plural(file.wide, "wide allow")) }
        return parts.joined(separator: ", ")
    }

    /// The row's tooltip: "spacevibe-academy · shared · 6 rules".
    static func help(_ file: RulesFileRow) -> String {
        "\(file.label) \u{00B7} \(file.total.map { NumberWording.plural($0, "rule") } ?? "rules not known")"
    }
}
