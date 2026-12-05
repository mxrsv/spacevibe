import SwiftUI

/// The right panel (the mock's `detail` and `fdetail`): the selected session or failed command; in select mode the review of
/// the ticked sessions (notshown.md); pending sections while the first read runs; nothing (the list keeps its column) when
/// nothing is selected, nothing runs or nothing failed.
struct ActivityPanel: View {
    let context: ActivityPageContext
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        ActivityLive(context: context) { data in
            if data.isReading {
                RightPanel(scrolls: true, isSheet: isSheet) {
                    PanelPendingTitle()
                    PanelPendingStatsRow(labels: ["Age", "Cost", "Last write"])
                    VStack(alignment: .leading, spacing: 0) {
                        PanelListHead(title: "Current tool")
                        PanelPendingLine().padding(.top, -PendingRole.skeletonProseTop)
                    }
                }
            } else if data.input.isSelecting && data.input.tab == .sessions {
                ActivitySelectReview(context: context, data: data)
            } else if let row = data.selectedSession {
                ActivitySessionPanel(context: context, data: data, row: row)
            } else if let row = data.selectedFailure {
                ActivityFailurePanel(context: context, row: row)
            } else {
                Color.clear
            }
        }
    }
}

/// One session (`detail`): kind tile, the title wrapped to at most 3 lines, × and "Session · running · Claude Code"; the
/// waiting note or the unmeasurable sentence; Age, Cost and Last write; Project, State, Process and Live cost; the current
/// tool; then Show Terminal (filled while the session waits, RD36), Stop… (red, S109) and Copy Session ID. An ended session
/// keeps only Copy Session ID.
private struct ActivitySessionPanel: View {
    let context: ActivityPageContext
    let data: ActivityPageData
    let row: ActivitySessionRow
    @Environment(\.isPanelSheet) private var isSheet
    @Environment(FrameChrome.self) private var chrome
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: .activity, title: row.session.title, subLine: row.panelSubLine,
                              close: { context.closePanel(chrome: chrome) }, titleLines: 3)
            if let prose = row.prose { PanelProse(prose) }
            PanelStatsRow(stats: row.stats)
                .help(row.costNote ?? "")
            facts
            tool
        } actions: {
            PanelActionGroup {
                if row.isLive {
                    let host = context.state.host(of: row)
                    CommandButton(host == nil ? ActivityPageState.noHost : "Show Terminal", icon: .terminalWindow,
                                  tone: row.isWaiting ? .primary : .secondary) {
                        context.state.showTerminal(row, toasts: toasts)
                    }
                    .disabled(host == nil)
                    CommandButton(row.isStopping ? "Stopping…" : "Stop…", icon: .square, tone: .stop, isLoading: row.isStopping) {
                        context.requestStop([row])
                    }
                    .disabled(!data.canStop(row))
                    .help(data.isStale ? "Stop needs a live reading. Try Again first." : row.canStop ? "Stop this session"
                        : "SpaceVibe cannot name this process again, so it cannot stop it")
                }
            } trailing: {
                CommandButton("Copy session ID", icon: .copy, size: .icon) { context.state.copySessionID(row, toasts: toasts) }
                    .help("Copy session ID")
            }
        }
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelFactRow("Project", isFirst: true) {
                Text(row.project).typeRole(.bodyText).foregroundStyle(row.hasProject ? ColorRole.ink : ColorRole.ink3).lineLimit(1)
            }
            PanelFactRow("State") {
                HStack(spacing: SpaceRole.step8) {
                    let badge = row.badge
                    ToneBadge(badge.label, tone: badge.tone, icon: badge.icon)
                    if let note = row.badgeNote {
                        Text(note).typeRole(.quiet).foregroundStyle(ColorRole.ink2).lineLimit(1).truncationMode(.tail)
                    }
                }
            }
            PanelFactRow("Process") {
                Text(row.process).typeRole(row.isLive ? .smallMono : .bodyText).foregroundStyle(ColorRole.ink).lineLimit(1)
            }
            PanelFactRow("Live cost") {
                let cost = data.liveCost
                HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step8) {
                    FigureText(cost.total, role: .bodyText).foregroundStyle(ColorRole.ink)
                    Text(cost.note).typeRole(.quiet).foregroundStyle(ColorRole.ink2).lineLimit(1)
                }
            }
        }
    }

    private var tool: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelListHead(title: "Current tool")
            if let tool = row.currentTool {
                VStack(alignment: .leading, spacing: SpaceRole.step8) {
                    HStack(spacing: SpaceRole.step8) {
                        FrameGlyph(.terminalWindow, side: SizeRole.icon16, ink: ColorRole.ink3)
                        Text(tool.name).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink).lineLimit(1)
                    }
                    if !tool.target.isEmpty {
                        PanelCodeBlock(text: tool.target)
                    } else if !row.session.stateReason.isEmpty {
                        Text(row.session.stateReason).typeRole(.bodyText).foregroundStyle(ColorRole.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Text(row.noToolNote).typeRole(.bodyText).foregroundStyle(ColorRole.ink3)
            }
        }
    }
}

/// One failed command (`fdetail`, RD68): the command in monospace on at most 2 lines, "Failed command · exit 1 · Claude
/// Code"; the full command; Failed, Sessions and Last; Reason, Projects and Passed again; Dismiss and Copy Command.
private struct ActivityFailurePanel: View {
    let context: ActivityPageContext
    let row: ActivityFailureRow
    @Environment(\.isPanelSheet) private var isSheet
    @Environment(FrameChrome.self) private var chrome
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: .warning, title: row.title, isCode: true, subLine: row.panelSubLine,
                              close: { context.closePanel(chrome: chrome) }, titleLines: 2)
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Full command")
                PanelCodeBlock(text: row.failure.title)
            }
            PanelStatsRow(stats: row.stats)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(row.facts.enumerated()), id: \.offset) { index, fact in
                    PanelFactRow(fact.label, isFirst: index == 0, wraps: true) {
                        Text(fact.value).typeRole(.bodyText).foregroundStyle(ColorRole.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
                PanelFactRow("Passed again", isFirst: row.facts.isEmpty) {
                    Text(row.passedAgain ?? "Not yet").typeRole(.bodyText)
                        .foregroundStyle(row.passedAgain == nil ? ColorRole.ink3 : ColorRole.ink).lineLimit(1)
                }
            }
        } actions: {
            PanelActionGroup {
                CommandButton("Dismiss", icon: .x) { context.state.dismiss(row, toasts: toasts, router: context.model.router) }
                    .help("Hide until SpaceVibe quits or it fails again")
            } trailing: {
                CommandButton("Copy command", icon: .copy, size: .icon) { context.state.copyCommand(row, toasts: toasts) }
                    .help("Copy command")
            }
        }
    }
}

/// Select mode's panel (notshown.md, RD40): the ticked sessions, one `Stop N…` and Cancel.
private struct ActivitySelectReview: View {
    let context: ActivityPageContext
    let data: ActivityPageData
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        let picks = data.picks
        RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: .listChecks, title: picks.isEmpty ? "Select sessions to stop" : "\(NumberWording.plural(picks.count, "session")) selected",
                              subLine: "Stop sends SIGTERM to each after its pid is checked again.")
            if !picks.isEmpty {
                PanelTaskList {
                    ForEach(picks) { row in
                        PanelTaskRow(name: row.session.title) {
                            Text("\(row.cliName) · \(row.project) · pid " + String(row.session.pid)).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
                        } trailing: { EmptyView() }
                    }
                }
            }
        } actions: {
            PanelActionGroup {
                CommandButton(data.stopPicksTitle, icon: .square, tone: .stop) { context.requestStop(picks) }
                    .disabled(picks.isEmpty)
                CommandButton("Cancel") { context.state.endSelecting() }
            }
        }
    }
}
