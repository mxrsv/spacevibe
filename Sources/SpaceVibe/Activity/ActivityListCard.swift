import SwiftUI

/// The list card (`section.card.all-card`, the mock's `sessionsCard` and `failCard`): the Sessions and Failures pills in its
/// head with the quiet caption at the right ("4 live · 1 ended · Updating live"), then the rows grouped by agent, each group
/// led by the agent's tile, name and a caption of its states; the foot names the agents SpaceVibe cannot read yet (Sessions)
/// or the failures' cap (Failures). By state: skeleton rows and the reading foot while the first read runs, the failed card
/// alone, the stale banner over the head ("Not updating"), one quiet sentence when nothing runs or nothing failed.
struct ActivityListCard: View {
    let context: ActivityPageContext
    @Environment(FrameChrome.self) private var chrome
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        ActivityLive(context: context) { data in
            content(data)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .frameListKeys(rows: data.visibleIDs, router: context.model.router, chrome: chrome) { id in
                    if id != nil { context.state.isPanelClosed = false }
                    context.model.router.select(id)
                }
                // Space ticks the selected session, as its checkbox does; Failures has no checkboxes (RD40).
                .onKeyPress(.space) {
                    guard context.preview == nil, let id = data.spaceTicks(context.model.router.route.selection) else { return .ignored }
                    context.state.toggleTick(id)
                    return .handled
                }
                // RD44: the first shown row is selected on opening and whenever the tab or the search hides the selected one
                // (`FrameRouter.keepSelection`). Only once a reading is shown: before the first report the session the glance
                // widget opened (`FrameRoute.session`) must survive. After the panel's × nothing is selected until a row is
                // picked. A shot pins its own selection instead.
                .onChange(of: ActivityFirstRowInput(route: context.model.router.route, rows: data.visibleIDs,
                                                    isReady: !data.isReading && !context.state.isPanelClosed), initial: true) { _, input in
                    guard context.preview == nil, input.isReady else { return }
                    context.model.router.keepSelection(onPage: .activity, among: input.rows)
                }
        }
        .onDisappear { context.state.pageLeft() }
    }

    @ViewBuilder
    private func content(_ data: ActivityPageData) -> some View {
        switch data.phase {
        case .unreadable(let reason):
            ReadFailedCard(title: "Sessions could not be read", reason: reason) {
                CommandButton("Try Again", icon: .arrowClockwise, tone: .primary) { tryAgain() }
            }
        case .reading:
            readingCard(data)
        case .ready:
            if data.input.tab == .sessions && data.isEmpty {
                quietCard(data) { emptySessions }
            } else if data.input.tab == .failures && data.failureCount == 0 {
                quietCard(data) { noFailures }
            } else {
                rowsCard(data)
            }
        }
    }

    // MARK: Cards

    private func rowsCard(_ data: ActivityPageData) -> some View {
        ListCard("") {
            if data.isSearchMiss {
                FrameSearchNoMatch(items: data.searchItems, search: context.model.search)
            }
            switch data.input.tab {
            case .sessions:
                ForEach(Array(data.groups.enumerated()), id: \.element.id) { index, group in
                    ListGroupHead(group.cli.name, isFirst: index == 0, lead: { Self.tile(group.cli) }, trail: {
                        GroupHeadNote(text: group.caption)
                    })
                    ForEach(Array(group.rows.enumerated()), id: \.element.id) { rowIndex, row in
                        sessionRow(row, data: data, hairline: hairline(group.rows.map(\.id), at: rowIndex, data: data))
                    }
                }
            case .failures:
                ForEach(Array(data.failureGroups.enumerated()), id: \.element.id) { index, group in
                    ListGroupHead(group.cli.name, isFirst: index == 0, lead: { Self.tile(group.cli) }, trail: {
                        GroupHeadNote(text: group.caption)
                    })
                    ForEach(Array(group.rows.enumerated()), id: \.element.id) { rowIndex, row in
                        failureRow(row, data: data, hairline: hairline(group.rows.map(\.id), at: rowIndex, data: data))
                    }
                }
            }
        } banner: {
            staleBanner(data)
        } foot: {
            foot(data)
        }
        .headLeading { pills(data) }
        .headTrailing { GroupHeadNote(text: data.headCaption) }
        .hugsRows()
    }

    /// One quiet sentence in place of the rows (`activity-empty`, `activity-failures-empty`), the card as tall as it.
    private func quietCard<Sentence: View>(_ data: ActivityPageData, @ViewBuilder sentence: () -> Sentence) -> some View {
        ListCard("") {
            sentence()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, SpaceRole.step8)
                .padding(.top, SpaceRole.step12)
                .padding(.bottom, SpaceRole.step4)
        } banner: {
            staleBanner(data)
        } foot: {
            foot(data)
        }
        .headLeading { pills(data) }
        .headTrailing { GroupHeadNote(text: data.headCaption) }
        .hugsRows()
    }

    /// The first read (`activity-reading`): pills without counts, each agent's head with a pending note and skeleton rows, the
    /// reading foot.
    private func readingCard(_ data: ActivityPageData) -> some View {
        let clis = data.input.clis.filter(\.supports.logs)
        return ListCard("") {
            ForEach(Array(clis.enumerated()), id: \.element.id) { index, cli in
                ListGroupHead(cli.name, isFirst: index == 0, lead: { Self.tile(CLIIdentity(id: cli.id, name: cli.name)) },
                              trail: { GroupHeadNoteSkeleton() })
                ForEach(0..<(index == 0 ? Self.skeletonRowsFirst : Self.skeletonRowsOther), id: \.self) { row in
                    ListRowSurface("Reading", height: .twoLine, hairlineAbove: row > 0, action: {}) {
                        TwoLineSkeletonColumns(index: index * Self.skeletonRowsFirst + row)
                    }
                    .allowsHitTesting(false)
                }
            }
        } foot: {
            ReadingFoot(step: Self.readingStep)
        }
        .headLeading { pills(data, counts: false) }
        .hugsRows()
    }

    /// Skeleton rows while the first read runs (the mock draws four under the first agent, one under the next).
    static let skeletonRowsFirst = 4
    static let skeletonRowsOther = 1
    /// What the first read reads, named without a path: the folders move with `CLAUDE_CONFIG_DIR` and `CODEX_HOME`, and
    /// Activity reads every agent's sessions, not only Claude Code's (PT-R5).
    static let readingStep = "your agents' sessions"

    // MARK: Parts

    private func pills(_ data: ActivityPageData, counts: Bool = true) -> some View {
        HStack(spacing: SpaceRole.step8) {
            ForEach(ActivityTable.allCases) { table in
                let count = table == .sessions ? data.sessionCount : data.failureCount
                FilterPill(table.title, count: counts ? count : nil, isOn: data.input.tab == table) {
                    context.state.show(table, router: context.model.router)
                }
            }
        }
    }

    @ViewBuilder
    private func staleBanner(_ data: ActivityPageData) -> some View {
        if data.isStale {
            StaleBanner("Showing the last reading. The last refresh failed.") {
                CommandButton("Try Again", icon: .arrowClockwise) { tryAgain() }
            }
        }
    }

    @ViewBuilder
    private func foot(_ data: ActivityPageData) -> some View {
        let text: String? = data.input.tab == .sessions ? data.unsupportedFoot : ActivityPageData.capFoot
        if let text {
            Text(text)
                .typeRole(.quiet)
                .foregroundStyle(ColorRole.ink3)
                .lineLimit(1)
                .padding(.top, SpaceRole.step12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { PanelHairline() }
                .padding(.top, SpaceRole.step8)
        }
    }

    private var emptySessions: some View {
        VStack(alignment: .leading, spacing: SpaceRole.step4) {
            Text("No agent is running").typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
            Text("A session appears here a few seconds after you start Claude Code or Codex in a terminal.")
                .typeRole(.bodyText).foregroundStyle(ColorRole.ink2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var noFailures: some View {
        HStack(alignment: .top, spacing: SpaceRole.step12) {
            FrameGlyph(.checkCircle, side: SizeRole.icon16, ink: ColorRole.stateOk)
            VStack(alignment: .leading, spacing: SpaceRole.step4) {
                Text("No failed commands").typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                Text("A command that exits with an error in a session lands here, newest first.")
                    .typeRole(.bodyText).foregroundStyle(ColorRole.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Rows

    private func isLit(_ id: String, data: ActivityPageData) -> Bool {
        data.input.selection == id || data.input.ticked.contains(id)
    }

    private func hairline(_ ids: [String], at index: Int, data: ActivityPageData) -> Bool {
        RowHairline.above(isFirst: index == 0, isLit: isLit(ids[index], data: data),
                          previousIsLit: index > 0 && isLit(ids[index - 1], data: data))
    }

    private func sessionRow(_ row: ActivitySessionRow, data: ActivityPageData, hairline: Bool) -> some View {
        let isSelected = data.input.selection == row.id
        let isTicked = data.input.ticked.contains(row.id)
        let actions = context.actions(for: row, toasts: toasts)
        let tick = data.input.isSelecting
            ? ListRowSurface<TwoLineRowColumns>.Tick(isChecked: isTicked, isHidden: !data.canStop(row)) { context.state.toggleTick(row.id) }
            : nil
        return ListRowSurface(row.spoken, height: .twoLine, selection: isSelected ? .selected : isTicked ? .ticked : .none,
                              hairlineAbove: hairline, tick: tick, action: { context.select(row.id, chrome: chrome) }) {
            TwoLineRowColumns(mark: row.mark, markHelp: row.stateWord, title: row.session.title, isQuiet: row.session.state == .ended,
                              figure: row.ageCell, sub: row.subLine, word: row.stateWord, wordInk: row.wordInk,
                              isWordRegular: row.isWordRegular)
        }
        .frameRowActions(actions, contextMenuAt: context.preview?.contextMenuID == row.id ? ActivityPreview.contextMenuPoint : nil)
        .frameSelectedRowActions(isSelected ? actions : nil)
    }

    private func failureRow(_ row: ActivityFailureRow, data: ActivityPageData, hairline: Bool) -> some View {
        let isSelected = data.input.selection == row.id
        let actions = context.actions(for: row, toasts: toasts)
        return ListRowSurface(row.spoken, height: .twoLine, selection: isSelected ? .selected : .none, hairlineAbove: hairline,
                              action: { context.select(row.id, chrome: chrome) }) {
            TwoLineRowColumns(mark: .glyph(.warning, .quiet), markHelp: row.isHook ? "Failed Hook" : "Failed command", title: row.title,
                              isMono: true, figure: row.countText, sub: row.subLine, word: row.exitText,
                              wordInk: row.failure.exit == nil ? .quiet : .critical, isWordRegular: true)
        }
        .help(row.subLine.plain.isEmpty ? row.failure.title : "\(row.failure.title)\n\(row.subLine.plain)")
        .frameRowActions(actions)
        .frameSelectedRowActions(isSelected ? actions : nil)
    }

    static func tile(_ cli: CLIIdentity) -> AgentLogoTile {
        AgentLogoTile(cli.name, glyph: EquipFrame.glyph(cli))
    }

    private func tryAgain() { Task { await context.model.store.refresh(force: true) } }
}

/// What Activity's first-row rule watches (RD44): a change in any of these may leave the page without a selected row it shows.
private struct ActivityFirstRowInput: Equatable {
    let route: FrameRoute
    let rows: [String]
    let isReady: Bool
}
