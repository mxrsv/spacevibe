import Foundation

/// What the Inbox panel says about the selected finding, by its kind (the mock's `detail` in `src/pages/inbox.mjs`: a dead
/// Hook, a Never ran Skill or Subagent, a Balance gap, a failing Hook, a wide allow Rule, a Window behind pace, a waiting
/// session). Pure, so the tests read it. Only what the world carries (PT-R5): no span of the logs, no error text.
enum InboxPanelFacts {
    // MARK: Title

    /// The sub-line under the title: the kind word, then what the finding says and where it lives.
    static func subLine(_ row: InboxRowModel, world: FrameWorld) -> String {
        let word = row.kind.word
        switch row.finding.subject {
        case .row(let item) where item.kind == .hook:
            return ([word] + hookWhere(item, state: item.status == .dead ? "dead" : "never ran")).joined(separator: " · ")
        case .row(let item):
            return [word, "never ran", item.writableMembers.isEmpty ? "open only" : "editable"].joined(separator: " · ")
        case .balance(_, let missing, _):
            return [word, "used a lot", "missing in \(world.cliName(missing))"].joined(separator: " · ")
        case .failingHook(let item, _):
            return ([word] + hookWhere(item, state: nil)).joined(separator: " · ")
        case .rule(_, let file):
            return [word, "wide allow", ruleWhere(file)].joined(separator: " · ")
        case .window(let pace):
            return [word, world.cliName(pace.cli), paceWord(pace)].joined(separator: " · ")
        case .session(let session):
            return [word, "waiting for you", world.cliName(session.cli.rawValue)].joined(separator: " · ")
        }
    }

    /// "Stop", "matcher Edit|Write", the state, "global" or "project payments-web".
    static func hookWhere(_ item: FrameRow, state: String?) -> [String] {
        guard let hook = item.hooks.first else { return [state].compactMap { $0 } }
        let place = hook.scope == .global ? "global" : "project \(hook.project.map { ($0 as NSString).lastPathComponent } ?? "")"
        return [hook.event, hook.matcher.map { "matcher \($0)" }, state, place].compactMap { $0 }
    }

    /// "global", "project payments-web, shared", "project payments-web, local".
    static func ruleWhere(_ file: FrameScope) -> String {
        guard let dir = file.dir else { return "global" }
        return "project \((dir as NSString).lastPathComponent), \(file.scope == .local ? "local" : "shared")"
    }

    static func paceWord(_ pace: WindowPace) -> String {
        pace.over > 0 ? "over the limit" : pace.isLow ? "almost used up" : "behind pace"
    }

    // MARK: Prose

    /// The panel's sentence, when the finding has one to say.
    static func prose(_ row: InboxRowModel, world: FrameWorld) -> String? {
        switch row.finding.subject {
        case .row(let item) where item.kind == .hook:
            let why = item.status == .dead ? "The script this hook points at no longer exists, so it can never run."
                : "This hook never ran in the logs SpaceVibe read."
            return "\(why) Removing it takes the entry out of the settings file; ⌘Z brings it back."
        case .row(let item):
            return item.items.first?.description.nilIfEmpty
        case .balance(let item, _, _):
            let missing = CLINames.sentence(missingAgents(item, world: world).map(\.name))
            return "Used often in the agents that have it, but \(missing) cannot read it. "
                + "This is information, not a problem: add it where you want it, or keep it as it is."
        case .failingHook:
            return nil
        case .rule(let rule, let file):
            let place = file.dir == nil ? "in every project" : "in this project"
            return "Allows every use of the \(rule.tool ?? rule.rule) tool \(place) without asking. "
                + "Changing it to ask keeps the rule and makes Claude Code ask first."
        case .window(let pace):
            let used = InboxWording.percent(100 - (pace.left ?? 0) + pace.over)
            guard pace.over == 0, let time = pace.timeLeft else {
                return "\(used) of the window is used. Limits shows the full picture."
            }
            let gone = "\(Int((100 - time).rounded()))%"
            return "Used faster than time is passing: \(used) of the window is used, \(gone) of its time has gone. "
                + "Limits shows the full picture."
        case .session:
            return "Answer in the terminal. SpaceVibe only shows that it is waiting."
        }
    }

    // MARK: Figures

    /// The stats row, or none.
    static func stats(_ row: InboxRowModel, world: FrameWorld, now: Date) -> [PanelStat] {
        switch row.finding.subject {
        case .row(let item) where item.kind == .hook:
            return hookStats(item, errors: nil)
        case .row(let item):
            var stats = [PanelStat(label: "Sessions", figure: "0", unit: "sessions")]
            if let added = EquipPanelFacts.addedFigure(equipRow(item, world: world), now: now) {
                stats.append(PanelStat(label: "Added", figure: added, unit: "ago"))
            }
            return stats
        case .balance(let item, _, let sessions):
            let available = EquipPanelFacts.stats(equipRow(item, world: world), clis: world.clis, now: now).first { $0.label == "Available in" }
            return [PanelStat(label: "Sessions", figure: NumberWording.count(sessions), unit: "sessions")] + [available].compactMap { $0 }
        case .failingHook(let item, let errors):
            return hookStats(item, errors: errors)
        case .rule, .session:
            return []
        case .window(let pace):
            let left = pace.over > 0 ? PanelStat(label: "Left", figure: "0%", unit: "over by \(InboxWording.percent(pace.over))")
                : PanelStat(label: "Left", figure: InboxWording.percent(pace.left ?? 0), unit: "of the window")
            let time = pace.timeLeft.map { PanelStat(label: "Time left", figure: "\(Int($0.rounded()))%", unit: "of the window") }
            return [left] + [time].compactMap { $0 }
        }
    }

    /// Runs (all time, or "–" when the CLI logs no Hook runs) and Errors: all time for a dead or never ran Hook, the last 7
    /// days for a failing one (the note says so).
    static func hookStats(_ item: FrameRow, errors week: Int?) -> [PanelStat] {
        guard let hook = item.hooks.first else { return [] }
        if case .runs(let runs, let errors, _, _, _) = item.cell(hook.cli.rawValue) {
            return [PanelStat(label: "Runs", figure: NumberWording.count(runs), unit: "runs"),
                    PanelStat(label: "Errors", figure: NumberWording.count(week ?? errors), unit: "errors")]
        }
        return [PanelStat(label: "Runs", figure: "–", unit: "runs"),
                PanelStat(label: "Errors", figure: week.map(NumberWording.count) ?? "–", unit: "errors")]
    }

    /// The share left and of time left, 0 to 1, for the pace meter.
    static func pace(_ pace: WindowPace) -> (left: Double, timeLeft: Double, tone: PaceTone) {
        let left = (pace.left ?? 0) / 100, time = (pace.timeLeft ?? 0) / 100
        return (left, time, pace.over > 0 || pace.isLow ? .over : .behind)
    }

    // MARK: Where it lives

    /// The file a Hook or a Rule lives in, as the "Lives in" row shows it.
    static func file(_ row: InboxRowModel) -> String? {
        switch row.finding.subject {
        case .row(let item) where item.kind == .hook: item.hooks.first.map { ($0.file as NSString).abbreviatingWithTildeInPath }
        case .failingHook(let item, _): item.hooks.first.map { ($0.file as NSString).abbreviatingWithTildeInPath }
        case .rule(_, let file): ruleFile(file)
        default: nil
        }
    }

    /// A Rule's file as the "Lives in" row shows it: `~/.claude/settings.json`, or from the project's folder on
    /// (`payments-web/.claude/settings.local.json`, mock `wide-read`), so the file name is not cut off.
    static func ruleFile(_ file: FrameScope) -> String {
        guard let dir = file.dir else { return InboxWording.settingsFile(file) }
        return "\((dir as NSString).lastPathComponent)/.claude/settings\(file.scope == .local ? ".local" : "").json"
    }

    /// The Rule's line in its file ("allow  Bash").
    static func ruleLine(_ rule: CoreRule) -> String { "\(rule.verdict.rawValue)  \(rule.rule)" }

    // MARK: Agents

    /// The item as Skills and Subagents read it (`EquipListRow`): its readers, one toggle per shown CLI, its sessions, the
    /// Balance gaps it is in. The panel's agent rows and their Add and trash come from it, so they do what the same row does
    /// on those pages.
    static func equipRow(_ item: FrameRow, world: FrameWorld) -> EquipListRow {
        let readers = RowReaders(item, in: world)
        let supporting = world.clis.filter { $0.supports.supports(item.kind) }.map(\.id)
        let gaps = world.balanceGaps.first { $0.row.id == item.id }?.missingIn ?? []
        return EquipListRow(row: item, readers: readers,
                            toggles: CLIToggleStates.states(item, clis: world.clis, readers: readers, noun: InboxWording.kindWord(item.kind)),
                            total: supporting.compactMap { item.cell($0).count }.reduce(0, +),
                            hasUnknown: supporting.contains { item.cell($0) == .unknown }, isPending: false, gapCLIs: gaps)
    }

    /// The agent rows: every shown agent of the kind on a Balance gap (mock `bal-test`), only those that have it otherwise.
    static func agents(_ row: InboxRowModel, item: FrameRow, world: FrameWorld) -> [EquipPanelFacts.Agent] {
        let all = EquipPanelFacts.agents(equipRow(item, world: world))
        if case .balance = row.finding.subject { return all }
        return all.filter(\.isInstalled)
    }

    static func missingAgents(_ item: FrameRow, world: FrameWorld) -> [EquipPanelFacts.Agent] {
        EquipPanelFacts.agents(equipRow(item, world: world)).filter { !$0.isInstalled }
    }

    // MARK: Actions

    /// The filled button (mock S56: the recommended fix; Keep is never filled): Remove on a Clean up finding, Add to on a
    /// Balance gap, Change to Ask on a wide allow, Show Terminal on a waiting session. A failing Hook has none; a Window's is
    /// Open in Limits, a route, not an `InboxAction`.
    static func primary(_ row: InboxRowModel) -> InboxAction? {
        row.actions.first { action in
            switch action {
            case .remove, .addTo, .changeToAsk, .showTerminal, .terminalNotFound: true
            case .keep, .stopKeeping, .copyCommand: false
            }
        }
    }

    /// Keep, or Stop Keeping on a kept finding.
    static func keep(_ row: InboxRowModel) -> InboxAction? {
        row.actions.first { $0 == .keep || $0 == .stopKeeping }
    }

    /// The panel's words for a removal (mock S101): "Remove Hook", "Remove Subagent", "Remove Folder", "Remove 2 Folders",
    /// with an ellipsis when the confirmation names the readers first.
    static func removeTitle(_ item: FrameRow, asks: Bool) -> String {
        let base: String
        switch item.kind {
        case .hook: base = "Remove Hook"
        case .agent: base = "Remove Subagent"
        case .skill:
            let folders = Set(item.items.map(\.path)).count
            base = folders == 1 ? "Remove Folder" : "Remove \(NumberWording.count(folders)) Folders"
        }
        return asks ? "\(base)\u{2026}" : base
    }

    /// The button's title for `action` in the panel.
    static func title(_ action: InboxAction, row: InboxRowModel) -> String {
        if case .remove(_, let asks) = action, case .row(let item) = row.finding.subject { return removeTitle(item, asks: asks) }
        return action.title
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
