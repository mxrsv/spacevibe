import SwiftUI

/// Part C of the dark mock's components (PT-R2): the right panel, the pending and failure parts and the overlays, each in
/// every state the mock draws, on the window ground. Shot key `parts-c` (`ShotRenderer`), written as `parts-c-dark.png`;
/// compare with the mock's out/skills-c*.png, states-*.png, overlay-*.png and compact-inbox-sheet.png. Buttons, logo tiles,
/// rank tiles, strips and badges are other parts' components: the stand-ins at the end of this file only fill the slots.
struct MockPartsCSpecimen: View {
    static let shotScreen = "parts-c"

    /// The mock's panel at 1440 wide (`minmax(0,1fr)` beside the 584 list) and its height under the hero row and filters.
    private static let panelWidth: CGFloat = 536
    private static let panelHeight: CGFloat = 625

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            Text("Parts C · right panel, pending and failure states, overlays")
                .typeRole(.pageTitle)
                .foregroundStyle(ColorRole.ink)
            panels
            compact
            pending
            overlays
        }
        .padding(24)
        .frame(width: ShotRenderer.size.width, alignment: .topLeading)
        .background(ColorRole.canvasSurface)
    }

    // MARK: Right panel

    private var panels: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top, spacing: 16) {
                Specimen("Selected, agent block (skills-c): kind tile, rank tile, close, stats, copies in amber, – when no count") {
                    selectedPanel.frame(width: Self.panelWidth, height: Self.panelHeight)
                }
                Specimen("Nothing selected, task lists (skills-c-idle): heads with counts, buttons, badges, See all") {
                    idlePanel.frame(width: Self.panelWidth, height: Self.panelHeight)
                }
            }
            HStack(alignment: .top, spacing: 16) {
                Specimen("Removal review (skills-c-select): no kind tile, task rows with ×, amber note, text buttons only") {
                    reviewPanel.frame(width: Self.panelWidth, height: Self.panelHeight)
                }
                Specimen("Never used, with prose, three stats, missing agents with Add, a path source, no split") {
                    unusedPanel.frame(width: Self.panelWidth, height: Self.panelHeight)
                }
            }
        }
    }

    private var selectedPanel: some View {
        RightPanel {
            PanelTitleSection(icon: .skills, title: "lint-fixer", subLine: "Skill · most used · editable", close: {}) {
                StandInRank(rank: 1)
            }
            VStack(alignment: .leading, spacing: 0) {
                PanelStatsRow(stats: [
                    PanelStat(label: "Sessions · last 24 days", figure: "67", unit: "sessions"),
                    PanelStat(label: "Available in", figure: "5", unit: "of 5 agents"),
                ])
                PanelAgentHead(trailing: "Sessions")
                PanelAgentRow(name: "Claude Code", source: .text("own folder"), usage: .sessions(40, top: 40)) {
                    StandInLogo("CC")
                } action: { StandInTrash() }
                PanelAgentRow(name: "Codex", source: .text("own folder"), usage: .sessions(27, top: 40)) {
                    StandInLogo("C")
                } action: { StandInTrash() }
                PanelAgentRow(name: "Antigravity CLI", source: .text("own folder"), usage: .unknown) {
                    StandInLogo("A")
                } action: { StandInTrash() }
                PanelAgentRow(name: "Cursor CLI", source: .copies(3), usage: .unknown) {
                    StandInLogo("Cu")
                } action: { StandInTrash() }
                PanelAgentRow(name: "OpenCode", source: .copies(2), usage: .unknown) {
                    StandInLogo("O")
                } action: { StandInTrash() }
            }
        } actions: {
            PanelActionGroup {
                StandInButton("Open SKILL.md", icon: .fileText, kind: .primary)
            } trailing: {
                StandInIconButton(.folderOpen)
                StandInIconButton(.trash)
            }
        }
    }

    private var idlePanel: some View {
        RightPanel {
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Never used", count: "4 skills")
                PanelTaskList {
                    PanelTaskRow(name: "pdf-extract") { StandInSubLine(text: "added 41 days ago") } trailing: {
                        StandInButton("Keep"); StandInButton("Remove")
                    }
                    PanelTaskRow(name: FrameSpecimenData.longName) { StandInSubLine(text: "added 63 days ago", faded: [1]) } trailing: {
                        StandInButton("Keep"); StandInButton("Remove")
                    }
                    PanelTaskRow(name: "release-notes") { StandInSubLine(text: "added 2 hours ago") } trailing: {
                        StandInBadge("Too new", icon: .clock)
                    }
                    PanelTaskRow(name: "brand-voice") { StandInSubLine(text: nil, faded: [2, 3, 4]) } trailing: {
                        StandInBadge("Open only", icon: .lockSimple)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Worth adding", count: "3 of 9 missing somewhere")
                PanelTaskList {
                    ForEach([("test-scaffold", "36 sessions"), ("tidy-imports", "27 sessions"), ("review-pr", "24 sessions")], id: \.0) { name, count in
                        PanelTaskRow(name: name) { StandInSubLine(text: count, worth: [1, 2]) } trailing: {
                            StandInButton("Add To", icon: .plus, caret: true)
                        }
                    }
                }
                PanelSeeAllRow(text: "See all 9 skills that are missing somewhere") {}
            }
        }
    }

    private var reviewPanel: some View {
        RightPanel {
            PanelTitleSection(icon: nil, title: "Review removal", subLine: "2 skills selected")
            PanelTaskList {
                PanelTaskRow(name: "pdf-extract") { StandInSubLine(text: "2 folders · 4 agents read them") } trailing: {
                    StandInIconButton(.x)
                }
                PanelTaskRow(name: "changelog-writer-for-monorepos-with-conventional-commits") {
                    StandInSubLine(text: "1 folder · 3 agents read it", faded: [1])
                } trailing: {
                    StandInIconButton(.x)
                }
            }
            PanelNote(text: "3 folders go to SpaceVibe's own trash for 30 days. Every agent that reads them loses the skill, also Cursor CLI and OpenCode. ⌘Z brings them back.")
        } actions: {
            PanelActionGroup {
                StandInButton("Remove 3 Folders", icon: .trash, kind: .primary)
                StandInButton("Cancel")
            }
        }
    }

    private var unusedPanel: some View {
        RightPanel {
            PanelTitleSection(icon: .skills, title: "pdf-extract", subLine: "Skill · never used · editable", close: {})
            PanelProse("Pulls text, tables and form fields out of PDF files and hands them to the agent as clean Markdown. Triggers when a prompt names a PDF, a scanned form or a table to extract, and writes the result next to the source file.")
            VStack(alignment: .leading, spacing: 0) {
                PanelStatsRow(stats: [
                    PanelStat(label: "Sessions · last 24 days", figure: "0", unit: "sessions"),
                    PanelStat(label: "Available in", figure: "3", unit: "of 5 agents"),
                    PanelStat(label: "Added", figure: "41", unit: "days ago"),
                ])
                PanelAgentHead()
                PanelAgentRow(name: "Claude Code", source: .text("own folder")) { StandInLogo("CC") } action: { StandInTrash() }
                PanelAgentRow(name: "Codex", isMissing: true) { StandInLogo("C", missing: true) } action: { StandInAdd(worth: false) }
                PanelAgentRow(name: "Antigravity CLI", isMissing: true) { StandInLogo("A", missing: true) } action: { StandInAdd(worth: true) }
                PanelAgentRow(name: "Cursor CLI", source: .path("~/.agents/skills")) { StandInLogo("Cu") }
                PanelAgentRow(name: "OpenCode", source: .text("from a plugin")) { StandInLogo("O") }
            }
        } actions: {
            PanelActionGroup {
                StandInButton("Remove 2 Folders", icon: .trash, kind: .primary)
                StandInButton("Keep", icon: .bookmark)
            } trailing: {
                StandInIconButton(.fileText)
                StandInIconButton(.folderOpen)
            }
        }
    }

    // MARK: Compact

    private var compact: some View {
        HStack(alignment: .top, spacing: 16) {
            Specimen("Compact: the panel scrolls inside its card, the action group stays (460 × 360)") {
                RightPanel(scrolls: true) {
                    PanelTitleSection(icon: .hooks, title: "old-dotfiles/notify.sh", isCode: true, subLine: "Hook · Stop · dead · global", close: {})
                    PanelProse("The script this hook points at no longer exists, so it can never run. Removing it takes the entry out of the settings file; ⌘Z brings it back.")
                    PanelStatsRow(stats: [PanelStat(label: "Runs", figure: "0", unit: "runs"), PanelStat(label: "Errors", figure: "0", unit: "errors")])
                    PanelProse("Lives in ~/.claude/settings.json under hooks.Stop.")
                } actions: {
                    PanelActionGroup {
                        StandInButton("Remove Hook", icon: .trash, kind: .primary)
                        StandInButton("Keep", icon: .bookmark)
                    } trailing: {
                        StandInIconButton(.folderOpen)
                    }
                }
                .frame(width: 460, height: 360)
            }
            Specimen("Below 1100 wide: the panel is a sheet from the right over the dimmed list (compact-inbox-sheet)") {
                ZStack {
                    StandInListCard(rows: 7)
                    PanelSheet {
                        RightPanel(scrolls: true, isSheet: true) {
                            PanelTitleSection(icon: .hooks, title: "old-dotfiles/notify.sh", isCode: true, subLine: "Hook · Stop · dead · global", close: {})
                            PanelProse("The script this hook points at no longer exists, so it can never run. Removing it takes the entry out of the settings file; ⌘Z brings it back.")
                            PanelStatsRow(stats: [PanelStat(label: "Runs", figure: "0", unit: "runs"), PanelStat(label: "Errors", figure: "0", unit: "errors")])
                        } actions: {
                            PanelActionGroup {
                                StandInButton("Remove Hook", icon: .trash, kind: .primary)
                                StandInButton("Keep", icon: .bookmark)
                            } trailing: {
                                StandInIconButton(.folderOpen)
                            }
                        }
                    }
                }
                .frame(width: 836, height: 360)
            }
        }
    }

    // MARK: Pending and failure

    private var pending: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top, spacing: 16) {
                Specimen("Scanning (states-scanning): skeleton rows and the reading foot") {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text("All skills").typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                            Spacer()
                            Text("Sessions · last 24 days").typeRole(.quiet).foregroundStyle(ColorRole.ink3)
                        }
                        .padding(.bottom, 8)
                        ForEach([150, 118, 132, 96, 140], id: \.self) { width in
                            HStack(spacing: 12) {
                                SkeletonBlock(width: 24, height: 22)
                                SkeletonBlock(width: CGFloat(width), height: 11, corner: .capsule)
                                Spacer()
                                HStack(spacing: 4) { ForEach(0..<5, id: \.self) { _ in SkeletonBlock(width: 20, height: 20) } }
                                SkeletonBlock(width: 84, height: 4, corner: .capsule)
                                SkeletonBlock(width: 18, height: 11, corner: .capsule)
                            }
                            .frame(height: 40)
                            .overlay(alignment: .top) { PanelHairline() }
                        }
                        Spacer(minLength: 16)
                        ReadingFoot(path: "~/.codex/skills", step: ReadingFootText.agentStep(2, of: 5))
                    }
                    .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 16)
                    .frame(width: 584, height: 330, alignment: .topLeading)
                    .edgedCard(fill: ColorRole.groupSurface, edge: ColorRole.hairline, radius: RadiusRole.step14)
                }
                Specimen("Scanning panel, the hero's pending block, pending dots (sidebar counts)") {
                    VStack(alignment: .leading, spacing: 16) {
                        RightPanel {
                            VStack(alignment: .leading, spacing: 0) {
                                PanelListHead(title: "Never used")
                                PanelTaskList {
                                    ForEach([128, 104, 142], id: \.self) { width in
                                        VStack(alignment: .leading, spacing: 4) {
                                            SkeletonBlock(width: CGFloat(width), height: 12, corner: .capsule)
                                            SkeletonBlock(width: 150, height: 10, corner: .capsule)
                                        }
                                    }
                                }
                            }
                        }
                        .frame(width: Self.panelWidth, height: 170)
                        HStack(spacing: 24) {
                            SkeletonBlock(width: 64, height: 50, corner: .radius(RadiusRole.step14))
                            ForEach(["Inbox", "Skills", "Hooks"], id: \.self) { name in
                                HStack(spacing: 12) {
                                    Text(name).typeRole(.pageText).foregroundStyle(ColorRole.ink2)
                                    PendingDot()
                                }
                                .frame(width: 110, alignment: .leading)
                            }
                        }
                    }
                }
            }
            HStack(alignment: .top, spacing: 16) {
                Specimen("Failed to read (states-failed): one card, one sentence, one filled Try Again") {
                    ReadFailedCard(title: "Skills could not be read", path: "~/.claude/skills", reason: "could not be read: permission denied.") {
                        StandInButton("Try Again", icon: .arrowClockwise, kind: .primary, large: true)
                    }
                    .frame(width: 584)
                }
                Specimen("Stale (states-stale): the banner at the top of the list card") {
                    VStack(alignment: .leading, spacing: 0) {
                        StaleBanner("Showing the reading from 12 min ago. The last refresh failed.") {
                            StandInButton("Try Again", icon: .arrowClockwise)
                        }
                        HStack {
                            Text("All skills · most used first").typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                            Spacer()
                            Text("Sessions · last 24 days").typeRole(.quiet).foregroundStyle(ColorRole.ink3)
                        }
                        StandInListRows(rows: 3)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 16)
                    .frame(width: 584)
                    .edgedCard(fill: ColorRole.groupSurface, edge: ColorRole.hairline, radius: RadiusRole.step14)
                }
            }
        }
    }

    // MARK: Overlays

    private var overlays: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top, spacing: 16) {
                Specimen("Toasts (overlay-undo, overlay-toast-partial): done with Undo, partial with Details, refused, no action") {
                    VStack(alignment: .leading, spacing: 12) {
                        ToastCard(title: "Removed skill pdf-extract from Claude Code and Codex",
                                  lines: ["Kept in SpaceVibe's trash for up to 30 days"], shortcut: "⌘Z", dismiss: {}) {
                            StandInButton("Undo", icon: .arrowCounterClockwise)
                        }
                        ToastCard(tone: .partial, title: "Moved 5 of 6 items to the macOS Trash",
                                  lines: ["Claude Code caches stayed in place: a session is still open.",
                                          "Nothing was deleted. The 5 that moved can be undone with ⌘Z."], dismiss: {}) {
                            StandInButton("Details", icon: .info)
                        }
                        ToastCard(tone: .refused, title: "Nothing changed",
                                  lines: ["~/.claude/settings.json changed since SpaceVibe read it."], dismiss: {}) {
                            StandInButton("Reload", icon: .arrowClockwise)
                        }
                        ToastCard(title: "Stopped pid 48211", dismiss: {})
                    }
                    .frame(width: 584, alignment: .leading)
                }
                Specimen("Menus (overlay-menu, overlay-context): picked, highlighted, counts, caption, shortcuts, destructive, disabled") {
                    HStack(alignment: .top, spacing: 16) {
                        MenuCard {
                            MenuCardRow("All Agents", trailing: .check, isPicked: true) {}
                            MenuCardSeparator()
                            MenuCardRow("Claude Code", trailing: .count("13 skills"), action: {}) { StandInLogo("CC") }
                            MenuCardRow("Codex", trailing: .count("11 skills"), isHighlighted: true, action: {}) { StandInLogo("C") }
                            MenuCardRow("Antigravity CLI", trailing: .count("6 skills"), action: {}) { StandInLogo("A") }
                            MenuCardRow("Cursor CLI", trailing: .count("12 skills"), action: {}) { StandInLogo("Cu") }
                            MenuCardRow("OpenCode", trailing: .count("11 skills"), action: {}) { StandInLogo("O") }
                            MenuCardSeparator()
                            MenuCardCaption("Tracked, not pinned")
                            MenuCardRow("Copilot CLI", action: {}) { StandInLogo("Co") }
                        }
                        MenuCard(width: OverlayRole.contextMenuMinWidth) {
                            MenuCardRow("Show Terminal", icon: .terminalWindow, trailing: .shortcut("⇧⌘T"), isHighlighted: true) {}
                            MenuCardRow("Copy Session ID", icon: .copy) {}
                            MenuCardRow("Reveal in Finder", icon: .folderOpen, isEnabled: false) {}
                            MenuCardSeparator()
                            MenuCardRow("Stop…", icon: .square, trailing: .shortcut("S"), isDestructive: true) {}
                        }
                    }
                }
            }
            Specimen("Confirmation over the scrim (overlay-stop): title names the target, consequence with the pid, Cancel default, Stop red") {
                ConfirmCardOverlay(cancel: {}) {
                    ConfirmCard(title: "Stop “Fix flaky checkout test”?",
                                target: .init(name: "Claude Code", lead: "payments-web", detail: "running 14 min"),
                                consequence: "Sends SIGTERM to pid 48211. Unsaved work in that session may be lost. This cannot be undone.",
                                emphasis: "48211",
                                note: "SpaceVibe checks that the pid still belongs to this session before it sends anything.") {
                        StandInLogo("CC")
                    } buttons: {
                        StandInButton("Cancel", hovered: true)
                        StandInButton("Stop Session", icon: .square, kind: .danger)
                    }
                }
                .frame(width: 1392, height: 380)
                .background(StandInListCard(rows: 8).padding(16))
            }
        }
    }

    /// The specimen as the shot draws it (`ShotRenderer`, key `parts-c`).
    static func shot() -> some View {
        MockPartsCSpecimen()
            .spaceVibeRoot(appearance: AppearanceStore(forced: .dark), toasts: ToastCenter(announce: false))
            .frameLookRoot(forced: .solid)
    }
}

// MARK: - Specimen frame

private struct Specimen<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(2).frame(maxWidth: 680, alignment: .leading)
            content
        }
    }
}

// MARK: - Stand-ins for other parts' components (buttons: part A; logo tiles, rank tiles, strips, badges: part B)

private enum StandInKind { case primary, secondary, danger }

private struct StandInButton: View {
    let label: String
    var icon: FrameIcon?
    var kind: StandInKind = .secondary
    var caret = false
    var large = false
    var hovered = false

    init(_ label: String, icon: FrameIcon? = nil, kind: StandInKind = .secondary, caret: Bool = false, large: Bool = false,
         hovered: Bool = false) {
        self.label = label
        self.icon = icon
        self.kind = kind
        self.caret = caret
        self.large = large
        self.hovered = hovered
    }

    private var fill: Color {
        switch kind {
        case .primary: ColorRole.primaryAction
        case .secondary: hovered ? ColorRole.raisedSurface : ColorRole.groupSurface
        case .danger: ColorRole.criticalBadgeFill
        }
    }

    private var ink: Color {
        switch kind {
        case .primary: ColorRole.onPrimaryAction
        case .secondary: ColorRole.ink
        case .danger: ColorRole.stateCritical
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            if let icon { FrameGlyph(icon, side: SizeRole.icon14, ink: kind == .secondary ? ColorRole.ink2 : ink) }
            Text(label).typeRole(large ? .pageText : .bodyMedium).foregroundStyle(ink)
            if caret { FrameGlyph(.caretDown, side: SizeRole.icon12, ink: ColorRole.ink3) }
        }
        .padding(.horizontal, large ? 16 : 12)
        .frame(height: large ? 40 : 32)
        .background(RoundedRectangle(cornerRadius: large ? 10 : 8).fill(fill))
        .overlay(RoundedRectangle(cornerRadius: large ? 10 : 8)
            .strokeBorder(kind == .secondary ? (hovered ? ColorRole.hoverBorder : ColorRole.controlBorder) : fill, lineWidth: 1))
    }
}

private struct StandInIconButton: View {
    let icon: FrameIcon

    init(_ icon: FrameIcon) { self.icon = icon }

    var body: some View {
        FrameGlyph(icon, side: SizeRole.icon16, ink: ColorRole.ink2)
            .frame(width: 32, height: 32)
            .background(RoundedRectangle(cornerRadius: 8).fill(ColorRole.groupSurface))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorRole.controlBorder, lineWidth: 1))
    }
}

private struct StandInLogo: View {
    let letters: String
    var missing = false
    var worth = false

    init(_ letters: String, missing: Bool = false, worth: Bool = false) {
        self.letters = letters
        self.missing = missing
        self.worth = worth
    }

    var body: some View {
        Text(letters.prefix(1))
            .typeRole(.quietMedium)
            .foregroundStyle(worth ? ColorRole.suggestInk : missing ? ColorRole.ink3 : ColorRole.ink)
            .frame(width: 20, height: 20)
            .background(RoundedRectangle(cornerRadius: 6).fill(worth ? ColorRole.worthFill : missing ? .clear : ColorRole.installedAgentTileFill))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(worth ? ColorRole.worthRing : .clear, style: StrokeStyle(lineWidth: 1, dash: [2, 2])))
    }
}

private struct StandInRank: View {
    let rank: Int

    var body: some View {
        Text("\(rank)")
            .typeRole(.quietMedium)
            .foregroundStyle(rank == 1 ? ColorRole.rankGoldInk : ColorRole.ink2)
            .frame(width: 24, height: 24)
            .background(RoundedRectangle(cornerRadius: 6).fill(rank == 1 ? ColorRole.rankGoldFill : ColorRole.raisedSurface))
    }
}

private struct StandInTrash: View {
    var body: some View { FrameGlyph(.trash, side: SizeRole.icon14, ink: ColorRole.ink3) }
}

private struct StandInAdd: View {
    let worth: Bool

    var body: some View {
        HStack(spacing: 4) {
            FrameGlyph(.plus, side: SizeRole.icon12)
            Text("Add").typeRole(.quietMedium)
        }
        .foregroundStyle(worth ? ColorRole.suggestInk : ColorRole.ink2)
        .padding(.leading, 6).padding(.trailing, 8)
        .frame(height: 24)
        .overlay(RoundedRectangle(cornerRadius: 6)
            .strokeBorder(worth ? ColorRole.addDash : ColorRole.plainAddDash, style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
    }
}

private struct StandInBadge: View {
    let label: String
    let icon: FrameIcon

    init(_ label: String, icon: FrameIcon) {
        self.label = label
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: 4) {
            FrameGlyph(icon, side: SizeRole.icon12)
            Text(label).typeRole(.quietMedium)
        }
        .foregroundStyle(ColorRole.ink2)
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(RoundedRectangle(cornerRadius: 6).fill(ColorRole.raisedSurface))
    }
}

/// A task row's sub-line: the five-tile strip, then a short value.
private struct StandInSubLine: View {
    let text: String?
    var faded: Set<Int> = []
    var worth: Set<Int> = []

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 3) {
                ForEach(Array(["CC", "C", "A", "Cu", "O"].enumerated()), id: \.offset) { index, letters in
                    StandInLogo(letters, missing: faded.contains(index), worth: worth.contains(index))
                }
            }
            if let text { Text(text) }
        }
    }
}

private struct StandInListRows: View {
    let rows: Int

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { index in
                HStack(spacing: 12) {
                    StandInRank(rank: index + 2)
                    Text(["commit-helper", "test-scaffold", "tidy-imports", "review-pr", "screenshot-diff", "db-seed", "api-docs", "sql-explain"][index % 8])
                        .typeRole(.bodyText).foregroundStyle(ColorRole.ink)
                    Spacer()
                    Text("\(43 - index * 5)").typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                }
                .frame(height: 40)
                .overlay(alignment: .top) { PanelHairline() }
            }
        }
    }
}

private struct StandInListCard: View {
    let rows: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Needs you · by job").typeRole(.bodyText).foregroundStyle(ColorRole.ink2)
            StandInListRows(rows: rows)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .edgedCard(fill: ColorRole.groupSurface, edge: ColorRole.hairline, radius: RadiusRole.step14)
    }
}
