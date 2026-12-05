import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The right panel of Skills and Subagents (`panel()`, mock S27 to S35): in select mode the removal review (`railSelect`,
/// S32, S105); with a row selected its detail (`railLint`, `railUnused`; S24, S35); with nothing selected the two task
/// lists (`railIdle`, S28). While the first scan counts the task lists are skeletons (S73).
struct EquipPanel: View {
    let state: EquipPageState
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        let list = state.list()
        switch list.phase {
        case .failed, .empty:
            // The failed card stands alone (mock S74); an empty page has nothing to act on.
            Color.clear
        case .loading:
            pendingLists
        case .normal:
            if list.isScanning {
                pendingLists
            } else if list.view.isSelecting {
                EquipReviewPanel(state: state, list: list)
            } else if let row = list.row(state.router?.route.selection) {
                EquipDetailPanel(state: state, list: list, row: row)
            } else {
                EquipTaskListsPanel(state: state, list: list)
            }
        }
    }

    private var pendingLists: some View {
        RightPanel(scrolls: true, isSheet: isSheet) {
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Never used")
                PanelTaskList { ForEach(0..<3, id: \.self) { PanelSkeletonTaskRow(index: $0) } }
            }
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Worth adding")
                PanelTaskList { ForEach(3..<6, id: \.self) { PanelSkeletonTaskRow(index: $0) } }
            }
        }
    }
}

// MARK: One row selected

private struct EquipDetailPanel: View {
    let state: EquipPageState
    let list: EquipListModel
    let row: EquipListRow
    @Environment(\.isPanelSheet) private var isSheet
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let now = Date()
        let agents = EquipPanelFacts.agents(row)
        RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: list.kind.page.icon, title: row.name, subLine: EquipPanelFacts.subLine(row, kind: list.kind),
                              close: { close() }) {
                if row.rank != nil { RankTile(rank: row.rank) }
            }
            if let description = row.row.items.first?.description, !description.isEmpty {
                PanelProse(description)
            }
            VStack(alignment: .leading, spacing: 0) {
                PanelStatsRow(stats: EquipPanelFacts.stats(row, clis: list.clis, now: now))
                PanelAgentHead(trailing: EquipPanelFacts.hasSplit(row) ? "Sessions" : nil)
                ForEach(agents, id: \.id) { agent in
                    PanelAgentRow(name: agent.name, isMissing: !agent.isInstalled, source: agent.source, usage: agent.usage) {
                        AgentLogoTile(agent.name, glyph: EquipFrame.glyph(agent.toggle.cli), presence: agent.isInstalled ? .installed : .missing)
                    } action: {
                        EquipAgentAction(state: state, row: row, agent: agent)
                    }
                }
            }
        } actions: {
            actions
        }
    }

    private func close() {
        state.closePanel()
        chrome.closeOverlays()
    }

    /// A Never used row open to a suggestion (mock `railUnused`): Remove N Folders filled and Keep, then Open and Reveal.
    /// Any other row (`railLint`): Open SKILL.md filled, then Reveal and Remove.
    @ViewBuilder
    private var actions: some View {
        let file = EquipPanelFacts.openFile(row)
        let fileName = file.map { ($0 as NSString).lastPathComponent } ?? "File"
        if row.isNeverRan, EquipPanelFacts.offer(row, list: list) == .keepOrRemove {
            PanelActionGroup {
                CommandButton(EquipPanelFacts.removeTitle([row]), icon: .trash, tone: .primary) { state.review(row.id) }
                CommandButton("Keep", icon: .bookmark, isLoading: state.isPending("keep:\(row.id)")) { state.keep(row.id) }
            } trailing: {
                if let file { CommandButton("Open \(fileName)", icon: .fileText, size: .icon) { open(file) } }
                reveal
            }
        } else {
            PanelActionGroup {
                if let file { CommandButton("Open \(fileName)", icon: .fileText, tone: .primary) { open(file) } }
            } trailing: {
                reveal
                CommandButton("Remove", icon: .trash, size: .icon, isLoading: state.isPending(EquipControl.sheet(list.kind.page))) {
                    state.openSheet(.remove, rows: [row.id])
                }
                .disabled(!list.canRemove(row))
            }
        }
    }

    @ViewBuilder
    private var reveal: some View {
        if let path = row.row.items.first?.path {
            CommandButton("Reveal in Finder", icon: .folderSimple, size: .icon) {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: (path as NSString).expandingTildeInPath)])
            }
        }
    }

    /// Opens the item's Markdown file in the app the user chose for Markdown (a document, never run: only `.md` files are
    /// offered, `EquipPanelFacts.openFile`). The real file behind any link must be plain text that is not executable, or
    /// nothing opens (S-R4: the app never runs what it shows).
    private func open(_ file: String) {
        let url = URL(fileURLWithPath: (file as NSString).expandingTildeInPath).resolvingSymlinksInPath()
        guard EquipPanelFacts.isOpenableDocument(url) else { return }
        NSWorkspace.shared.open(url)
    }
}

/// One agent row's action (`.row-act` or `.mini-add`) and the shared-file confirmation anchored under it.
private struct EquipAgentAction: View {
    let state: EquipPageState
    let row: EquipListRow
    let agent: EquipPanelFacts.Agent

    var body: some View {
        let pending = state.pendingToggles(row).contains(agent.id)
        Group {
            switch agent.action {
            case .none:
                Color.clear.frame(width: SizeRole.badgeHeight, height: SizeRole.badgeHeight)
            case .remove:
                PanelRowIconButton(icon: .trash, title: "Remove the copy \(agent.name) reads", isPending: pending) {
                    state.press(agent.toggle, on: row, from: .tile)
                }
            case .removeLast:
                PanelRowIconButton(icon: .trash, title: "Remove the last copy…") { state.openSheet(.remove, rows: [row.id]) }
                    .disabled(!state.list().canRemove(row))
            case .add(let worth):
                MiniAddButton(plain: !worth) { state.press(agent.toggle, on: row, from: .tile) }
                    .disabled(pending)
                    .help("Copy into \(agent.name)’s own folder")
            }
        }
        .popover(isPresented: isPresented, arrowEdge: .bottom) { confirmation }
    }

    private var prompt: EquipPageState.SharedPrompt? {
        guard let prompt = state.shared, prompt.removal.rowID == row.id, prompt.removal.cli == agent.id else { return nil }
        return prompt
    }

    private var isPresented: Binding<Bool> {
        Binding(get: { prompt != nil }, set: { if !$0, prompt != nil { state.shared = nil } })
    }

    @ViewBuilder
    private var confirmation: some View {
        if let prompt {
            SharedFileConfirmation(wording: prompt.removal.wording, cancel: { state.shared = nil },
                                   removeForAll: { state.confirmShared(copyFirst: false) },
                                   copyThenRemove: prompt.removal.savable.isEmpty ? nil : { state.confirmShared(copyFirst: true) })
        }
    }
}

// MARK: Nothing selected: the task lists

private struct EquipTaskListsPanel: View {
    let state: EquipPageState
    let list: EquipListModel
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        let now = Date()
        let never = list.neverRan
        let worth = list.worth
        let cap = EquipPanelFacts.taskListCap
        let word = list.kind.plural.lowercased()
        RightPanel(scrolls: true, isSheet: isSheet) {
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Never used", count: NumberWording.plural(never.count, list.kind.noun.lowercased()))
                if never.isEmpty {
                    emptyLine("Every \(list.kind.noun.lowercased()) ran in the logs read.")
                } else {
                    PanelTaskList {
                        ForEach(never.prefix(cap), id: \.id) { row in neverUsedRow(row, now: now) }
                    }
                }
                if !list.suggested.isEmpty, list.suggested.count > 1 {
                    PanelSeeAllRow(text: "Select the \(NumberWording.count(list.suggested.count)) ready to decide") { state.selectSuggested() }
                } else if never.count > cap {
                    PanelSeeAllRow(text: "See all \(NumberWording.plural(never.count, list.kind.noun.lowercased())) never used") {
                        state.filter(.neverRan)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Worth adding", count: NumberWording.plural(worth.count, list.kind.noun.lowercased()))
                if worth.isEmpty {
                    emptyLine("No \(word) used in one pinned agent are missing in another.")
                } else {
                    PanelTaskList {
                        ForEach(worth.prefix(cap - 1), id: \.id) { row in worthRow(row) }
                    }
                    if worth.count > cap - 1 {
                        PanelSeeAllRow(text: "See all \(NumberWording.plural(worth.count, list.kind.noun.lowercased())) that are missing somewhere") {
                            state.filter(.worthAdding)
                        }
                    }
                }
            }
        }
    }

    private func emptyLine(_ text: String) -> some View {
        Text(text).typeRole(.bodyText).foregroundStyle(ColorRole.ink3).fixedSize(horizontal: false, vertical: true)
    }

    private func neverUsedRow(_ row: EquipListRow, now: Date) -> some View {
        PanelTaskRow(name: row.name) {
            HStack(spacing: SpaceRole.step8) {
                AgentLogoStrip(entries: EquipFrame.strip(row))
                if let added = EquipPanelFacts.addedLine(row, now: now) { Text(added) }
            }
        } trailing: {
            switch EquipPanelFacts.offer(row, list: list) {
            case .keepOrRemove:
                CommandButton("Keep", isLoading: state.isPending("keep:\(row.id)")) { state.keep(row.id) }
                CommandButton("Remove") { state.review(row.id) }
            case .tooNew:
                ToneBadge("Too new", icon: .clock)
            case .openOnly:
                ToneBadge("Open only", icon: .lockSimple)
            case .kept:
                ToneBadge("Kept", icon: .bookmark)
            }
        }
    }

    private func worthRow(_ row: EquipListRow) -> some View {
        PanelTaskRow(name: row.name) {
            HStack(spacing: SpaceRole.step8) {
                AgentLogoStrip(entries: EquipFrame.strip(row))
                Text(NumberWording.plural(row.total, "session"))
            }
        } trailing: {
            CommandButton("Add To", icon: .plus, showsCaret: true, isLoading: row.gapCLIs.contains { state.isPending(EquipControl.toggle(row.id, $0)) }) {
                state.addMenuRow = state.addMenuRow == row.id ? nil : row.id
            }
            .popover(isPresented: Binding(get: { state.addMenuRow == row.id }, set: { if !$0 { state.addMenuRow = nil } }),
                     arrowEdge: .bottom) {
                MenuPanel(heading: "Add to", entries: row.gapCLIs.map { cli in
                    MenuPanelEntry(id: cli, title: row.readers.name(cli), lead: .cli(CLIIdentity(id: cli, name: row.readers.name(cli))))
                }, pick: { cli in state.addTo(row.id, cli: cli) }, close: { state.addMenuRow = nil })
            }
        }
    }
}

// MARK: Select mode: the removal review

private struct EquipReviewPanel: View {
    let state: EquipPageState
    let list: EquipListModel
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        let picked = list.picked
        let word = list.kind.noun.lowercased()
        RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: nil, title: "Review removal",
                              subLine: picked.isEmpty ? "Tick the \(list.kind.plural.lowercased()) to remove" : "\(NumberWording.plural(picked.count, word)) selected")
            if !picked.isEmpty {
                PanelTaskList {
                    ForEach(picked, id: \.id) { row in
                        PanelTaskRow(name: row.name) {
                            HStack(spacing: SpaceRole.step8) {
                                AgentLogoStrip(entries: EquipFrame.strip(row))
                                Text(EquipPanelFacts.reviewLine(row))
                            }
                        } trailing: {
                            CommandButton("Take out of the selection", icon: .x, size: .icon) { state.toggle(row.id) }
                        }
                    }
                }
                PanelNote(text: EquipPanelFacts.reviewNote(picked, kind: list.kind))
            }
        } actions: {
            PanelActionGroup {
                CommandButton(picked.isEmpty ? "Remove" : EquipPanelFacts.removeTitle(picked), icon: .trash, tone: .primary,
                              isLoading: state.isPending(EquipPageState.reviewControl(list.kind.page))) {
                    state.removeTicked()
                }
                .disabled(picked.isEmpty)
                CommandButton("Cancel") { state.setSelecting(false) }
            }
        }
    }
}

extension EquipPanelFacts {
    /// Whether `Open SKILL.md` may hand the file to LaunchServices: a regular, non-executable plain-text file (Markdown is).
    static func isOpenableDocument(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.contentTypeKey, .isRegularFileKey, .isExecutableKey]),
              values.isRegularFile == true, values.isExecutable != true,
              let type = values.contentType else { return false }
        return type.conforms(to: .plainText)
    }
}
