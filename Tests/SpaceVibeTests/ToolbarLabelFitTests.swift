import AppKit
import SwiftUI
import Testing
@testable import SpaceVibe

/// RD52: the header button's label stays short at worst-case counts (Activity's Stop, Hooks' and Rules' Remove), so the
/// header's tools never take more than the search field and one field-wide button beside the title (PT-R3: the header
/// button has a natural width, min 98). Measured as drawn: the button at its ideal width.
@Suite("Header button labels stay short")
@MainActor
struct ToolbarLabelFitTests {
    @Test("Stop and Remove at four- and five-digit counts are no wider than the 260 pt header search", arguments: [1_006, 99_999])
    func fits(count: Int) throws {
        let ticked = (0..<count).map { "claude:s\($0)" }
        let stop = try #require(stopTitle(ticked: ticked))
        let labels: [(String, FrameIcon)] = [
            (stop, .square),
            (HooksFrame.removeSelectedTitle(count), .trash),
            (RulesFrame.removeSelectedTitle(count), .trash),
        ]
        for (title, icon) in labels {
            let width = try idealWidth(title, icon: icon)
            #expect(width <= ChromeRole.headerSearchWidth, "\(title) is \(width) pt wide")
        }
    }

    @Test("the whole sentence moves to the tooltip and VoiceOver")
    func help() {
        #expect(HooksFrame.removeSelectedHelp(104) == "Remove 104 selected Hooks" && HooksFrame.removeSelectedHelp(1) == "Remove 1 selected Hook")
        #expect(HooksFrame.removeSelectedTitle(0) == "Select")
        #expect(RulesFrame.removeSelectedHelp(1_006) == "Remove 1,006 selected rules")
        #expect(RulesFrame.removeSelectedTitle(1_006) == "Remove 1,006" && HooksFrame.removeSelectedTitle(104) == "Remove 104")
    }

    /// Activity's select-mode `Stop N…` with `ticked` sessions running.
    private func stopTitle(ticked: [String]) -> String? {
        let sessions = ticked.map { id in
            var session = FrameTestData.session(String(id.dropFirst("claude:".count)), cli: .claude, state: .running)
            session.pid = 100
            return session
        }
        var snapshot = FrameTestData.snapshot(FrameTestData.loadout())
        snapshot.activity = CoreActivityReport(sessions: sessions, failures: [], files: [], unmeasurable: [],
                                               stats: CoreActivityStats(logs: 1, truncated: 0))
        let world = FrameWorld(snapshot: snapshot, now: FrameTestData.now)
        var input = ActivityPageInput(clis: world.clis, sessions: world.sessions, failures: [], hasReport: true, source: .ready,
                                      figure: world.figure(for: .activity, loading: [], failed: []), now: FrameTestData.now,
                                      calendar: Calendar(identifier: .gregorian))
        input.ticked = Set(ticked)
        let data = ActivityPageData(input)
        #expect(data.picks.count == ticked.count, "every ticked session is stoppable")
        return data.stopPicksTitle
    }

    private func idealWidth(_ title: String, icon: FrameIcon) throws -> CGFloat {
        let button = CommandButton(title, icon: icon, size: .header) {}
            .fixedSize()
        let renderer = ImageRenderer(content: button.environment(\.isShotRendering, true))
        renderer.scale = 1
        return CGFloat(try #require(renderer.cgImage).width)
    }
}
