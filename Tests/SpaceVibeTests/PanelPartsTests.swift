import SwiftUI
import Testing
@testable import SpaceVibe

/// The logic inside the dark mock's part C components (PT-R2): the panel's agent rows, the sheet's width, the reading foot's
/// wording, the toast tones and the confirmation's emphasis.
@Suite("Mock parts C: right panel, pending parts, overlays")
struct PanelPartsTests {
    @Test("an agent's usage meter is its share of the top count, clamped, and absent with no split or no count")
    func agentUsageShare() {
        #expect(PanelAgentUsage.sessions(40, top: 40).share == 1)
        #expect(abs((PanelAgentUsage.sessions(27, top: 40).share ?? 0) - 0.675) < 0.000_001)
        #expect(PanelAgentUsage.sessions(50, top: 40).share == 1)
        #expect(PanelAgentUsage.sessions(-3, top: 40).share == 0)
        #expect(PanelAgentUsage.sessions(5, top: 0).share == 0)
        #expect(PanelAgentUsage.unknown.share == nil)
        #expect(PanelAgentUsage.hidden.share == nil)
    }

    @Test("copies are said in amber, and only copies (mock D26)")
    func agentSource() {
        #expect(PanelAgentSource.copiesLine(3) == "reads 3 copies")
        #expect(PanelAgentSource.copiesLine(1) == "reads 1 copy")
        #expect(PanelAgentSource.copies(2).isWarning)
        #expect(!PanelAgentSource.text("own folder").isWarning)
        #expect(!PanelAgentSource.path("~/.agents/skills").isWarning)
        #expect(!PanelAgentSource.none.isWarning)
    }

    @Test("the panel sheet is min(460, the split's width) wide (mock S96)")
    func sheetWidth() {
        #expect(PanelRole.sheetWidth(available: 900) == 460)
        #expect(PanelRole.sheetWidth(available: 460) == 460)
        #expect(PanelRole.sheetWidth(available: 320) == 320)
        #expect(PanelRole.sheetWidth(available: -1) == 0)
    }

    @Test("the reading foot names the path and the agent step")
    func readingFoot() {
        #expect(ReadingFootText.agentStep(2, of: 5) == "agent 2 of 5")
        #expect(ReadingFootText.spoken(path: "~/.codex/skills", step: "agent 2 of 5") == "Reading ~/.codex/skills, agent 2 of 5")
        #expect(ReadingFootText.spoken(path: nil, step: nil) == "Reading")
    }

    @Test("a toast's tone picks its glyph and colour: green done, amber partial, red only when refused")
    func toastTones() {
        #expect(ToastCardTone.done.icon == .checkCircleFill)
        #expect(ToastCardTone.partial.icon == .warning)
        #expect(ToastCardTone.refused.icon == .xCircleFill)
        #expect(!ToastCardTone.done.alignsTop)
        #expect(ToastCardTone.partial.alignsTop && ToastCardTone.refused.alignsTop)
        #expect(Set([ToastCardTone.done, .partial, .refused].map(\.spokenState)).count == 3)
    }

    @Test("the confirmation sets its key fact (the pid) apart, and draws the plain sentence when it is absent")
    func confirmEmphasis() {
        let sentence = "Sends SIGTERM to pid 48211. Unsaved work in that session may be lost."
        let parts = ConfirmCard<EmptyView, EmptyView>.split(sentence, emphasis: "48211")
        #expect(parts?.before == "Sends SIGTERM to pid ")
        #expect(parts?.emphasis == "48211")
        #expect(parts?.after == ". Unsaved work in that session may be lost.")
        #expect(ConfirmCard<EmptyView, EmptyView>.split(sentence, emphasis: nil) == nil)
        #expect(ConfirmCard<EmptyView, EmptyView>.split(sentence, emphasis: "") == nil)
        #expect(ConfirmCard<EmptyView, EmptyView>.split(sentence, emphasis: "99999") == nil)
    }
}
