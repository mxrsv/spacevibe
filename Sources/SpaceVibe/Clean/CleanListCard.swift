import SwiftUI

/// The Clean hero row (`heroRow(heroTile('780', 'Can be cleaned', 'MB', …), [Logs, Caches, Equipment])`, mock C4, C12):
/// what can be cleaned in MB, the same figure the sidebar shows, then the three kinds. Empty: the hero alone (C12). Pending
/// blocks while the sizes are measured.
struct CleanHeroRow: View {
    let page: CleanPage
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let short = chrome.windowHeight > 0 && chrome.windowHeight < FrameRole.compactBelowHeight
        let compact = chrome.windowWidth < FrameRole.compactBelowWidth
        HeroTileRow(form: .at(windowWidth: chrome.windowWidth)) {
            HeroFigureTile(value: page.heroValue, label: "Can be cleaned", unit: page.heroValue == nil ? "" : "MB", sub: page.heroSub,
                           short: short)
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
        if page.tiles.indices.contains(index) {
            let tile = page.tiles[index]
            StatFigureTile(icon: tile.icon, label: tile.kind.title, value: tile.value, unit: tile.value == nil ? "" : "MB", sub: tile.sub,
                           compactSides: compact, hidesSub: short)
        }
    }
}

/// The Clean list column (`section.card.all-card`, mock C1 to C12): the card head "Equipment, logs and caches" with the log
/// age dropdown, the three groups (head with count and total in MB, mock S104), the sized rows, and the foot naming the
/// agents the scan does not cover (C11). By state: skeleton sizes and the measuring foot while the first scan runs, the
/// failed card alone, the bands over the list, one quiet sentence when nothing is left (C12). The page reads `clean.scan`
/// when it opens, never on the frame's timer.
struct CleanListCard: View {
    let page: CleanPage
    let selection: String?
    let state: CleanPageState
    let actions: CleanActions
    /// A shot draws fixed data and reads nothing.
    var measuresOnOpen = true

    @Environment(FrameChrome.self) private var chrome
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        let actions = actions.using(toasts)
        content(actions)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .frameListKeys(rows: page.order, router: actions.model.router, chrome: chrome) { actions.select($0) }
            // RD44: the first row is selected on opening and whenever the search or a removal hides the selected one; after
            // the panel's × nothing is selected until a row is picked. Select mode shows the review instead.
            .frameFirstRowSelection(page: .clean, rows: state.isPanelClosed || page.isSelecting ? [] : page.order,
                                    router: actions.model.router) { actions.select($0) }
            .onKeyPress(.space) { actions.toggleFocused(actions.model.router.route.selection ?? chrome.keyboardRow) ? .handled : .ignored }
            // A row that became locked or read-only loses its tick for good (it never comes back when the lock ends).
            .onChange(of: page.tickable, initial: true) { state.keepTicks(page.tickable) }
            .task { if measuresOnOpen { await actions.measure() } }
    }

    @ViewBuilder
    private func content(_ actions: CleanActions) -> some View {
        if page.phase == .failed {
            ReadFailedCard(title: "Clean could not measure", reason: page.banners.first?.text ?? "") {
                CommandButton("Try Again", icon: .arrowClockwise, tone: .primary) { actions.tryAgain() }
            }
        } else if page.isEmpty {
            emptyCard(actions)
        } else {
            rowsCard(actions)
        }
    }

    /// Nothing to clean (mock C12, `clean-empty`): one quiet sentence and the foot, the card as tall as they are.
    private func emptyCard(_ actions: CleanActions) -> some View {
        ListCard("") {
            Text(CleanPage.emptyLine)
                .typeRole(.pageText)
                .foregroundStyle(ColorRole.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, SpaceRole.step8)
                .padding(.top, SpaceRole.step6)
                .padding(.bottom, SpaceRole.step20)
        } banner: {
            banners(actions)
        } foot: {
            foot
        }
        .hugsRows()
    }

    private func rowsCard(_ actions: CleanActions) -> some View {
        ListCard(CleanPage.listTitle) {
            if page.isSearchMiss {
                FrameSearchNoMatch(items: "items", search: actions.model.search)
            }
            ForEach(Array(page.groups.enumerated()), id: \.element.id) { index, group in
                ListGroupHead(group.kind.title, count: NumberWording.count(group.count), isFirst: index == 0) {
                    if let total = group.total {
                        GroupHeadNote(text: total, kind: .total).help(group.kind.destination)
                    } else {
                        SkeletonBlock(width: FigureListRole.totalPendingWidth, height: PendingRole.skeletonTaskNameHeight,
                                      corner: .radius(PendingRole.skeletonLineCorner))
                    }
                }
                ForEach(Array(group.rows.enumerated()), id: \.element.id) { rowIndex, row in
                    rowView(row, hairline: hairline(group.rows, at: rowIndex), actions: actions)
                }
                ForEach(0..<group.skeletons, id: \.self) { skeleton in
                    ListRowSurface("Measuring", hairlineAbove: skeleton > 0 || !group.rows.isEmpty, action: {}) {
                        RankedSkeletonColumns(index: skeleton, agents: 1)
                    }
                    .allowsHitTesting(false)
                }
            }
        } banner: {
            banners(actions)
        } foot: {
            foot
        }
        .headControl { CleanAgePicker(page: page, state: state, actions: actions) }
    }

    @ViewBuilder
    private func banners(_ actions: CleanActions) -> some View {
        ForEach(Array(page.banners.enumerated()), id: \.offset) { _, banner in
            StaleBanner(banner.text) {
                if case .rescanFailed = banner {
                    // A later scan failed: only `clean.scan` again, and "Measured again" once it answers.
                    CommandButton("Scan Again", icon: .arrowClockwise) { actions.scanAgain() }
                } else if banner.retries {
                    CommandButton("Try Again", icon: .arrowClockwise) { actions.tryAgain() }
                }
            }
        }
    }

    @ViewBuilder
    private var foot: some View {
        if page.phase == .measuring {
            ReadingFoot(step: "sizes of logs and caches", verb: "Measuring")
        } else if let line = page.notSupportedLine {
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

    /// A row draws its hairline above unless it is the first of its group, or it or the row above is lit.
    private func hairline(_ rows: [CleanRowModel], at index: Int) -> Bool {
        RowHairline.above(isFirst: index == 0, isLit: isLit(rows[index].id), previousIsLit: index > 0 && isLit(rows[index - 1].id))
    }

    private func isLit(_ id: String) -> Bool {
        page.isSelecting ? page.ticked.contains(id) : selection == id
    }

    private func rowView(_ row: CleanRowModel, hairline: Bool, actions: CleanActions) -> some View {
        let selecting = page.isSelecting
        let isTicked = selecting && page.ticked.contains(row.id)
        let isSelected = !selecting && selection == row.id
        let tick = selecting ? ListRowSurface<SizedRowColumns>.Tick(isChecked: isTicked, isDisabled: !row.isOpen) {
            state.toggle(row.id)
        } : nil
        return ListRowSurface(row.spoken, selection: isTicked ? .ticked : isSelected ? .selected : .none, hairlineAbove: hairline,
                              tick: tick, action: {
                                  actions.press(row)
                                  if !selecting {
                                      chrome.pointerSelected()
                                      chrome.openInspector()
                                  }
                              }) {
            SizedRowColumns(icon: row.kind.icon, kindWord: row.kind.word, name: row.title, isMono: row.isMono, marker: row.marker,
                            markerHelp: row.markerHelp, strip: Self.strip(row), middle: row.middle, size: row.size, isDimmed: row.isDimmed)
        }
    }

    /// The row's agent tiles: who has the item, or whose logs or cache it is.
    static func strip(_ row: CleanRowModel) -> [AgentLogoStrip.Entry] {
        row.agents.map { AgentLogoStrip.Entry(name: $0.name, glyph: EquipFrame.glyph(CLIIdentity(id: $0.id, name: $0.name)), presence: .installed) }
    }
}

/// The log age at the right of the list card's head (`drop('Logs older than 30 days')`, mock C3): 30, 90 or 180 days, for
/// every agent's logs. A fact of the store, so the hero, the tiles and the sidebar follow it.
struct CleanAgePicker: View {
    let page: CleanPage
    let state: CleanPageState
    let actions: CleanActions

    var body: some View {
        @Bindable var state = state
        DropdownPill("Logs older than \(page.logAge) days") { state.isAgeMenuOpen.toggle() }
            .disabled(page.phase == .moving)
            .help("Choose how old a session log must be to be listed")
            .accessibilityLabel("Log age")
            .anchoredOverlay(isPresented: state.isAgeMenuOpen, id: "clean.logAge", placement: .menu(.trailing), onOutsideTap: { state.isAgeMenuOpen = false }) {
                MenuPanel(heading: "Logs older than",
                          entries: CleanPlan.logAges.map { MenuPanelEntry(id: String($0), title: "\($0) days", isChosen: $0 == page.logAge) },
                          pick: { id in if let days = Int(id) { actions.setAge(days) } },
                          close: { state.isAgeMenuOpen = false })
            }
    }
}
