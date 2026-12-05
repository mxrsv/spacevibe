import Observation
import SwiftUI

/// The Agents page's own view state (AR3: never in the store): the filter pill that is on. One per `FrameModel`.
@MainActor
@Observable
final class AgentsPageState {
    var filter: AgentsFilter = .all

    static func of(_ model: FrameModel) -> AgentsPageState {
        model.pageState(AgentsPageState.self) { AgentsPageState() }
    }
}

/// Every press on the Agents page. Track and pin go through `CLIPreferences` exactly as Settings › CLIs does (RB-R8, RD55):
/// the same refusals in the error toast, the same note when a second pin moved with the press. No core write.
@MainActor
struct AgentsActions {
    let preferences: CLIPreferences
    let registry: [CoreRegistryCLI]
    let folders: [CoreReadersFolder]?
    let toast: (String, ToastTone) -> Void
    let tryAgain: () -> Void

    private var installed: Set<String>? { CLIPreferences.installedForBalance(folders) }

    func setTracked(_ row: AgentsRow) {
        if let refusal = preferences.setShown(!row.isTracked, for: row.id, in: registry) {
            toast(SettingsCLIRow.refusal(refusal, name: row.cli.name), .danger)
        }
    }

    func setPinned(_ isPinned: Bool, _ row: AgentsRow) {
        let change = preferences.changePin(isPinned, for: row.id, in: registry, installed: installed)
        if let refusal = change.refusal {
            toast(SettingsCLIRow.refusal(refusal, name: row.cli.name), .danger)
        } else if let note = SettingsCLIRow.pinNote(change, registry: registry) {
            // A second pin moved with this one (RD55): said in place, so the change is never silent.
            toast(note, .info)
        }
    }
}

extension FramePageContent {
    /// The Agents region (PT-R4, mock D33, the dark mock's `src/pages/agents-config.mjs`): the hero row, the filter pills,
    /// the table in the wide list column and the Pinned order panel. A shot passes `fixed` inputs and its own preferences.
    @MainActor
    static func agents(model: FrameModel, fixed: AgentsInputs? = nil, preferences: CLIPreferences? = nil) -> FramePageContent {
        let preferences = preferences ?? model.store.cliPreferences ?? .shared
        let inputs = fixed ?? .live(model.store)
        let page = AgentsPage(inputs, preferences: preferences)
        let state = AgentsPageState.of(model)
        let store = model.store
        let actions = AgentsActions(preferences: preferences, registry: inputs.registry, folders: inputs.folders,
                                    toast: { _, _ in }, tryAgain: { Task { await store.reread([.registry]) } })
        if case .failed = page.phase {
            // The registry failed with nothing read before: the failed card alone (mock S74).
            return FramePageContent(body: AnyView(AgentsFailedCard(page: page, actions: actions)))
        }
        return FramePageContent(
            filters: AnyView(AgentsFilterPills(page: page, state: state)),
            hero: AnyView(AgentsHeroRow(page: page)),
            searchItems: "agents",
            body: AnyView(AgentsTable(page: page, state: state, search: model.search, actions: actions)),
            inspector: AnyView(AgentsPanel(page: page, actions: actions)),
            ownsPanel: true,
            // The pins panel has no sheet below 1100 wide (mock S96).
            panelIsIdle: true)
    }
}

/// Hands the actions the window's toast center (the frame's `FrameToastHost` shows it).
private struct WithToasts<Content: View>: View {
    let actions: AgentsActions
    @ViewBuilder let content: (AgentsActions) -> Content
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        content(AgentsActions(preferences: actions.preferences, registry: actions.registry, folders: actions.folders,
                              toast: { toasts.show($0, tone: $1) }, tryAgain: actions.tryAgain))
    }
}

/// The hero row (`heroRow(heroTile(found, 'Found', 'of 10', …), [Tracked, Pinned, Not found])`): pending blocks while the
/// registry or the readers map is read.
struct AgentsHeroRow: View {
    let page: AgentsPage
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let short = chrome.windowHeight > 0 && chrome.windowHeight < FrameRole.compactBelowHeight
        let compact = chrome.windowWidth < FrameRole.compactBelowWidth
        let ready = page.phase == .ready
        HeroTileRow(form: .at(windowWidth: chrome.windowWidth)) {
            HeroFigureTile(value: ready ? page.heroValue : nil, label: "Found", unit: ready ? page.heroUnit : "", sub: AgentsPage.heroSub,
                           short: short)
        } first: {
            StatFigureTile(icon: .activity, label: "Tracked", value: page.trackedValue, unit: AgentsPage.agentsUnit(page.trackedValue),
                           sub: "Read by SpaceVibe", compactSides: compact, hidesSub: short)
        } second: {
            StatFigureTile(icon: .pushPin, label: "Pinned", value: ready ? NumberWording.count(page.pins.count) : nil,
                           unit: "of \(CLIPreferences.maxPins)", sub: "Compared in Balance", compactSides: compact, hidesSub: short)
        } third: {
            StatFigureTile(icon: .minus, label: "Not found", value: ready ? page.notFoundValue : nil,
                           unit: AgentsPage.agentsUnit(page.notFoundValue), sub: "No folders on this Mac", compactSides: compact,
                           hidesSub: short)
        }
    }
}

/// The filter row (`pill('All · 10', true)` …): one pill on at a time. A count the page does not know yet is left out.
struct AgentsFilterPills: View {
    let page: AgentsPage
    let state: AgentsPageState

    var body: some View {
        ForEach(AgentsFilter.allCases) { filter in
            FilterPill(filter.title, count: page.phase == .ready ? page.count(filter) : nil, isOn: state.filter == filter) {
                state.filter = filter
            }
        }
        Spacer(minLength: 0)
    }
}

/// The table (`section.table.cfg`): the header row, then one row per agent the filter and the search leave. While the
/// registry reads, two skeleton rows and the reading foot.
struct AgentsTable: View {
    let page: AgentsPage
    let state: AgentsPageState
    let search: FrameSearch
    let actions: AgentsActions

    var body: some View {
        WithToasts(actions: actions) { actions in
            DataTableCard {
                DataTableRow(.header) {
                    AgentsColumns(agent: { Text("Agent") }, folder: { Text("Skills folder") }, found: { Text("On this Mac") },
                                  track: { Text("Track") }, pin: { Text("Pinned") })
                }
                content(actions)
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func content(_ actions: AgentsActions) -> some View {
        if page.phase == .reading {
            ForEach(0..<2, id: \.self) { _ in
                DataTableRow {
                    AgentsColumns(agent: { SkeletonBlock(height: PendingRole.skeletonTaskNameHeight) }, folder: { EmptyView() },
                                  found: { FoundMark(state: .reading) }, track: { EmptyView() }, pin: { EmptyView() })
                }
            }
            ReadingFoot(step: "the agents SpaceVibe knows")
        } else {
            let rows = page.shown(state.filter, query: search.query)
            if rows.isEmpty, !search.query.isEmpty {
                FrameSearchNoMatch(items: "agents", search: search)
            } else if rows.isEmpty {
                ListFootNote("No agents are \(state.filter.title.lowercased()).")
            } else {
                ForEach(rows) { row in AgentsTableRow(row: row, actions: actions) }
            }
        }
    }
}

/// The table's five columns (`minmax(0,1fr) 188px 92px 48px 92px`), one view for the header and the rows.
private struct AgentsColumns<Agent: View, Folder: View, Found: View, Track: View, Pin: View>: View {
    @ViewBuilder let agent: () -> Agent
    @ViewBuilder let folder: () -> Folder
    @ViewBuilder let found: () -> Found
    @ViewBuilder let track: () -> Track
    @ViewBuilder let pin: () -> Pin

    var body: some View {
        agent().frame(maxWidth: .infinity, alignment: .leading)
        cell(TableColumnWidth.agentFolder, .leading, folder)
        cell(TableColumnWidth.agentFound, .leading, found)
        cell(TableColumnWidth.agentTrack, .leading, track)
        cell(TableColumnWidth.agentPin, .trailing, pin)
    }

    /// A fixed column that keeps its width when its cell is empty (a not found agent's folder, an agent Balance cannot pin),
    /// so the columns of every row line up.
    private func cell<Cell: View>(_ width: CGFloat, _ alignment: Alignment, _ content: () -> Cell) -> some View {
        Color.clear.frame(width: width).overlay(alignment: alignment) { content() }
    }
}

/// One agent (`.tr`): logo tile and name, its folder in monospace, found, the track switch, the pin badge or Pin. A not
/// found agent's name is quieter and its folder cell empty (`.tr.off`).
private struct AgentsTableRow: View {
    let row: AgentsRow
    let actions: AgentsActions

    var body: some View {
        DataTableRow {
            AgentsColumns(agent: {
                HStack(spacing: SpaceRole.step8) {
                    AgentLogoTile(row.cli.name, glyph: EquipFrame.glyph(row.cli))
                    Text(row.cli.name)
                        .foregroundStyle(row.found == .notFound ? ColorRole.ink2 : ColorRole.ink)
                        .truncationMode(.tail)
                }
            }, folder: {
                if let folder = row.folder {
                    Text(folder).typeRole(.mono).foregroundStyle(ColorRole.ink2).truncationMode(.middle).help(folder)
                }
            }, found: {
                FoundMark(state: row.found)
            }, track: {
                TrackSwitch("Track \(row.cli.name)", isOn: row.isTracked, isDisabled: !row.canChangeTrack) { actions.setTracked(row) }
                    .help(row.canChangeTrack ? (row.isTracked ? "Tracked: its rows show on every page" : "Not tracked")
                        : "\(row.cli.name) is the only agent tracked; one stays tracked")
            }, pin: {
                pin
            })
        }
    }

    @ViewBuilder private var pin: some View {
        if let number = row.pinNumber {
            ToneBadge("Pinned \(number)", tone: .violet, icon: .pushPin)
                .help("Balance compares \(row.cli.name); unpin it in Pinned order")
        } else if row.canBalance {
            CommandButton("Pin", size: .small) { actions.setPinned(true, row) }
                .disabled(!row.canPin)
                .help(row.pinHelp)
        }
    }
}

/// The panel (`panel([card-head 'Pinned order' · '5 of 5', ol.pins, p.fine])`): the pinned agents in order, each with its
/// number, logo, name and × to unpin; the note under them. No drag: the pins keep the registry's order (gap, see the spec).
struct AgentsPanel: View {
    let page: AgentsPage
    let actions: AgentsActions

    var body: some View {
        WithToasts(actions: actions) { actions in
            RightPanel(scrolls: true) {
                VStack(alignment: .leading, spacing: 0) {
                    PanelListHead(title: AgentsPage.pinsTitle, count: page.phase == .ready ? page.pinsCount : nil)
                    if page.pins.isEmpty {
                        PanelProse(page.phase == .ready ? AgentsPage.noPins : "Reading the agents\u{2026}")
                    } else {
                        ForEach(Array(page.pins.enumerated()), id: \.element.id) { index, row in
                            AgentsPinRow(number: index + 1, name: row.cli.name, glyph: EquipFrame.glyph(row.cli), isFirst: index == 0) {
                                actions.setPinned(false, row)
                            }
                        }
                    }
                    PanelFine(AgentsPage.pinsNote)
                }
            }
        }
    }
}

/// The registry could not be read with nothing read before (mock S74): one card, Try Again reads it again.
struct AgentsFailedCard: View {
    let page: AgentsPage
    let actions: AgentsActions

    var body: some View {
        let reason: String = if case .failed(let sentence) = page.phase { sentence } else { "" }
        ReadFailedCard(title: "Agents could not be read", reason: reason) {
            CommandButton("Try Again", icon: .arrowClockwise, tone: .primary) { actions.tryAgain() }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
