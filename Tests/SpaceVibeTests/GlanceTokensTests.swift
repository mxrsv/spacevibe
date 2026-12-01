import SwiftUI
import Testing
@testable import SpaceVibe

/// RB-R9: the glance widget's tokens (spec `docs/specs/2026-11-20-spacevibe-redesign.md`, RD34, RD-R3): the design system's
/// surface and text roles, while the state colours stay the widget's own (GW20, GW22). And a click that falls back to
/// SpaceVibe goes into the frame's route (GW6, LC-R7).
@MainActor
@Suite("Glance tokens and frame route")
struct GlanceTokensTests {
    /// A controller over throwaway preferences; it is never started.
    private func controller() -> GlanceController {
        GlanceController(preferences: GlancePreferences(defaults: UserDefaults(suiteName: "dev.spacevibe.tests.glance-tokens")!),
                         countdown: LimitsCountdownPreferences(defaults: nil), makeCore: { UnservedCore() })
    }

    @Test("the widget's set takes the design system's surface and text roles")
    func redesign() {
        let set = GlanceTokens.redesign
        #expect(set.ground == ColorRole.groupSurface)
        #expect(set.edge == ColorRole.hairline)
        #expect(set.ink(.primary) == ColorRole.ink)
        #expect(set.ink(.secondary) == ColorRole.ink2)
        #expect(set.ink(.tertiary) == ColorRole.ink3)
        #expect(GlanceTokens.TextRole.allCases.allSatisfy { $0.typeRole.face == .text })
    }

    @Test("the state colours stay the widget's own (GW20, GW22)")
    func stateColoursKept() {
        #expect(GlanceTokens.redesign.ink(.warn) == TextTone.warn.color)
        #expect(GlanceTokens.redesign.ink(.danger) == TextTone.danger.color)
    }

    @Test("the pill opens Limits on its Window and a session click opens Activity on it, once the frame's router is set")
    func routeIntoFrame() {
        let controller = controller()
        #expect(!controller.routeIntoFrame(.limits(windowID: "claude:five_hour")))

        let router = FrameRouter(FrameRoute(page: .skills, selection: "skill:x"))
        controller.frame = router
        #expect(controller.routeIntoFrame(.limits(windowID: "claude:five_hour")))
        #expect(router.route == FrameRoute(page: .limits, selection: "claude:five_hour"))
        #expect(controller.routeIntoFrame(.activity(itemID: "codex:s1")))
        #expect(router.route == FrameRoute(page: .activity, selection: "codex:s1"))
    }

    @Test("the countdown window's id is the Limits row id the frame selects (LC-R7)")
    func countdownIDMatchesRow() throws {
        let now = LimitsFrameShotData.now
        let counting = GlanceCountdown.counting(LimitsFrameShotData.normal.limits, now: now, weeklyLead: .standard)
        let window = try #require(counting.first)
        let cards = LimitsFrameShotData.Scenario.normal.cards
        #expect(cards.rowIDs.contains(window.id))
    }

    @Test("every strip the controller lays out or measures draws with the controller's tokens, so a slot outline matches the widget")
    func measuredStripUsesTokens() throws {
        let source = try String(contentsOf: StyleBoundaryTests.appSources.appendingPathComponent("Glance/GlanceController.swift"),
                                encoding: .utf8)
        // The strip views set as a host's root view (`stripHost`, `measureStrip`): each passes `tokens:` in the same statement.
        let statements = source.components(separatedBy: ".rootView = GlanceStripView(").dropFirst()
        #expect(statements.count == 2)
        for statement in statements {
            let call = statement.prefix { $0 != "}" }
            #expect(call.contains("tokens: tokens"), "\(call)")
        }
    }
}

