import AppKit
import SwiftUI

/// The Inbox right panel (`detail()` in `src/pages/inbox.mjs`, mock S56 to S58, S101, S106): the selected finding by its kind.
/// Every panel has the title section (kind tile, name, ×, sub-line); then, by kind, the sentence, the command or rule, the
/// stats, where it lives or which agents have it, and the action group: the recommended fix filled (S56: at most one filled
/// button), Keep beside it (Stop Keeping on a kept finding), icon buttons at the right. Nothing selected, Clear, scanning or
/// failed: no panel, the list keeps its column (S59).
struct InboxPanel: View {
    let row: InboxRowModel?
    let world: FrameWorld
    let now: Date
    let actions: InboxActions

    @Environment(\.isPanelSheet) private var isSheet
    @Environment(FrameChrome.self) private var chrome
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        if let row {
            let actions = actions.using(toasts)
            RightPanel(scrolls: true, isSheet: isSheet) {
                PanelTitleSection(icon: row.kind.icon, title: row.title, isCode: row.isMono,
                                  subLine: InboxPanelFacts.subLine(row, world: world), close: { close(actions) })
                if let prose = InboxPanelFacts.prose(row, world: world) { PanelProse(prose) }
                details(row, actions: actions)
            } actions: {
                actionGroup(row, actions: actions)
            }
        } else {
            Color.clear
        }
    }

    private func close(_ actions: InboxActions) {
        actions.closePanel()
        chrome.closeOverlays()
    }

    // MARK: Sections by kind

    @ViewBuilder
    private func details(_ row: InboxRowModel, actions: InboxActions) -> some View {
        let stats = InboxPanelFacts.stats(row, world: world, now: now)
        switch row.finding.subject {
        case .row(let item) where item.kind == .hook:
            hookSections(row, item: item, stats: stats)
        case .failingHook(let item, _):
            hookSections(row, item: item, stats: stats)
            PanelNote(text: "Errors in the last 7 days. The app does not keep error text or hook output, so it cannot say why.")
        case .row(let item), .balance(let item, _, _):
            VStack(alignment: .leading, spacing: 0) {
                if !stats.isEmpty { PanelStatsRow(stats: stats) }
                PanelAgentHead()
                ForEach(InboxPanelFacts.agents(row, item: item, world: world), id: \.id) { agent in
                    PanelAgentRow(name: agent.name, isMissing: !agent.isInstalled, source: agent.source) {
                        AgentLogoTile(agent.name, glyph: EquipFrame.glyph(agent.toggle.cli), presence: agent.isInstalled ? .installed : .missing)
                    } action: {
                        InboxAgentAction(agent: agent, item: item, actions: actions)
                    }
                }
            }
        case .rule(let rule, _):
            PanelCode(label: "Rule", text: InboxPanelFacts.ruleLine(rule))
            livesIn(row, cli: "claude")
        case .window(let pace):
            let meter = InboxPanelFacts.pace(pace)
            VStack(alignment: .leading, spacing: SpaceRole.step8) {
                PanelStatsRow(stats: stats)
                PaceSectionHead(title: "Pace")
                PaceMeter(leftShare: meter.left, timeLeftShare: meter.timeLeft, tone: meter.tone, big: true)
                    .padding(.vertical, SpaceRole.step6)
            }
        case .session(let session):
            VStack(alignment: .leading, spacing: 0) {
                PanelAgentHead(leading: "Agent", trailing: "Project")
                agentRow(session.cli.rawValue, source: .file(session.project ?? "No project"))
            }
        }
    }

    @ViewBuilder
    private func hookSections(_ row: InboxRowModel, item: FrameRow, stats: [PanelStat]) -> some View {
        if let hook = item.hooks.first { PanelCode(label: "Command", text: hook.command) }
        VStack(alignment: .leading, spacing: 0) {
            if !stats.isEmpty { PanelStatsRow(stats: stats) }
            livesInRows(row, cli: item.hooks.first?.cli.rawValue ?? "claude")
        }
    }

    private func livesIn(_ row: InboxRowModel, cli: String) -> some View {
        VStack(alignment: .leading, spacing: 0) { livesInRows(row, cli: cli) }
    }

    @ViewBuilder
    private func livesInRows(_ row: InboxRowModel, cli: String) -> some View {
        PanelAgentHead(leading: "Lives in", trailing: "File")
        agentRow(cli, source: InboxPanelFacts.file(row).map(PanelAgentSource.file) ?? .none)
    }

    private func agentRow(_ cli: String, source: PanelAgentSource) -> some View {
        let identity = CLIIdentity(id: cli, name: world.cliName(cli))
        return PanelAgentRow(name: identity.name, source: source) {
            AgentLogoTile(identity.name, glyph: EquipFrame.glyph(identity), presence: .installed)
        }
    }

    // MARK: Actions

    @ViewBuilder
    private func actionGroup(_ row: InboxRowModel, actions: InboxActions) -> some View {
        PanelActionGroup {
            if case .window(let pace) = row.finding.subject {
                CommandButton("Open in Limits", icon: .arrowUpRight, tone: .primary) { actions.openInLimits(pace) }
            } else if let primary = InboxPanelFacts.primary(row) {
                CommandButton(InboxPanelFacts.title(primary, row: row), icon: icon(primary), tone: .primary,
                              isLoading: actions.isPending(primary, row)) { actions.perform(primary, on: row) }
                    .disabled(!primary.isEnabled || actions.isPending(primary, row))
            }
            if let keep = InboxPanelFacts.keep(row) {
                CommandButton(keep.title, icon: .bookmark, isLoading: actions.isPending(keep, row)) { actions.perform(keep, on: row) }
                    .disabled(actions.isPending(keep, row))
            }
        } trailing: {
            trailing(row, actions: actions)
        }
    }

    private func icon(_ action: InboxAction) -> FrameIcon? {
        switch action {
        case .remove: .trash
        case .addTo: .plus
        case .showTerminal, .terminalNotFound: .terminal
        default: nil
        }
    }

    @ViewBuilder
    private func trailing(_ row: InboxRowModel, actions: InboxActions) -> some View {
        switch row.finding.subject {
        case .row(let item) where item.kind == .hook:
            reveal(item.hooks.first?.file)
        case .row(let item), .balance(let item, _, _):
            if let file = EquipPanelFacts.openFile(InboxPanelFacts.equipRow(item, world: world)) {
                CommandButton("Open \((file as NSString).lastPathComponent)", icon: .fileText, size: .icon) { open(file) }
            }
            reveal(item.items.first?.path)
        case .failingHook(let item, _):
            if let command = item.hooks.first?.command {
                CommandButton("Copy command", icon: .copy, size: .icon) { actions.perform(.copyCommand(command), on: row) }
            }
            CommandButton("Remove hook", icon: .trash, size: .icon, isLoading: actions.isItemBusy(item.id)) { actions.removeHook(item) }
                .disabled(item.isHookSpaceVibeDoesNotWrite || actions.isItemLocked(item.id))
        case .rule(let rule, let file):
            CommandButton("Remove rule", icon: .trash, size: .icon, isLoading: actions.isRemovingRule(rule, in: file)) {
                actions.removeRule(rule, in: file)
            }
        case .window, .session:
            EmptyView()
        }
    }

    @ViewBuilder
    private func reveal(_ path: String?) -> some View {
        if let path {
            CommandButton("Reveal in Finder", icon: .folderSimple, size: .icon) { actions.showInFinder(path) }
        }
    }

    /// Opens the item's Markdown file in the app the user chose for Markdown, never runs it: a regular, non-executable
    /// plain-text file only (S-R4), as Skills does.
    private func open(_ file: String) {
        let url = URL(fileURLWithPath: (file as NSString).expandingTildeInPath).resolvingSymlinksInPath()
        guard EquipPanelFacts.isOpenableDocument(url) else { return }
        NSWorkspace.shared.open(url)
    }
}

/// One agent row's action in a Skill or Subagent finding's panel: the same tile press as on Skills and Subagents, through the
/// Inbox's write path (`InboxActions.toggleTile`): Add copies into the agent's own folder (violet on a Balance gap), the
/// trash removes the agent's copy (or asks first when another agent reads the file), the last copy goes through Remove.
private struct InboxAgentAction: View {
    let agent: EquipPanelFacts.Agent
    let item: FrameRow
    let actions: InboxActions

    var body: some View {
        let busy = actions.isItemBusy(item.id)
        switch agent.action {
        case .none, .locked:
            Color.clear.frame(width: SizeRole.badgeHeight, height: SizeRole.badgeHeight)
        case .remove:
            PanelRowIconButton(icon: .trash, title: "Remove the copy \(agent.name) reads", isPending: busy) {
                _ = actions.toggleTile(agent.toggle, row: item)
            }
            .disabled(actions.isItemLocked(item.id))
        case .removeLast:
            PanelRowIconButton(icon: .trash, title: "Remove the last copy", isPending: busy) {
                actions.remove([item], control: InboxActions.removeControl(item.id))
            }
            .disabled(actions.isItemLocked(item.id))
        case .add(let worth):
            MiniAddButton(plain: !worth) { _ = actions.toggleTile(agent.toggle, row: item) }
                .disabled(actions.isItemLocked(item.id))
                .help("Copy into \(agent.name)’s own folder")
        }
    }
}
