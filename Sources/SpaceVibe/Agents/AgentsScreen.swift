import Foundation
import Observation
import SwiftUI

/// The Agents page's own state while the frame shows it (AR3): the pill chosen and the question open (ND20), and the writes they
/// start. One per `FrameModel` (`FrameModel.pageState`). Every write goes through the app's one write path (`FrameWrites`:
/// pending, the core call, a toast with Undo, the re-read of `clis.state`), so nothing changes before the core answers.
@MainActor
@Observable
final class AgentsScreenState {
    /// The question ND20 asks before a write: which pinned agent a sixth replaces, or whether to stop tracking a pinned agent.
    enum Question: Equatable, Sendable {
        case replace(String)
        case untrack(String, position: Int)

        var agent: String {
            switch self {
            case .replace(let id), .untrack(let id, _): id
            }
        }
    }

    var filter: AgentsScreenModel.Filter = .all
    var question: Question?

    @ObservationIgnored private weak var frame: FrameModel?

    init(frame: FrameModel? = nil) {
        self.frame = frame
    }

    static func of(_ frame: FrameModel) -> AgentsScreenState {
        frame.pageState(AgentsScreenState.self, page: .agents) { AgentsScreenState(frame: frame) }
    }

    var search: FrameSearch? { frame?.search }

    /// The page's derivation now, from the store (observed).
    func model(home: String = NSHomeDirectory()) -> AgentsScreenModel {
        guard let store = frame?.store else {
            return AgentsScreenModel.make(registry: [], state: nil, sourceState: nil, home: home)
        }
        return AgentsScreenModel.make(registry: store.snapshot.registry, state: store.snapshot.agents,
                                      sourceState: store.states[.agents], home: home)
    }

    /// A write of the list, or an Undo (which may change it), is running: every switch, pin and drag waits, so no press is judged
    /// on the state before it (ND20's questions included).
    var isWriting: Bool {
        guard let writes = frame?.writes else { return false }
        return writes.isPending(FrameWrite.agentsControl) || writes.isUndoing
    }

    // MARK: Presses

    func pressTrack(_ row: AgentsScreenModel.Row, in model: AgentsScreenModel) {
        switch model.trackPress(row.id) {
        case .track: start(.track(row.cli, tracked: true, wasPinned: false))
        case .untrack: start(.track(row.cli, tracked: false, wasPinned: false))
        case .confirmUntrack(let position): question = .untrack(row.id, position: position)
        case .none: break
        }
    }

    func pressPin(_ row: AgentsScreenModel.Row, in model: AgentsScreenModel) {
        switch model.pinPress(row.id) {
        case .pin: start(.pin(row.cli, pinned: true))
        case .chooseReplacement: question = .replace(row.id)
        case .none: break
        }
    }

    func unpin(_ row: AgentsScreenModel.Row) { start(.pin(row.cli, pinned: false)) }

    /// The replace question's answer: `row` takes the place of `replaced`.
    func replace(_ row: AgentsScreenModel.Row, with replaced: AgentsScreenModel.Row) {
        question = nil
        start(.pin(row.cli, pinned: true, replacing: replaced.cli))
    }

    /// The untrack question's answer.
    func confirmUntrack(_ row: AgentsScreenModel.Row) {
        question = nil
        start(.track(row.cli, tracked: false, wasPinned: true))
    }

    func cancelQuestion() { question = nil }

    /// A drop in the pinned order, or VoiceOver's Move up and Move down: one `clis.reorder` when the order changes.
    func reorder(_ ids: [String]?) {
        guard let ids else { return }
        start(.reorder(ids))
    }

    private func start(_ write: FrameWrite) {
        frame?.writes.start(write)
    }
}

/// The Agents region of the redesign's frame (MC-R4; the mock's `agents-config`): the pills and the table on the left, the pinned
/// order and the counts in the right panel, the two questions of ND20 as the frame's dialog.
enum AgentsFrame {
    @MainActor
    static func content(model frame: FrameModel) -> FramePageContent {
        let state = AgentsScreenState.of(frame)
        let model = state.model()
        return FramePageContent(
            subtitle: AgentsPageWording.subtitle,
            help: AgentsPageWording.help,
            searchItems: model.phase == .normal ? AgentsPageWording.searchItems : nil,
            body: AnyView(AgentsScreen(state: state)),
            inspector: AnyView(AgentsPinnedPanel(state: state)),
            inspectorOwnsLayout: true,
            dialog: state.question.map { question in
                FrameDialog(id: "agents.\(question.agent)", cancel: { state.cancelQuestion() }) {
                    AgentsQuestionDialog(state: state, question: question)
                }
            })
    }
}

/// The left side: the five pills and the table of every agent.
struct AgentsScreen: View {
    let state: AgentsScreenState

    var body: some View {
        let model = state.model()
        Group {
            switch model.phase {
            case .loading:
                banner { StatusBanner(.scanning(progress: nil), title: AgentsPageWording.loading) }
            case .failed(let message):
                banner { StatusBanner(.problem(.critical), title: AgentsPageWording.failedTitle, detail: message) }
            case .normal:
                normal(model)
            }
        }
    }

    private func banner<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SpaceRole.step12) { content() }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func normal(_ model: AgentsScreenModel) -> some View {
        let query = state.search?.query ?? FrameSearchQuery("")
        let rows = model.rows(state.filter, query: query)
        return VStack(alignment: .leading, spacing: SpaceRole.step16) {
            // A later read failed: the table is the last one read, and says so.
            if let stale = model.staleFailure {
                StatusBanner(.problem(.attention), title: AgentsPageWording.staleTitle, detail: stale)
            }
            HStack(spacing: SpaceRole.step8) {
                ForEach(AgentsScreenModel.Filter.allCases, id: \.self) { filter in
                    FramePill(title: filter.title, count: NumberWording.count(model.count(filter)), isChosen: state.filter == filter) {
                        state.filter = filter
                    }
                }
            }
            if rows.isEmpty, !query.isEmpty, let search = state.search {
                FrameSearchNoMatch(items: AgentsPageWording.searchItems, search: search)
            } else {
                SpaceVibeScrollView {
                    RowGroup {
                        RowTableHead { head }
                    } content: {
                        ForEach(rows) { row in AgentsTableRow(row: row, model: model, state: state) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var head: some View {
        HStack(spacing: SpaceRole.step12) {
            Text(AgentsPageWording.agentColumn).frame(maxWidth: .infinity, alignment: .leading)
            Text(AgentsPageWording.folderColumn).frame(width: TableColumnWidth.agentFolder, alignment: .leading)
            Text(AgentsPageWording.presenceColumn).frame(width: TableColumnWidth.agentPresence, alignment: .leading)
            Text(AgentsPageWording.trackColumn).frame(width: TableColumnWidth.agentTrack, alignment: .leading)
            Text(AgentsPageWording.pinColumn).frame(width: TableColumnWidth.agentPin, alignment: .trailing)
        }
        .typeRole(.quiet)
        .foregroundStyle(ColorRole.ink3)
        .lineLimit(1)
    }
}

/// One agent of the table: its mark and name, its own skills folder, On this Mac, the Track switch and the Pinned cell. A row
/// opens nothing (the page has no detail): its controls act in place.
private struct AgentsTableRow: View {
    let row: AgentsScreenModel.Row
    let model: AgentsScreenModel
    let state: AgentsScreenState

    var body: some View {
        ItemRow(label: row.spoken, height: .list) {
            HStack(spacing: SpaceRole.step12) {
                HStack(spacing: SpaceRole.step10) {
                    CLILogo(row.identity)
                    MiddleTruncatedText(row.name)
                        .typeRole(row.isFound ? .bodyMedium : .bodyText)
                        .foregroundStyle(row.isFound ? ColorRole.ink : ColorRole.ink3)
                        .help(row.name)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Each cell is a stack, so an empty one (no folder, no switch) still holds its column's width.
                HStack(spacing: 0) {
                    if let folder = row.folder {
                        MiddleTruncatedText(folder).typeRole(.mono).foregroundStyle(ColorRole.ink2).help(folder)
                    }
                }
                .frame(width: TableColumnWidth.agentFolder, alignment: .leading)
                PresenceLabel(text: row.isFound ? AgentsPageWording.found : AgentsPageWording.notFound, isPresent: row.isFound)
                    .frame(width: TableColumnWidth.agentPresence, alignment: .leading)
                HStack(spacing: 0) {
                    // An agent that is not found has no switch (MC-R4 acceptance): there is nothing to track.
                    if row.isFound {
                        FrameSwitch(AgentsPageWording.trackHelp(row.name, isTracked: row.isTracked), isOn: row.isTracked) {
                            state.pressTrack(row, in: model)
                        }
                        .disabled(state.isWriting)
                        .help(AgentsPageWording.trackHelp(row.name, isTracked: row.isTracked))
                    }
                }
                .frame(width: TableColumnWidth.agentTrack, alignment: .leading)
                HStack(spacing: 0) { pinCell }
                    .frame(width: TableColumnWidth.agentPin, alignment: .trailing)
            }
        }
        .help(row.isFound ? "" : AgentsPageWording.notFoundHelp(row.name))
    }

    @ViewBuilder
    private var pinCell: some View {
        switch row.pin {
        case .pinned(let position):
            PanelStatusMark(text: AgentsPageWording.pinnedBadge(position), icon: .pushPin,
                            help: "\(row.name) is pinned \(position)")
        case .pin(let isSuggested):
            Button { state.pressPin(row, in: model) } label: { PushButtonLabel(AgentsPageWording.pin, size: .small) }
                .buttonStyle(PushButtonStyle(isSuggested ? .primary : .control, size: .small))
                .focusEffectDisabled()
                .disabled(state.isWriting)
                .help(AgentsPageWording.pinHelp(row.name, isSuggested: isSuggested))
                .accessibilityLabel(AgentsPageWording.pinHelp(row.name, isSuggested: isSuggested))
        case .trackToPin:
            Text(AgentsPageWording.trackToPin).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
        case .none:
            EmptyView()
        }
    }
}

/// The right panel: the pinned order (drag to reorder, unpin with the cross) and, at the bottom, how many agents are on this Mac.
struct AgentsPinnedPanel: View {
    let state: AgentsScreenState

    var body: some View {
        let model = state.model()
        VStack(alignment: .leading, spacing: 0) {
            SpaceVibeScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PanelSectionHead(title: AgentsPageWording.pinnedOrder,
                                     trailing: model.phase == .normal ? AgentsPageWording.pinnedCount(model.pinned.count, of: model.maxPinned) : nil)
                    if model.phase == .normal, model.pinned.isEmpty {
                        PanelQuietLine(text: AgentsPageWording.nonePinned)
                    }
                    ForEach(Array(model.pinned.enumerated()), id: \.element.id) { index, row in
                        AgentsPinnedRow(row: row, index: index, model: model, state: state)
                    }
                    if !model.pinned.isEmpty {
                        PanelQuietLine(text: AgentsPageWording.reorderNote)
                    }
                }
            }
            if model.phase == .normal {
                PanelDivider()
                PanelSectionHead(title: AgentsPageWording.onThisMac)
                PanelFigureRow(figures: [
                    (AgentsPageWording.found, NumberWording.count(model.foundCount), "of \(model.rows.count)"),
                    ("Tracked", NumberWording.count(model.trackedCount), model.trackedCount == 1 ? "agent" : "agents"),
                    (AgentsPageWording.notFound, NumberWording.count(model.notFoundCount), model.notFoundCount == 1 ? "agent" : "agents"),
                ])
                .padding(.horizontal, SpaceRole.step16)
                .padding(.bottom, SpaceRole.step16)
            }
        }
    }
}

/// One pinned agent: its place, its mark and name, and the cross that unpins it. The whole row drags; a drop on another row
/// takes that row's place. VoiceOver moves it with Move up and Move down.
private struct AgentsPinnedRow: View {
    let row: AgentsScreenModel.Row
    let index: Int
    let model: AgentsScreenModel
    let state: AgentsScreenState

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            Text(NumberWording.count(index + 1)).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
            CLILogo(row.identity)
            MiddleTruncatedText(row.name).typeRole(.bodyText).foregroundStyle(ColorRole.ink).help(row.name)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { state.unpin(row) } label: { SpaceVibeIcon(frame: .x, size: .small) }
                .buttonStyle(PushButtonStyle(.icon, size: .small))
                .focusEffectDisabled()
                .disabled(state.isWriting)
                .help(AgentsPageWording.unpinHelp(row.name))
                .accessibilityLabel(AgentsPageWording.unpinHelp(row.name))
        }
        .padding(.horizontal, SpaceRole.step16)
        .padding(.vertical, SpaceRole.step6)
        .contentShape(Rectangle())
        .reorderDrag(id: row.id, isEnabled: !state.isWriting) { moved in
            guard let order = model.order(moving: moved, onto: row.id) else { return false }
            state.reorder(order)
            return true
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(index + 1), \(row.name)")
        .accessibilityAction(named: "Move up") { state.reorder(model.order(moving: row.id, by: -1)) }
        .accessibilityAction(named: "Move down") { state.reorder(model.order(moving: row.id, by: 1)) }
        .accessibilityAction(named: AgentsPageWording.unpinHelp(row.name)) { state.unpin(row) }
    }
}

/// The two questions of ND20 in the frame's dialog: which pinned agent a sixth replaces (one button per pinned agent), and
/// whether to stop tracking a pinned agent.
private struct AgentsQuestionDialog: View {
    let state: AgentsScreenState
    let question: AgentsScreenState.Question

    var body: some View {
        let model = state.model()
        if let row = model.row(question.agent) {
            switch question {
            case .replace:
                DialogSheet(title: AgentsPageWording.replaceTitle(row.name, max: model.maxPinned), note: AgentsPageWording.replaceNote,
                            isWorking: state.isWriting, cancel: { state.cancelQuestion() }) {
                    EmptyView()
                } confirm: {
                    ForEach(model.pinned) { pinned in
                        Button { state.replace(row, with: pinned) } label: {
                            PushButtonLabel(AgentsPageWording.replaceButton(pinned.name)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PushButtonStyle(.control))
                        .focusEffectDisabled()
                    }
                }
            case .untrack(_, let position):
                DialogSheet(title: AgentsPageWording.untrackTitle(row.name),
                            note: AgentsPageWording.untrackNote(row.name, position: position),
                            isWorking: state.isWriting, cancel: { state.cancelQuestion() }) {
                    EmptyView()
                } confirm: {
                    Button { state.confirmUntrack(row) } label: {
                        Text(AgentsPageWording.untrackButton).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PushButtonStyle(.primary))
                    .focusEffectDisabled()
                }
            }
        }
    }
}
