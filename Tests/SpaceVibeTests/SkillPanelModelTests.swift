import Foundation
import Testing
@testable import SpaceVibe

/// The Skills panel's decisions (RS-T6; SP-R3, SP-R10 to SP-R14): the sub-line, the key figures, where each agent reads the skill
/// from, which action an agent's row offers, which bottom buttons a skill gets and which one is filled, and the panel's width.
/// Built from the same synthetic skills as the ranked model's tests (`EquipShotData`: two agents, or six and ten as an
/// illustration of the agents the core will report).
@Suite("Skills panel model")
struct SkillPanelModelTests {
    typealias D = EquipShotData
    typealias Spec = EquipShotData.Spec
    static let now = EquipListModelTests.now

    static func panel(_ name: String, clis: Int = 2, specs: [Spec]? = nil, kept: Set<String> = [], scanning: Bool = false,
                      loadout: CoreLoadoutRows?? = nil) -> SkillPanelModel {
        let ranked = SkillsRankedModelTests.ranked(specs: specs, clis: clis, kept: kept, scanning: scanning, loadout: loadout)
        let row = ranked.rows.first { $0.name == name }!
        return SkillPanelModel.make(row, kept: kept, now: now)
    }

    static func agent(_ model: SkillPanelModel, _ id: String) -> SkillPanelModel.Agent { model.agents.first { $0.id == id }! }

    // MARK: Sub-line

    @Test("the sub-line leads with the kind and says used, never ran, from a plugin, project, added recently and kept")
    func subline() {
        #expect(Self.panel("commit-helper").subline == "Skill \u{00B7} in use")
        #expect(Self.panel("pdf-extract").subline == "Skill \u{00B7} never used")
        #expect(Self.panel("brand-voice").subline == "Skill \u{00B7} never used \u{00B7} from a plugin")
        #expect(Self.panel("checkout-flows").subline == "Skill \u{00B7} never used \u{00B7} project payments-web")
        #expect(Self.panel("release-notes").subline == "Skill \u{00B7} never used \u{00B7} added recently")
        #expect(Self.panel("figma-sync").subline == "Skill \u{00B7} in use \u{00B7} from a plugin")
        #expect(Self.panel("pdf-extract", kept: ["skill::pdf-extract"]).subline == "Skill \u{00B7} never used \u{00B7} kept")
        // A kept skill that has since been used is just in use.
        #expect(Self.panel("commit-helper", kept: ["skill::commit-helper"]).subline == "Skill \u{00B7} in use")
    }

    @Test("a skill whose usage is not known says so, and one still being counted says that")
    func sublineUnknown() {
        let ghost = SkillsRankedModelTests.ghost
        let unreadable = SkillsRankedModelTests.unreadable(ghost)
        #expect(Self.panel("ghost", specs: [ghost], loadout: .some(unreadable)).subline == "Skill \u{00B7} usage unknown")
        #expect(Self.panel("commit-helper", scanning: true).subline == "Skill \u{00B7} counting sessions")
    }

    // MARK: Key figures

    @Test("Sessions is the total over the shown agents, an en dash when unknown, never 0")
    func sessionsFigure() {
        let figure = { (model: SkillPanelModel) in model.figures.first { $0.label == "Sessions" }! }
        #expect(figure(Self.panel("lint-fixer")) == .init(label: "Sessions", value: "67", unit: "sessions"))
        #expect(figure(Self.panel("pdf-extract")).value == "0")
        let one = Spec(name: "one", description: "d", claude: 1)
        #expect(figure(Self.panel("one", specs: [one])) == .init(label: "Sessions", value: "1", unit: "session"))
        let ghost = SkillsRankedModelTests.ghost
        let unknown = Self.panel("ghost", specs: [ghost], loadout: .some(SkillsRankedModelTests.unreadable(ghost)))
        #expect(figure(unknown).value == "\u{2013}" && figure(unknown).value != "0")
        #expect(figure(Self.panel("commit-helper", scanning: true)).value == "\u{2026}")
    }

    @Test("Available in counts the agents that can read the skill, of the agents the page shows")
    func availableIn() {
        let figure = { (model: SkillPanelModel) in model.figures.first { $0.label == "Available in" }! }
        #expect(figure(Self.panel("lint-fixer")) == .init(label: "Available in", value: "2", unit: "of 2 agents"))
        #expect(figure(Self.panel("review-pr")) == .init(label: "Available in", value: "1", unit: "of 2 agents"))
        // Six agents: commit-helper is read by Claude Code, Codex, Cursor CLI, opencode and Amp; Copilot CLI has no copy.
        let six = Self.panel("commit-helper", clis: 6)
        #expect(figure(six) == .init(label: "Available in", value: "5", unit: "of 6 agents") && six.readableBy == 5 && six.shown == 6)
        // An agent that has no skills reads none and still counts among those shown.
        #expect(figure(Self.panel("review-pr", clis: 10)).unit == "of 10 agents")
    }

    @Test("Added is the relative first-seen time when the core gives one, and is left out when it does not")
    func addedFigure() {
        let model = Self.panel("pdf-extract")
        #expect(model.figures.map(\.label) == ["Sessions", "Available in", "Added"])
        #expect(model.figures.last == .init(label: "Added", value: "41 days", unit: "ago"))
        let ranked = SkillsRankedModelTests.ranked()
        let row = ranked.rows.first { $0.name == "pdf-extract" }!
        var bare = row.item.row
        bare.firstSeen = nil
        let item = EquipListRow(row: bare, readers: row.item.readers, toggles: row.item.toggles, total: row.item.total,
                                hasUnknown: row.item.hasUnknown, lastRan: row.item.lastRan, subline: row.item.subline, isPending: false)
        let without = SkillsRankedRow(item: item, rank: nil, reach: row.reach, sessions: row.sessions, isWorthAdding: false,
                                      isReadyToDecide: row.isReadyToDecide)
        #expect(SkillPanelModel.make(without, kept: [], now: Self.now).figures.map(\.label) == ["Sessions", "Available in"])
    }

    // MARK: Where each agent reads it from

    @Test("an agent says own folder when the skill sits in a folder it owns, Codex's shared folder included")
    func ownFolder() {
        let model = Self.panel("lint-fixer")
        #expect(Self.agent(model, "claude").source == .ownFolder && Self.agent(model, "codex").source == .ownFolder)
        #expect(SkillPanelModel.Source.ownFolder.text == "own folder")
    }

    @Test("an agent that reads only another agent's folder says reads that folder, with the home as ~ (SP-A3)")
    func readsAnotherFolder() {
        let model = Self.panel("review-pr", clis: 10)
        for id in ["cursor", "opencode", "amp"] {
            let agent = Self.agent(model, id)
            #expect(agent.source == .readsFolder("~/.claude/skills") && agent.source.text == "reads ~/.claude/skills", "\(id)")
            #expect(agent.action == .none, "\(id) reads another agent's folder: no Add, no remove")
            #expect(agent.source.isReading && agent.source.isPath)
        }
        #expect(Self.agent(model, "claude").source == .ownFolder)
    }

    @Test("an agent that reads the same skill from more than one folder says N copies, in the attention colour")
    func copies() {
        let model = Self.panel("commit-helper", clis: 6)
        #expect(Self.agent(model, "cursor").source == .copies(2) && Self.agent(model, "amp").source == .copies(2))
        #expect(SkillPanelModel.Source.copies(2).text == "reads 2 copies" && SkillPanelModel.Source.copies(3).text == "reads 3 copies")
        #expect(SkillPanelModel.Source.copies(2).tone == .attention)
        // Claude Code and Codex each read one of them from a folder of their own.
        #expect(Self.agent(model, "claude").source == .ownFolder && Self.agent(model, "codex").source == .ownFolder)
    }

    @Test("an agent that cannot read the skill says not installed, in the quiet ink")
    func notInstalled() {
        let model = Self.panel("review-pr")
        #expect(Self.agent(model, "codex").source == .notInstalled && Self.agent(model, "codex").source.text == "not installed")
        #expect(SkillPanelModel.Source.notInstalled.tone == .quiet && !SkillPanelModel.Source.notInstalled.isReading)
        #expect(SkillPanelModel.Source.ownFolder.tone == .normal && SkillPanelModel.Source.readsFolder("~/x").tone == .normal)
    }

    @Test("an agent with no skills says not supported, and one whose folder cannot be read says so, never not installed")
    func notSupportedAndUnreadable() {
        let model = Self.panel("review-pr", clis: 10)
        #expect(Self.agent(model, "qwen").source == .notSupported && Self.agent(model, "aider").source == .notSupported)
        // Codex's folder cannot be read and it has no copy: whether it can read the skill is not known.
        let solo = Spec(name: "solo", description: "d", claude: 0)
        let unreadable = Self.panel("solo", specs: [solo], loadout: .some(SkillsRankedModelTests.unreadable(solo)))
        #expect(Self.agent(unreadable, "codex").source == .unreadable && Self.agent(unreadable, "claude").source == .ownFolder)
        #expect(Self.agent(unreadable, "codex").action == PanelAgentAction.none && Self.agent(unreadable, "codex").measure == .unknown)
        #expect(SkillPanelModel.Source.unreadable.tone == .quiet && !SkillPanelModel.Source.unreadable.isReading)
    }

    @Test("a row with no folder information says only installed or not installed")
    func fallbackWithoutFolders() {
        var rows = D.loadout(.skill, specs: D.skills, registry: D.registry(count: 2), now: Self.now)
        rows.folders = []
        let reviewPR = Self.panel("review-pr", loadout: .some(rows))
        #expect(Self.agent(reviewPR, "claude").source == .installed && Self.agent(reviewPR, "codex").source == .notInstalled)
        #expect(SkillPanelModel.Source.installed.text == "installed" && SkillPanelModel.Source.installed.tone == .normal)
        // The cells still decide what can be added: the missing agent can be, nothing is removed that is the last copy.
        #expect(Self.agent(reviewPR, "codex").action == .add)
        let both = Self.panel("lint-fixer", loadout: .some(rows))
        #expect(both.agents.allSatisfy { $0.source == .installed })
    }

    // MARK: Sessions of one agent

    @Test("an agent's own sessions: a count with a share of the busiest agent, a dash where it cannot be counted, nothing where it lacks the skill")
    func measures() {
        let lint = Self.panel("lint-fixer")
        #expect(Self.agent(lint, "claude").measure == .count(40, share: 1) && Self.agent(lint, "codex").measure == .count(27, share: 27.0 / 40))
        #expect(Self.agent(Self.panel("review-pr"), "codex").measure == PanelMeasure.none)
        // Cursor CLI keeps no log SpaceVibe can count: a dash, not 0.
        let six = Self.panel("commit-helper", clis: 6)
        #expect(Self.agent(six, "cursor").measure == .unknown && Self.agent(six, "copilot").measure == PanelMeasure.none)
        // An agent that counted zero says 0, with no meter.
        #expect(Self.agent(Self.panel("pdf-extract"), "claude").measure == .count(0, share: RankedSessionsCell.share(total: 0, top: 1)))
        #expect(Self.agent(Self.panel("commit-helper", scanning: true), "claude").measure == .pending)
        #expect(PanelMeasure.unknown.spoken == "Usage unknown" && PanelMeasure.count(1, share: 1).spoken == "1 session")
    }

    // MARK: The action of one agent

    @Test("Add is offered to an agent that cannot read the skill and has a folder to copy into")
    func addAction() {
        let model = Self.panel("review-pr", clis: 6)
        #expect(Self.agent(model, "codex").action == .add && Self.agent(model, "copilot").action == .add)
        // opencode and Amp read Claude Code's folder, Cursor CLI reads it too: nothing to add.
        #expect(["cursor", "opencode", "amp"].allSatisfy { Self.agent(model, $0).action == PanelAgentAction.none })
    }

    @Test("a trash is offered where the agent has its own copy; the last copy, a via agent, a plugin's and a project's skill get none")
    func removeAction() {
        let lint = Self.panel("lint-fixer")
        #expect(Self.agent(lint, "claude").action == .remove && Self.agent(lint, "codex").action == .remove)
        // The only copy: its removal is the bottom group's `Remove…`.
        let reviewPR = Self.panel("review-pr")
        #expect(Self.agent(reviewPR, "claude").action == PanelAgentAction.none)
        // Via: Amp, opencode and Cursor CLI read Claude Code's folder.
        let six = Self.panel("commit-helper", clis: 6)
        #expect(["cursor", "opencode", "amp"].allSatisfy { Self.agent(six, $0).action == PanelAgentAction.none })
        #expect(Self.agent(six, "claude").action == .remove)
        for name in ["brand-voice", "checkout-flows", "figma-sync"] {
            #expect(Self.panel(name, clis: 6).agents.allSatisfy { $0.action == PanelAgentAction.none }, "\(name)")
        }
    }

    @Test("every offered action is the tile's own press: Add is the tile's add, a trash its removal")
    func actionIsTheTilesIntent() {
        let ranked = SkillsRankedModelTests.ranked(clis: 6)
        for row in ranked.rows {
            let model = SkillPanelModel.make(row, kept: [], now: Self.now)
            for agent in model.agents {
                let toggle = row.item.toggles.first { $0.cli.id == agent.id }!
                switch EquipToggles.intent(toggle, row: row.item.row, readers: row.item.readers) {
                case .none: #expect(agent.action == PanelAgentAction.none, "\(row.name) \(agent.id)")
                case .add: #expect(agent.action == .add, "\(row.name) \(agent.id)")
                case .removeFrom, .removeMembers, .confirm: #expect(agent.action == .remove, "\(row.name) \(agent.id)")
                }
            }
        }
    }

    // MARK: The bottom group

    @Test("a never ran skill that can be removed and is not kept gets Remove, filled, then Keep; Open and Show in Finder on the right")
    func neverRanButtons() {
        let model = Self.panel("pdf-extract")
        #expect(model.leading == [.remove(isFilled: true), .keep])
        #expect(model.trailing == [.openFile, .showInFinder], "Remove… is not repeated when Remove is the left button")
    }

    @Test("a never ran skill that is too new is not recommended: Remove is not filled")
    func recentButtons() {
        #expect(Self.panel("release-notes").leading == [.remove(isFilled: false), .keep])
    }

    @Test("a kept skill is no longer ready to decide: no Remove or Keep on the left, Remove… on the right")
    func keptButtons() {
        let model = Self.panel("pdf-extract", kept: ["skill::pdf-extract"])
        #expect(model.leading.isEmpty && model.trailing == [.openFile, .showInFinder, .remove])
    }

    @Test("a used skill that can be removed has no filled button and no Keep: Open, Show in Finder and Remove…")
    func usedButtons() {
        for name in ["commit-helper", "lint-fixer", "review-pr"] {
            let model = Self.panel(name)
            #expect(model.leading.isEmpty && model.trailing == [.openFile, .showInFinder, .remove], "\(name)")
        }
    }

    @Test("a skill whose usage is not known is never offered as Remove, filled or not: Remove… only")
    func unknownButtons() {
        let ghost = SkillsRankedModelTests.ghost
        let model = Self.panel("ghost", specs: [ghost], loadout: .some(SkillsRankedModelTests.unreadable(ghost)))
        #expect(model.leading.isEmpty && model.trailing.contains(.remove))
    }

    @Test("a plugin or project skill gets only Open and Show in Finder, never run or kept")
    func readOnlyButtons() {
        for name in ["brand-voice", "figma-sync", "checkout-flows"] {
            let model = Self.panel(name)
            #expect(model.leading.isEmpty && model.trailing == [.openFile, .showInFinder], "\(name)")
        }
    }

    @Test("the file and the folder are the core's; with none named there is nothing to open")
    func fileAndFolder() {
        let model = Self.panel("pdf-extract")
        #expect(model.file == "~/.claude/skills/pdf-extract" && model.folder == "~/.claude/skills/pdf-extract")
        #expect(model.description == "Pull text and tables out of PDF files")
    }

    // MARK: Words

    @Test("the panel says agents, never CLIs, in every word it holds")
    func noCLIWord() {
        let words = [SkillPanelWording.close, SkillPanelWording.openFile, SkillPanelWording.showInFinder, SkillPanelWording.remove,
                     SkillPanelWording.removeIcon, SkillPanelWording.keep, SkillPanelWording.agentColumn, SkillPanelWording.sessionsColumn,
                     SkillPanelWording.kept, SkillPanelWording.panel, PanelAgentRow.addHelp(CLIIdentity.claude),
                     PanelAgentRow.removeHelp(CLIIdentity.codex)]
        #expect(words.allSatisfy { !$0.localizedCaseInsensitiveContains("CLI") && !$0.localizedCaseInsensitiveContains("trash") })
        #expect(PanelAgentRow.addHelp(.codex) == "Add to Codex" && PanelAgentRow.removeHelp(.claude) == "Remove from Claude Code")
        #expect(SkillPanelWording.removeIcon == "Remove\u{2026}" && SkillPanelWording.openFile == "Open SKILL.md")
        // The shared-file confirmation a trash can open says agents too; the other pages keep their CLI word.
        let wording = SharedFileConfirmation.Wording(cli: "Codex", files: ["~/.agents/skills/s"], losers: ["codex", "amp"], savable: [])
        #expect(wording.removeTitle == "Remove for 2 CLIs" && wording.saying("agent").removeTitle == "Remove for 2 agents")
    }

    // MARK: Width

    @Test("ND34: the panel is 40% of the column right of the sidebar at every width, never under 400")
    func widthRule() {
        let panel = InspectorWidth.panel
        #expect(panel.points(columnWidth: 1216) == 486 && panel.points(columnWidth: 1200) == 480)
        #expect(panel.points(columnWidth: 1500) == 600 && panel.points(columnWidth: 1000) == 400)
        #expect(panel.points(columnWidth: 700) == 400 && panel.points(columnWidth: 0) == 400, "the narrowest")
        #expect(panel.points(columnWidth: 3000) == 1200, "no widest: the list and the panel keep one ratio (ND34)")
        // At 40% a figure's cell is narrow: a two-part label falls back to its last part there, a one-part label has no fallback.
        #expect(PanelFigure.shortLabel("Sessions \u{00B7} last 24 days") == "Last 24 days" && PanelFigure.shortLabel("Added") == nil)
        // Every other width is fixed, whatever the column.
        #expect(InspectorWidth.standard.points(columnWidth: 1200) == 308 && InspectorWidth.wide.points(columnWidth: 3000) == 336)
    }

    @Test("SP-R3: at a 1440 window the list card is wider than the panel, in Glass and Solid")
    @MainActor
    func listIsWiderThanThePanel() {
        for look in [MaterialLook.glass, .solid] {
            let chrome = FrameChrome(page: .skills)
            chrome.setWindowWidth(1440)
            chrome.pageHasInspector = true
            let layout = chrome.layout(on: .skills, hasInspector: true, look: look)
            let list = layout.mainColumnWidth - layout.contentInsets.leading - layout.contentInsets.trailing
            #expect(layout.presentation == .docked && list > layout.inspectorWidth, "\(look): panel \(layout.inspectorWidth), list \(list)")
            #expect(layout.inspectorWidth == (look == .glass ? 480 : 486))
        }
    }

    @Test("the other pages keep their widths at 1440, and the narrow-window overlay still uses the panel's narrowest width")
    @MainActor
    func otherPagesAndOverlay() {
        for page in FramePage.allCases where page.hasInspector && page.inspectorWidth != .panel {
            let chrome = FrameChrome(page: page)
            chrome.setWindowWidth(1440)
            chrome.pageHasInspector = true
            #expect(chrome.layout(on: page, hasInspector: true, look: .glass).inspectorWidth == ([.subagents, .inbox].contains(page) ? 336 : 308))
        }
        let chrome = FrameChrome(page: .skills)
        chrome.setWindowWidth(1000)
        chrome.pageHasInspector = true
        chrome.openInspector()
        let layout = chrome.layout(on: .skills, hasInspector: true, look: .solid)
        #expect(layout.presentation == .overlay && layout.inspectorWidth == InspectorWidth.panelMinimum)
    }
}
