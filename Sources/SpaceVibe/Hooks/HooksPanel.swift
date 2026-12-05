import SwiftUI

/// The Hooks right panel (`sel()` and `idle` in `src/pages/hooks.mjs`, mock S42, S44, S46, S70): in select mode the
/// removal review; with a row selected its detail (event, sub-line, the command in a code block, runs and errors, the file it
/// lives in, the note, the action group); with nothing selected the task lists Dead, Errored in the last 7 days and Never
/// ran with `Remove All Dead`. While the scan counts the task lists are skeletons (S73); a failed or empty page has none.
struct HooksPanel: View {
    let state: HooksPageState
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        let list = state.list()
        switch list.phase {
        case .failed, .empty:
            Color.clear
        case .loading:
            pendingLists
        case .normal:
            if list.view.isSelecting {
                HooksReviewPanel(state: state, list: list)
            } else if let row = list.row(state.router?.route.selection) {
                HooksDetailPanel(state: state, list: list, row: row)
            } else if list.isScanning {
                pendingLists
            } else {
                HooksTaskListsPanel(state: state, list: list)
            }
        }
    }

    private var pendingLists: some View {
        RightPanel(scrolls: true, isSheet: isSheet) {
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Dead")
                PanelTaskList { ForEach(0..<2, id: \.self) { PanelSkeletonTaskRow(index: $0) } }
            }
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Errored in the last 7 days")
                PanelTaskList { ForEach(2..<4, id: \.self) { PanelSkeletonTaskRow(index: $0) } }
            }
        }
    }
}

// MARK: One Hook selected

private struct HooksDetailPanel: View {
    let state: HooksPageState
    let list: HooksListModel
    let row: HooksListRow
    @Environment(\.isPanelSheet) private var isSheet
    @Environment(FrameChrome.self) private var chrome
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        let holder = list.holder(of: row)
        let name = holder?.name ?? row.cli
        let offered = HooksPanelFacts.actions(row, kept: list.kept)
        RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: .hooks, title: row.event, subLine: HooksPanelFacts.subLine(row), close: { close() })
            PanelCode(label: "Command", text: row.command)
            VStack(alignment: .leading, spacing: 0) {
                PanelStatsRow(stats: HooksPanelFacts.stats(row))
                PanelAgentHead(leading: "Lives in", trailing: "File")
                ForEach(row.files.isEmpty ? [""] : row.files, id: \.self) { file in
                    PanelAgentRow(name: name, source: file.isEmpty ? .none : .file(file)) {
                        let agent = HooksFrame.agent(row, cli: holder)
                        AgentLogoTile(agent.name, glyph: agent.glyph, presence: .installed)
                    }
                }
            }
            switch HooksPanelFacts.note(row, cli: name) {
            case .dead(let text), .failing(let text): PanelNote(text: text)
            case .prose(let text): PanelProse(text)
            case nil: EmptyView()
            }
        } actions: {
            if !offered.isEmpty { actionGroup(offered) }
        }
    }

    private func actionGroup(_ offered: HooksPanelFacts.Actions) -> some View {
        let removing = state.isPending(HooksRemoval.control(for: row))
        return PanelActionGroup {
            if offered.removeIsPrimary {
                CommandButton(HooksPanelFacts.removeTitle, icon: .trash, tone: .primary, isLoading: removing) { state.remove(row) }
                    .disabled(removing)
            }
            if let keep = offered.keep {
                let control = keep == .keep ? "keep:\(row.id)" : "unkeep:\(row.id)"
                CommandButton(keep == .keep ? "Keep" : "Stop Keeping", icon: .bookmark, isLoading: state.isPending(control)) {
                    keep == .keep ? state.keep(row) : state.unkeep(row)
                }
                .disabled(state.isPending(control))
                .help(keep == .keep ? "Keep this hook: Inbox stops counting it" : "Count this hook in Inbox again")
            }
        } trailing: {
            if offered.reveal {
                CommandButton("Reveal in Finder", icon: .folderSimple, size: .icon) { state.reveal(row) }
            }
            if offered.copy {
                CommandButton(HooksFrame.copyTitle, icon: .copy, size: .icon) { state.copyCommand(row, toasts: toasts) }
            }
            if offered.removeIcon {
                CommandButton(HooksPanelFacts.removeTitle, icon: .trash, size: .icon, isLoading: removing) { state.remove(row) }
                    .disabled(removing)
            }
        }
    }

    private func close() {
        state.closePanel()
        chrome.closeOverlays()
    }
}

// MARK: Nothing selected: the task lists

private struct HooksTaskListsPanel: View {
    let state: HooksPageState
    let list: HooksListModel
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        let dead = list.deadRows
        let failing = list.failingRows
        let never = list.neverRanRows
        let removable = list.removableDead
        RightPanel(scrolls: true, isSheet: isSheet) {
            if dead.isEmpty && failing.isEmpty && never.isEmpty {
                PanelProse("No hook is dead, none had errors in the last 7 days, and every hook ran in the logs read.")
            }
            if !dead.isEmpty {
                section("Dead", rows: dead) { row in
                    taskRow(row, sub: HooksPanelFacts.taskSubLine(row, tail: "script missing")) {
                        if row.isWritable {
                            CommandButton("Remove", isLoading: state.isPending(HooksRemoval.control(for: row))) { state.remove(row) }
                                .disabled(state.isPending(HooksRemoval.control(for: row)))
                        }
                    }
                }
            }
            if !failing.isEmpty {
                section("Errored in the last 7 days", rows: failing) { row in
                    taskRow(row, sub: HooksPanelFacts.taskSubLine(row)) {
                        FigureText(NumberWording.plural(row.errorsLastWeek ?? 0, "error"), role: .bodyMedium)
                            .foregroundStyle(ColorRole.stateCritical)
                    }
                }
            }
            if !never.isEmpty {
                section("Never ran", rows: never) { row in
                    let place: String? = if case .project(let name) = row.readOnly { name } else { nil }
                    taskRow(row, sub: HooksPanelFacts.taskSubLine(row, tail: place)) { EmptyView() }
                }
            }
        } actions: {
            PanelActionGroup {
                CommandButton(HooksPanelFacts.removeAllDeadTitle, icon: .trash, tone: .primary, isLoading: state.isPending(HooksRemoval.deadControl)) {
                    state.removeAllDead(removable)
                }
                .disabled(removable.isEmpty || state.isPending(HooksRemoval.deadControl))
                .help(removable.isEmpty ? "No dead hook SpaceVibe can remove" : "Remove every dead hook in one step; Undo brings them back")
            }
        }
    }

    private func section<Rows: View>(_ title: String, rows: [HooksListRow], @ViewBuilder row: @escaping (HooksListRow) -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelListHead(title: title, count: HooksPanelFacts.hooks(rows.count))
            PanelTaskList { ForEach(rows) { row($0) } }
        }
    }

    private func taskRow<Trailing: View>(_ row: HooksListRow, sub: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        let holder = list.holder(of: row)
        let agent = HooksFrame.agent(row, cli: holder)
        return PanelTaskRow(name: row.label, isMono: true, marker: HooksListCard.marker(row) == .readOnly ? .lockSimple : nil,
                            markerHelp: HooksListCard.markerHelp(row)) {
            HStack(spacing: SpaceRole.step8) {
                AgentLogoTile(agent.name, glyph: agent.glyph, presence: .installed)
                Text(sub)
            }
        } trailing: {
            trailing()
        }
    }
}

// MARK: Select mode: the review

private struct HooksReviewPanel: View {
    let state: HooksPageState
    let list: HooksListModel
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        let rows = list.removal
        RightPanel(scrolls: true, isSheet: isSheet) {
            if rows.isEmpty {
                PanelProse("Tick the hooks to remove. Only Claude Code hooks outside projects and plugins can be removed here; Undo brings them back.")
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    PanelListHead(title: "Review removal", count: HooksPanelFacts.hooks(rows.count))
                    PanelTaskList {
                        ForEach(rows) { row in
                            let agent = HooksFrame.agent(row, cli: list.holder(of: row))
                            PanelTaskRow(name: row.label, isMono: true) {
                                HStack(spacing: SpaceRole.step8) {
                                    AgentLogoTile(agent.name, glyph: agent.glyph, presence: .installed)
                                    Text(HooksPanelFacts.taskSubLine(row))
                                }
                            } trailing: {
                                PanelRowIconButton(icon: .x, title: "Take out of the selection") { state.toggle(row.id) }
                            }
                        }
                    }
                }
            }
        } actions: {
            PanelActionGroup {
                CommandButton(HooksPanelFacts.removeTickedTitle(rows.count), icon: .trash, tone: .primary,
                              isLoading: state.isPending(HooksRemoval.selectedControl)) {
                    state.removeTicked(rows)
                }
                .disabled(rows.isEmpty || state.isPending(HooksRemoval.selectedControl))
                CommandButton("Cancel") { state.setSelecting(false) }
            }
        }
    }
}
