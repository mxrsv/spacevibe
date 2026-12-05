import SwiftUI

/// The pages of the frame in sidebar order (the dark mock's `sidebar()`, `system.md` section 2 "Nav groups", PT-R3): Inbox,
/// then Equipment (Skills, Subagents, Hooks, Rules), then Upkeep (Clean, Limits, Activity), then Setup (Agents, the mock's
/// `agents-config`, D33, then Settings, PT7, PT-R7; mock D48). The order is also the ⌘1 to ⌘9 order (RD39,
/// `FrameRoute.page(forShortcut:)`); Settings keeps ⌘, and takes no number (`shortcutPages`).
///
/// This is the page part of the one route value (plan AR5, `FrameRoute`). The raw value is the page's
/// `SPACEVIBE_SHOT_SCREEN` key.
enum FramePage: String, CaseIterable, Identifiable, Sendable {
    case inbox, skills, subagents, hooks, rules, clean, limits, activity, agents, settings

    /// The sidebar's groups, in order; their pages in order make `allCases`. The first has no label (Inbox stands alone).
    enum SidebarGroup: String, CaseIterable, Identifiable, Sendable {
        case inbox, equipment, upkeep, setup

        var id: String { rawValue }

        /// The group label (`.nav-label`); nil for the unlabelled first group.
        var title: String? {
            switch self {
            case .inbox: nil
            case .equipment: "Equipment"
            case .upkeep: "Upkeep"
            case .setup: "Setup"
            }
        }

        var pages: [FramePage] { FramePage.allCases.filter { $0.group == self } }
    }

    var id: String { rawValue }

    /// The pages ⌘1, ⌘2 … open, in sidebar order: every page but Settings, which keeps the macOS ⌘, (`FrameCommandMap`).
    static var shortcutPages: [FramePage] { allCases.filter { $0 != .settings } }

    var title: String {
        switch self {
        case .inbox: "Inbox"
        case .clean: "Clean"
        case .skills: "Skills"
        case .subagents: "Subagents"
        case .hooks: "Hooks"
        case .rules: "Rules"
        case .limits: "Limits"
        case .activity: "Activity"
        case .agents: "Agents"
        case .settings: "Settings"
        }
    }

    var group: SidebarGroup {
        switch self {
        case .inbox: .inbox
        case .skills, .subagents, .hooks, .rules: .equipment
        case .clean, .limits, .activity: .upkeep
        case .agents: .setup
        case .settings: .setup
        }
    }

    /// The page's Lucide icon, the same in the sidebar and in the header's icon tile (mock D13). Neutral everywhere in the
    /// frame (D39 4).
    var icon: FrameIcon {
        switch self {
        case .inbox: .inbox
        case .clean: .clean
        case .skills: .skills
        case .subagents: .subagents
        case .hooks: .hooks
        case .rules: .rules
        case .limits: .limits
        case .activity: .activity
        // The mock's nav key `terminal` draws Lucide `square-terminal` (`system.md` section 1, "Icons").
        case .agents: .terminalWindow
        case .settings: .gear
        }
    }

    /// The category tone a page's rows and inspector tint their kind icon with (FE-C2); the frame's own icons stay neutral.
    var categoryTone: Color? {
        switch self {
        case .skills: ColorRole.toneSkills
        case .subagents: ColorRole.toneSubagents
        case .hooks: ColorRole.toneHooks
        case .rules: ColorRole.toneRules
        case .inbox, .clean, .limits, .activity, .agents, .settings: nil
        }
    }

    /// The header's one-sentence subtitle (the mock's `head(sub, …)` per page), sentence case. Only what the page shows today:
    /// the mock's "in 24 days" is left out, because the shell does not know the span of the logs it read.
    var subtitle: String {
        switch self {
        case .inbox: "What needs you now, grouped by the job it belongs to"
        case .skills: "Every skill you have, which agents carry it, and how many sessions used it"
        case .subagents: "Every subagent you have, which agents carry it, and how many sessions used it"
        case .hooks: "Which command each agent runs on which event, how often it ran, and where it failed"
        case .rules: "What each agent may do, file by file, and which permissions open a whole tool"
        case .clean: "What your agents leave on disk, and what can go to the Trash"
        case .limits: "How much of each usage window is left, and whether you are using it faster than time passes"
        case .activity: "Which agent sessions are running now, and what each one is doing"
        // The mock's "which five lead every page" is not what pins do today: they pick the agents Balance compares (RD55).
        case .agents: "Which coding agents SpaceVibe reads, and which ones Balance compares"
        case .settings: "How SpaceVibe looks, what it reads and when it updates"
        }
    }

    /// The Agents page's table takes the wider list column (`.split-agents`: 680, 560 below 1360; `system.md` section 2).
    var hasWideList: Bool { self == .agents }

    /// Whether the page has a right panel (the mock's split): every page has one; Clean's came with the dark mock (PT-R4).
    var hasInspector: Bool { true }
}
