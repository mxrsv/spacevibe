import SwiftUI

/// Layer 2 part B of the dark-mock port (PT-R2): figures, filters, agent tiles and lists, every state, on the window ground.
/// Compare with the mock's `skills-c`, `skills-c-select`, `states-controls`, `limits`, `agents-config` and `inbox` shots.
/// Synthetic data only; the agents are the two the core reports (PT-R5).
struct MockPartsBSpecimen: View {
    static let width: CGFloat = 1440

    private static let claude = AgentTileGlyph.mark(.claude)
    private static let codex = AgentTileGlyph.mark(.codex)

    private static func strip(_ claude: AgentLogoTile.Presence, _ codex: AgentLogoTile.Presence) -> AgentLogoStrip {
        AgentLogoStrip(entries: [
            .init(name: "Claude Code", glyph: Self.claude, presence: claude),
            .init(name: "Codex", glyph: Self.codex, presence: codex),
        ])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpaceRole.step24) {
            section("Hero row · 584 list column (1440)") {
                HeroTileRow(form: .listColumn(FrameRole.listColumnWidth)) {
                    HeroFigureTile(value: "14", label: "Installed", unit: "skills", sub: "Across 2 agents")
                } first: {
                    StatFigureTile(icon: .activity, label: "In use", value: "9", unit: "of 14", sub: "4 never used")
                } second: {
                    StatFigureTile(icon: .moon, label: "Never used", value: "4", unit: "skills", sub: "2 ready to decide")
                } third: {
                    StatFigureTile(icon: .copyPlus, label: "Worth adding", value: "3", unit: "skills", sub: "Missing somewhere", tone: .violet)
                }
            }
            section("Hero row · pending (scanning, S83) · hero tones amber, violet, red") {
                HeroTileRow(form: .listColumn(FrameRole.listColumnWidth)) {
                    HeroFigureTile(value: nil, label: "Installed", unit: " ", sub: "Counting skills")
                } first: {
                    StatFigureTile(icon: .activity, label: "In use", value: nil, unit: "", sub: "Waiting")
                } second: {
                    StatFigureTile(icon: .moon, label: "Never used", value: nil, unit: "", sub: "Waiting")
                } third: {
                    StatFigureTile(icon: .copyPlus, label: "Worth adding", value: nil, unit: "", sub: "Waiting")
                }
                HStack(alignment: .top, spacing: FrameRole.splitGap) {
                    HeroFigureTile(value: "77%", label: "Left · weekly window", unit: "Claude Code", sub: "Behind pace · resets in 6d 4h", tone: .amber)
                    HeroFigureTile(value: "12", label: "Need you", unit: "findings", sub: "Worth adding: 3", tone: .violet)
                    HeroFigureTile(value: "2", label: "Failures", unit: "hooks", sub: "Exit 1 in the last day", tone: .red)
                }
            }
            section("Hero row · 520 list column (below 1360) · stat tiles 12 at the sides, long label and sub-line cut") {
                HeroTileRow(form: .listColumn(FrameRole.listColumnWidthCompact)) {
                    HeroFigureTile(value: "780", label: "Megabytes to clean", unit: "MB", sub: "Logs, caches and old sessions")
                } first: {
                    StatFigureTile(icon: .trash, label: "Clean up these files before they grow", value: "5", unit: "items",
                                   sub: "2 dead · 3 never ran · 1 more that is long", compactSides: true)
                } second: {
                    StatFigureTile(icon: .rules, label: "Control", value: "4", unit: "findings", sub: "2 hooks · 2 rules", tone: .amber, compactSides: true)
                } third: {
                    StatFigureTile(icon: .limits, label: "Watch", value: "2", unit: "findings", sub: "1 window · 1 waiting", tone: .red, compactSides: true)
                }
                .frame(width: 960)
            }
            section("Hero row · spanning (below 1100: hero 2fr, tiles 1fr) · short window (below 700 high: 44 pt hero, no sub-lines)") {
                HeroTileRow(form: .spanning) {
                    HeroFigureTile(value: "14", label: "Installed across every agent you pinned", unit: "skills",
                                   sub: "Across 2 agents, with a long sub-line that cuts", short: true)
                } first: {
                    StatFigureTile(icon: .activity, label: "In use", value: "9", unit: "of 14", sub: "4 never used", compactSides: true, hidesSub: true)
                } second: {
                    StatFigureTile(icon: .moon, label: "Never used", value: "4", unit: "skills", sub: "2 ready", compactSides: true, hidesSub: true)
                } third: {
                    StatFigureTile(icon: .copyPlus, label: "Worth adding", value: "3", unit: "skills", sub: "Missing", tone: .violet,
                                   compactSides: true, hidesSub: true)
                }
                .frame(width: 720)
            }
            HStack(alignment: .top, spacing: SpaceRole.step32) {
                section("Filter pills · rest, hover, on, on hovered · dropdown rest, hover") {
                    HStack(spacing: SpaceRole.step8) {
                        FilterPill("All", count: 14, isOn: true) {}
                        FilterPill("In use", count: 9, isOn: false) {}
                        FilterPill("In use", count: 9, isOn: false) {}.specimen(.hover)
                        FilterPill("Worth adding", count: 3, isOn: true) {}.specimen(.hover)
                        DropdownPill("All agents") {}
                        DropdownPill("All agents") {}.specimen(.hover)
                    }
                }
                section("Badges · amber, violet, green, red, grey, with and without icon") {
                    HStack(spacing: SpaceRole.step8) {
                        ToneBadge("Too new", tone: .amber, icon: .clock)
                        ToneBadge("Pinned 1", tone: .violet, icon: .pushPin)
                        ToneBadge("Ok", tone: .green)
                        ToneBadge("Failed", tone: .red, icon: .warning)
                        ToneBadge("Open only", tone: .grey, icon: .lockSimple)
                        ToneBadge("Behind pace", tone: .amber)
                    }
                }
            }
            section("Agent logo tiles · installed, missing, neutral, worth adding · marks and letter fallback · strips") {
                HStack(spacing: SpaceRole.step24) {
                    ForEach(AgentLogoTile.Presence.allCases, id: \.self) { presence in
                        HStack(spacing: SpaceRole.step8) {
                            AgentLogoTile("Claude Code", glyph: Self.claude, presence: presence)
                            AgentLogoTile("Codex", glyph: Self.codex, presence: presence)
                            AgentLogoTile("Antigravity CLI", glyph: .letter(of: "Antigravity CLI"), presence: presence)
                            Text(String(describing: presence)).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
                        }
                    }
                    Self.strip(.installed, .installed)
                    Self.strip(.installed, .missing)
                    Self.strip(.installed, .worthAdding)
                    Self.strip(.missing, .missing)
                }
            }
            HStack(alignment: .top, spacing: SpaceRole.step16) {
                skillsList
                selectList
            }
            HStack(alignment: .top, spacing: SpaceRole.step16) {
                groupedList
                limitsList
            }
            HStack(alignment: .top, spacing: SpaceRole.step16) {
                agentsTable
                section("Pace meter · big form (panel), tones") {
                    VStack(alignment: .leading, spacing: SpaceRole.step16) {
                        ForEach(PaceTone.allCases, id: \.self) { tone in
                            HStack(spacing: SpaceRole.step12) {
                                PaceMeter(leftShare: 0.77, timeLeftShare: 0.88, tone: tone, big: true).frame(width: 360)
                                Text(String(describing: tone)).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
                            }
                        }
                    }
                    .padding(SpaceRole.step20)
                    .background(ColorRole.groupSurface, in: CornerRoleShape(.radius(RadiusRole.step14)))
                }
            }
        }
        .padding(SpaceRole.step32)
        .frame(width: Self.width, alignment: .topLeading)
        .background(ColorRole.canvasSurface)
    }

    // MARK: Lists

    private struct SkillRow {
        let name: String
        let count: Int?
        var marker: FrameIcon?
        var claude = AgentLogoTile.Presence.installed
        var codex = AgentLogoTile.Presence.installed
        var selection = ListRowSelection.none
        var hover = false
        var disabled = false
    }

    private static let skills: [SkillRow] = [
        SkillRow(name: "lint-fixer", count: 67, selection: .selected),
        SkillRow(name: "commit-helper", count: 43),
        SkillRow(name: "test-scaffold", count: 36, codex: .worthAdding),
        SkillRow(name: "tidy-imports", count: 27, hover: true),
        SkillRow(name: "review-pr", count: 24, codex: .worthAdding),
        SkillRow(name: "screenshot-diff", count: 11, claude: .missing),
        SkillRow(name: "pdf-extract", count: 0),
        SkillRow(name: "changelog-writer-for-monorepos-with-conventional-commits", count: 0, codex: .missing),
        SkillRow(name: "release-notes", count: 0, marker: .clock),
        SkillRow(name: "brand-voice", count: 0, marker: .lockSimple, codex: .missing),
        SkillRow(name: "checkout-flows", count: nil, marker: .lockSimple, codex: .missing),
        SkillRow(name: "disabled-row", count: 4, disabled: true),
    ]

    private func rankedRow(_ row: SkillRow, index: Int, rows: [SkillRow], tick: ListRowSurface<AnyView>.Tick? = nil) -> some View {
        let lit = { (r: SkillRow) in r.selection.isLit || r.hover }
        let usage = UsageShare(count: row.count)
        return ListRowSurface(row.name, selection: row.selection, isDisabled: row.disabled,
                              hairlineAbove: RowHairline.above(isFirst: index == 0, isLit: lit(row), previousIsLit: index > 0 && lit(rows[index - 1])),
                              tick: tick, action: {}) {
            AnyView(RankedRowColumns(rank: usage.isIdle ? nil : index + 1, name: row.name, marker: row.marker,
                                     markerHelp: row.marker == .clock ? "Added in the last 7 days" : "From a plugin, open only",
                                     usage: usage, largest: 67) {
                Self.strip(row.claude, row.codex)
            })
        }
        .specimen(row.hover ? .hover : [])
    }

    private var skillsList: some View {
        section("Ranked list card · selected rank 1, medals, hover (4), idle, unknown, long name, markers, disabled") {
            ListCard("All skills · most used first", caption: "Sessions · last 24 days") {
                ForEach(Array(Self.skills.enumerated()), id: \.offset) { index, row in
                    rankedRow(row, index: index, rows: Self.skills)
                }
            }
            .frame(width: FrameRole.listColumnWidth, height: 560)
        }
    }

    private static let picked: [SkillRow] = [
        SkillRow(name: "lint-fixer", count: 67, selection: .ticked),
        SkillRow(name: "commit-helper", count: 43),
        SkillRow(name: "test-scaffold", count: 36, selection: .ticked),
        SkillRow(name: "tidy-imports", count: 27),
        SkillRow(name: "pdf-extract", count: 0, selection: .ticked),
        SkillRow(name: "brand-voice", count: 0, marker: .lockSimple, codex: .missing),
        SkillRow(name: "checkout-flows", count: nil, marker: .lockSimple, codex: .missing),
    ]

    private var selectList: some View {
        section("Select mode · ticked rows (no ring), unticked, plugin items (disabled box) · compact bottom fade") {
            ListCard("All skills · most used first", caption: "Sessions · last 24 days") {
                ForEach(Array(Self.picked.enumerated()), id: \.offset) { index, row in
                    rankedRow(row, index: index, rows: Self.picked,
                              tick: .init(isChecked: row.selection == .ticked, isDisabled: row.marker == .lockSimple, toggle: {}))
                }
            }
            .frame(width: FrameRole.listColumnWidthCompact, height: 300)
            .environment(\.isCompactWindow, true)
        }
    }

    private var groupedList: some View {
        section("Group heads · first (32), with glyph and count, caption, total, agent tile lead") {
            ListCard("Needs you · by job") {
                ListGroupHead("Clean up", count: "5", isFirst: true) {
                    FrameGlyph(.warning, side: SizeRole.icon16, ink: ColorRole.stateCritical)
                } trail: {
                    GroupHeadNote(text: "2 dead · 3 never ran")
                }
                ListRowSurface("old-dotfiles/notify.sh", hairlineAbove: false, action: {}) {
                    Text("old-dotfiles/notify.sh").typeRole(.mono).foregroundStyle(ColorRole.ink)
                    Spacer(minLength: 0)
                    Text("Dead").typeRole(.bodyText).foregroundStyle(ColorRole.ink2)
                }
                ListRowSurface("tools/tsc-watch.sh", action: {}) {
                    Text("tools/tsc-watch.sh").typeRole(.mono).foregroundStyle(ColorRole.ink)
                    Spacer(minLength: 0)
                    Text("Dead").typeRole(.bodyText).foregroundStyle(ColorRole.ink2)
                }
                ListGroupHead("Logs", count: "3") {
                    FrameGlyph(.info, side: SizeRole.icon16, ink: ColorRole.ink3)
                } trail: {
                    GroupHeadNote(text: "412 MB", kind: .total)
                }
                ListRowSurface("session logs", hairlineAbove: false, action: {}) {
                    Text("Session logs").typeRole(.bodyText).foregroundStyle(ColorRole.ink)
                    Spacer(minLength: 0)
                    FigureText("412 MB", role: .bodyMedium).foregroundStyle(ColorRole.ink)
                }
                ListGroupHead("Codex", lead: {
                    AgentLogoTile("Codex", glyph: Self.codex)
                }, trail: {
                    GroupHeadNote(text: "Pro plan · read 11 min ago")
                })
            }
            .frame(width: FrameRole.listColumnWidth, height: 300)
        }
    }

    private struct Window {
        let name: String
        let left: Double
        let time: Double
        var stale = false
        var selection = ListRowSelection.none
        var hover = false
    }

    private static let windows: [Window] = [
        Window(name: "5-hour", left: 0.64, time: 0.43),
        Window(name: "Weekly", left: 0.77, time: 0.88, selection: .selected),
        Window(name: "Monthly", left: 0.71, time: 0.16, hover: true),
        Window(name: "Daily", left: 0.04, time: 0.5),
        Window(name: "Stale", left: 0.66, time: 0.6, stale: true),
    ]

    private var limitsList: some View {
        section("Limits 56 pt rows with a pace meter · on pace, behind (selected), on pace (hover), over, stale") {
            ListCard("Windows · by agent") {
                ListGroupHead("Claude Code", isFirst: true, lead: {
                    AgentLogoTile("Claude Code", glyph: Self.claude)
                }, trail: {
                    GroupHeadNote(text: "Read 4 min ago · status line")
                })
                ForEach(Array(Self.windows.enumerated()), id: \.offset) { index, window in
                    let tone = PaceTone.judge(leftShare: window.left, timeLeftShare: window.time, isStale: window.stale)
                    let lit = window.selection.isLit || window.hover
                    let previousLit = index > 0 && (Self.windows[index - 1].selection.isLit || Self.windows[index - 1].hover)
                    ListRowSurface(window.name, height: .twoLine, selection: window.selection,
                                   hairlineAbove: RowHairline.above(isFirst: index == 0, isLit: lit, previousIsLit: previousLit), action: {}) {
                        VStack(alignment: .leading, spacing: SpaceRole.step8) {
                            HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step8) {
                                Text(window.name).typeRole(.bodyText).foregroundStyle(ColorRole.ink)
                                if tone == .behind { Text("Behind pace").typeRole(.quiet).foregroundStyle(ColorRole.stateAttention) }
                                Spacer(minLength: 0)
                                FigureText("\(Int(window.left * 100))%", role: window.stale ? .bodyText : .bodyMedium)
                                    .foregroundStyle(window.stale ? ColorRole.ink3 : ColorRole.ink)
                            }
                            PaceMeter(leftShare: window.left, timeLeftShare: window.time, tone: tone)
                                .padding(.trailing, 128)
                        }
                    }
                    .specimen(window.hover ? .hover : [])
                }
            }
            .frame(width: FrameRole.listColumnWidth, height: 380)
        }
    }

    private var agentsTable: some View {
        section("Table rows · header, track switch on, off, disabled, pinned badge") {
            VStack(spacing: 0) {
                DataTableRow(.header) { cells("Agent", "Skills folder", "Track", "Pinned") }
                DataTableRow {
                    HStack(spacing: SpaceRole.step8) { AgentLogoTile("Claude Code", glyph: Self.claude); Text("Claude Code") }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("~/.claude/skills").typeRole(.mono).foregroundStyle(ColorRole.ink2).frame(width: 188, alignment: .leading)
                    TrackSwitch("Track Claude Code", isOn: true) {}.frame(width: 48, alignment: .leading)
                    ToneBadge("Pinned 1", tone: .violet, icon: .pushPin).frame(width: 92, alignment: .trailing)
                }
                DataTableRow {
                    HStack(spacing: SpaceRole.step8) { AgentLogoTile("Codex", glyph: Self.codex); Text("Codex") }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("~/.codex/skills").typeRole(.mono).foregroundStyle(ColorRole.ink2).frame(width: 188, alignment: .leading)
                    TrackSwitch("Track Codex", isOn: false) {}.frame(width: 48, alignment: .leading)
                    Text("Track to pin").foregroundStyle(ColorRole.ink2).frame(width: 92, alignment: .trailing)
                }
                DataTableRow {
                    HStack(spacing: SpaceRole.step8) { AgentLogoTile("Droid", glyph: .letter(of: "Droid")); Text("Droid") }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("").frame(width: 188)
                    TrackSwitch("Track Droid", isOn: false, isDisabled: true) {}.frame(width: 48, alignment: .leading)
                    Text("").frame(width: 92)
                }
            }
            .padding(.horizontal, SpaceRole.step6)
            .padding(.vertical, SpaceRole.step4)
            .background(ColorRole.groupSurface, in: CornerRoleShape(.radius(RadiusRole.step14)))
            .overlay(CornerRoleShape(.radius(RadiusRole.step14)).strokeBorder(ColorRole.hairline, lineWidth: StrokeRole.hairline))
            .frame(width: FrameRole.agentsListWidth)
        }
    }

    @ViewBuilder private func cells(_ agent: String, _ folder: String, _ track: String, _ pinned: String) -> some View {
        Text(agent).frame(maxWidth: .infinity, alignment: .leading)
        Text(folder).frame(width: 188, alignment: .leading)
        Text(track).frame(width: 48, alignment: .leading)
        Text(pinned).frame(width: 92, alignment: .trailing)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SpaceRole.step12) {
            Text(title).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
            content()
        }
    }
}
