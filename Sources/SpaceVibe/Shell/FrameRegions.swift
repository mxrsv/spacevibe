import SwiftUI

/// Which region draws each page of the frame. A region adds one `case` here when it is built; every other page keeps the
/// "Not built yet" state (plan FE-P9 shape). `AppFrame` asks this by default.
extension FramePageContent {
    @MainActor
    static func region(_ page: FramePage, model: FrameModel) -> FramePageContent {
        // Every page but Agents shows the pinned agents only (MC-R18, ND20). With none pinned it says so instead of an empty list,
        // and while the core cannot say which agents are pinned it says that, never showing every agent instead.
        if page != .agents {
            if model.store.snapshot.agents == nil, case .failed(let message) = model.store.states[.agents] {
                return .agentsUnreadable(page, message: message, model: model)
            }
            if let agents = model.store.snapshot.agents, agents.pinned.isEmpty {
                return .nonePinned(page, model: model)
            }
        }
        switch page {
        case .inbox: return .inbox(model: model)
        case .skills: return SkillsFrame.content(model: model)
        case .subagents: return SubagentsFrame.content(model: model)
        case .hooks: return HooksFrame.content(model: model)
        case .rules: return RulesFrame.content(model: model)
        case .limits: return LimitsRegion.content(model)
        case .activity: return ActivityPage.content(model)
        case .clean: return .clean(model: model)
        case .agents: return AgentsFrame.content(model: model)
        }
    }

    /// A page while `clis.state` has never been read: the core's sentence, Try Again and the way to the Agents page.
    @MainActor
    static func agentsUnreadable(_ page: FramePage, message: String, model: FrameModel) -> FramePageContent {
        FramePageContent(
            help: page.help,
            body: AnyView(PageEmptyState(icon: .warning, title: FrameNonePinnedWording.unreadableTitle, text: message) {
                HStack(spacing: SpaceRole.step8) {
                    Button { Task { await model.store.refresh(force: true) } } label: { PushButtonLabel("Try Again", icon: .arrowClockwise) }
                        .buttonStyle(PushButtonStyle(.control))
                        .focusEffectDisabled()
                    Button { model.router.open(.agents) } label: { PushButtonLabel(FrameNonePinnedWording.open) }
                        .buttonStyle(PushButtonStyle(.control))
                        .focusEffectDisabled()
                }
            }),
            inspector: page.hasInspector ? AnyView(PageEmptyState(icon: .pushPin, text: FrameNonePinnedWording.inspector)) : nil)
    }

    /// A page while no agent is pinned: the reason and the way to the Agents page.
    @MainActor
    static func nonePinned(_ page: FramePage, model: FrameModel) -> FramePageContent {
        FramePageContent(
            help: page.help,
            body: AnyView(PageEmptyState(icon: page.icon, title: FrameNonePinnedWording.title,
                                         text: FrameNonePinnedWording.text(page)) {
                Button { model.router.open(.agents) } label: { PushButtonLabel(FrameNonePinnedWording.open) }
                    .buttonStyle(PushButtonStyle(.control))
                    .focusEffectDisabled()
            }),
            inspector: page.hasInspector ? AnyView(PageEmptyState(icon: .pushPin, text: FrameNonePinnedWording.inspector)) : nil)
    }
}

enum FrameNonePinnedWording {
    static let title = "No agent is pinned"
    static let unreadableTitle = "SpaceVibe cannot tell which agents are pinned"
    static func text(_ page: FramePage) -> String { "\(page.title) shows the pinned agents. Pin one on the Agents page." }
    static let open = "Open Agents"
    static let inspector = "Pin an agent to see its details here."
}
