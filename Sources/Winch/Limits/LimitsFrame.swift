import SwiftUI

/// The Limits page of the dark mock (PT-R4; `src/pages/limits.mjs`, mock L1 to L9): the hero row, the list card grouped by
/// agent, and the right panel for the selected Window. No filter row and no header button (the mock draws none; D69: no
/// Refresh). Every part draws one `LimitsPage`, so a shot and the live page are the same views.
struct LimitsActions {
    var select: (String) -> Void = { _ in }
    /// The panel's ×: back to the Window that needs you.
    var close: () -> Void = {}
    var copyInstallCommand: () -> Void = {}
    var tryAgain: () -> Void = {}
    var isRetrying = false
}

/// The hero row (`heroRow(heroTile(…), [tileB(…) x3])`, mock L6): the share left of the Window that needs you, then
/// Windows, Next reset and Unmeasurable. Pending blocks while the first read runs.
struct LimitsHeroRow: View {
    let page: LimitsPage
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let short = chrome.windowHeight > 0 && chrome.windowHeight < FrameRole.compactBelowHeight
        let compact = chrome.windowWidth < FrameRole.compactBelowWidth
        HeroTileRow(form: .at(windowWidth: chrome.windowWidth)) {
            if let hero = page.hero {
                HeroFigureTile(value: hero.value, label: hero.label, unit: hero.agent, sub: hero.sub, tone: hero.tone, short: short)
            } else {
                HeroFigureTile(value: nil, label: "Left", unit: "", sub: "Reading windows", short: short)
            }
        } first: {
            tile(.limits, "Windows", page.windows, compact: compact, short: short)
        } second: {
            tile(.clock, "Next reset", page.nextReset, compact: compact, short: short)
        } third: {
            tile(.circleDashed, "Unmeasurable", page.unmeasurableTile, compact: compact, short: short)
        }
    }

    private func tile(_ icon: FrameIcon, _ label: String, _ tile: LimitsPage.Tile, compact: Bool, short: Bool) -> some View {
        StatFigureTile(icon: icon, label: label, value: tile.value, unit: tile.unit, sub: tile.sub, tone: tile.tone,
                       compactSides: compact, hidesSub: short)
    }
}

/// The list card (`.all-card` "Windows · by agent" with the meter's key, mock L2 to L4): one group head per agent with its
/// tile and, at the right, the plan, the reading's age and its source; one 56 pt row per Window; the Unmeasurable line at
/// the foot. As tall as its rows. Reading: skeleton rows and the reading foot; failed: the failed card alone; stale: the
/// banner over the card head.
struct LimitsListCard: View {
    let page: LimitsPage
    let now: Date
    let selection: String?
    var search: FrameSearch?
    var actions = LimitsActions()

    var body: some View {
        switch page.phase {
        case .failed(let message):
            ReadFailedCard(title: "Limits could not be read", reason: message) {
                CommandButton("Try Again", icon: .arrowClockwise, tone: .primary, isLoading: actions.isRetrying) { actions.tryAgain() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        case .reading:
            ListCard("Windows · by agent") {
                ForEach(Array(page.groups.enumerated()), id: \.element.id) { index, group in
                    ListGroupHead(group.name, isFirst: index == 0, lead: { LimitsFrame.tile(group) }, trail: { GroupHeadNoteSkeleton() })
                    ForEach(0..<LimitsFrame.skeletonRows, id: \.self) { row in
                        ListRowSurface("Reading", height: .twoLine, hairlineAbove: row > 0, action: {}) {
                            PaceSkeletonRowColumns(index: index * LimitsFrame.skeletonRows + row)
                        }
                        .allowsHitTesting(false)
                    }
                }
            } foot: {
                ReadingFoot(step: "limit records")
            }
            .headTrailing { PaceMeterKey() }
            .hugsRows()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        case .read:
            rowsCard
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private var rowsCard: some View {
        let groups = page.groups(matching: search?.query ?? FrameSearchQuery(""))
        let shownSelection = page.panelRow(selection: selection)?.id
        return ListCard("Windows · by agent") {
            if groups.isEmpty, let search, !search.query.isEmpty {
                FrameSearchNoMatch(items: "windows", search: search)
            }
            ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                ListGroupHead(group.name, isFirst: index == 0, lead: { LimitsFrame.tile(group) }, trail: {
                    if let note = group.note { GroupHeadNote(text: note) }
                })
                groupBody(group, selected: shownSelection)
            }
            if !page.unmeasurable.isEmpty, search?.query.isEmpty ?? true {
                UnmeasurableAgentsLine(entries: page.unmeasurable.map(LimitsFrame.entry), title: "Unmeasurable", text: page.unmeasurableText)
            }
        } banner: {
            if page.isStale {
                StaleBanner("Showing the last reading. The last refresh failed.") {
                    CommandButton("Try Again", icon: .arrowClockwise, isLoading: actions.isRetrying) { actions.tryAgain() }
                }
            }
        }
        .headTrailing { PaceMeterKey() }
        .hugsRows()
    }

    @ViewBuilder
    private func groupBody(_ group: LimitsPage.Group, selected: String?) -> some View {
        switch group.body {
        case .rows(let rows):
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                let isLit = row.id == selected
                let previousLit = index > 0 && rows[index - 1].id == selected
                ListRowSurface(row.spoken(now: now), height: .twoLine, selection: isLit ? .selected : .none,
                               hairlineAbove: RowHairline.above(isFirst: index == 0, isLit: isLit, previousIsLit: previousLit),
                               action: { actions.select(row.id) }) {
                    LimitsFrame.columns(row, now: now)
                }
            }
        case .reading:
            EmptyView()
        case .noSnapshot:
            ListGroupNote(LimitsPage.noSnapshotText) {
                CommandButton("Copy Install Command", icon: .copy) { actions.copyInstallCommand() }
            }
        case .unreadable:
            ListGroupNote(LimitsPage.unreadableText(group.name)) {
                CommandButton("Try Again", icon: .arrowClockwise, isLoading: actions.isRetrying) { actions.tryAgain() }
            }
        case .note(let text):
            ListGroupNote(text) { EmptyView() }
        }
    }
}

/// The right panel (`detail`, mock L1, L7): the Window's title and sub-line with the × back to the Window that needs you,
/// its figures, the big pace meter with the verdict, then the window's length and the reading. While the first read runs:
/// the pending sections. Nothing selectable: an empty card.
struct LimitsPanel: View {
    let page: LimitsPage
    let now: Date
    let selection: String?
    var actions = LimitsActions()
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        switch page.phase {
        case .failed:
            Color.clear
        case .reading:
            RightPanel(scrolls: true, isSheet: isSheet) {
                PanelPendingTitle()
                PanelPendingStatsRow(labels: ["Left", "Time left", "Resets in"])
                VStack(alignment: .leading, spacing: 0) {
                    PaceSectionHead(title: "Pace", showsKey: false)
                    PaceBigMeter(leftShare: nil, timeLeftShare: nil, tone: .stale)
                    PanelPendingLine()
                }
            }
        case .read:
            if let row = page.panelRow(selection: selection) {
                detail(row)
            } else {
                RightPanel(scrolls: true, isSheet: isSheet) {
                    PageEmptyState(icon: .limits, title: "No Window measured", text: page.unmeasurableText)
                }
            }
        }
    }

    private func detail(_ row: LimitsPage.Row) -> some View {
        let facts = LimitsPanelFacts(row, now: now)
        return RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: .limits, title: facts.title, subLine: facts.subLine, close: { actions.close() })
            PanelStatsRow(stats: facts.stats)
            VStack(alignment: .leading, spacing: 0) {
                PaceSectionHead(title: "Pace")
                PaceBigMeter(leftShare: row.left.map { $0 / 100 }, timeLeftShare: LimitsFrame.tick(row), tone: row.judgement.tone)
                PaceVerdict(badge: facts.badge, tone: facts.badgeTone, icon: facts.badgeIcon, text: facts.verdict)
            }
            PanelFactList(facts: facts.facts)
        }
    }
}

enum LimitsFrame {
    /// Skeleton rows per agent while the first read runs (the mock draws two).
    static let skeletonRows = 2

    /// The tick stays inside the track's end (the mock's `Math.min(98, w.tl)`).
    static let tickCap = 98.0

    /// 0 to 1: the share of time left as the tick draws it; nil without a length or past the reset.
    static func tick(_ row: LimitsPage.Row) -> Double? {
        row.timeLeft.map { min(tickCap, $0) / 100 }
    }

    static func columns(_ row: LimitsPage.Row, now: Date) -> PaceWindowRowColumns {
        PaceWindowRowColumns(glyph: row.glyph?.icon, glyphHelp: row.glyph?.help ?? "", name: row.name, word: row.word(now: now),
                             share: row.share, isShareQuiet: row.judgement == .old || row.judgement == .passed,
                             leftShare: (row.left ?? 0) / 100, timeLeftShare: tick(row), tone: row.judgement.tone,
                             reset: row.reset(at: now))
    }

    static func glyph(_ id: String, name: String) -> AgentTileGlyph {
        CoreLimitsCLI(rawValue: id).map(AgentTileGlyph.mark) ?? .letter(of: name)
    }

    static func tile(_ group: LimitsPage.Group) -> AgentLogoTile {
        AgentLogoTile(group.name, glyph: glyph(group.cliID, name: group.name))
    }

    static func entry(_ cli: CoreRegistryCLI) -> AgentLogoStrip.Entry {
        AgentLogoStrip.Entry(name: cli.name, glyph: glyph(cli.id, name: cli.name), presence: .neutral)
    }
}
