import Foundation
import SwiftUI
import Testing
@testable import SpaceVibe

/// PT-R4: what the Limits page of the dark mock shows in every state (`src/pages/limits.mjs`, mock L1 to L9; RD30, RD24, RD33,
/// RD-R10, RD54), from synthetic readings only (`LimitsFrameShotData`, S-R2).
@MainActor
@Suite("Limits page (dark mock)")
struct LimitsPageTests {
    private typealias Data = LimitsFrameShotData
    private let now = LimitsFrameShotData.now

    private func page(_ limits: CoreLimitsResult?, registry: [CoreRegistryCLI] = LimitsFrameShotData.registry,
                      state: FrameSourceState? = .ready, lead: WeeklyCountdownLead = .standard,
                      hidden: Set<String> = []) -> (LimitsPage, FrameWorld) {
        var snapshot = FrameSnapshot()
        snapshot.registry = registry
        snapshot.limits = limits
        var facts = FrameFacts()
        facts.hidden = hidden
        let world = FrameWorld(snapshot: snapshot, facts: facts, now: now)
        return (LimitsPage(world: world, state: state, now: now, weeklyLead: lead), world)
    }

    private func row(_ page: LimitsPage, _ id: String) throws -> LimitsPage.Row {
        try #require(page.row(id))
    }

    // MARK: The mock's default state (`limits`)

    @Test("normal: one group per agent in registry order, Gemini left out, the hero is the Window behind pace and equals the sidebar")
    func normal() throws {
        let (page, world) = page(Data.normal)
        #expect(page.phase == .read)
        #expect(page.groups.map(\.cliID) == ["claude", "codex"])
        #expect(page.unmeasurable.isEmpty)
        #expect(page.rowIDs == ["claude:five_hour", "claude:seven_day", "codex:primary", "codex:secondary"])
        #expect(page.hero == LimitsPage.Hero(id: "claude:seven_day", value: "77%", label: "Left · weekly window", agent: "Claude Code",
                                             sub: "Behind pace · resets in 6d 4h", tone: .amber))
        // AR3: the hero and the sidebar read the same Window and the same figure.
        #expect(world.heroWindow?.id == "claude:seven_day")
        #expect(FrameSidebarValue(figure: world.figure(for: .limits, loading: [], failed: []), page: .limits).text == "77% left")
        #expect(page.groups.map(\.note) == ["Read 4 min ago · status line", "Pro plan · read 11 min ago · session log"])
    }

    @Test("the three tiles: Windows measured with the agents, the next reset counting with its Window, no agent unmeasurable")
    func tiles() {
        let (page, _) = page(Data.normal)
        #expect(page.windows == LimitsPage.Tile(value: "4", unit: "measured", sub: "Claude Code · Codex"))
        #expect(page.nextReset == LimitsPage.Tile(value: "48:00", unit: "", sub: "Codex 5-hour · 3:18 PM"))
        #expect(page.unmeasurableTile == LimitsPage.Tile(value: "0", unit: "agents", sub: "All agents measured"))
    }

    @Test("rows: the judgement, the word and glyph, the reset slot counting in the last hour and a span otherwise (mock L2, L5)")
    func rows() throws {
        let (page, _) = page(Data.normal)
        let weekly = try row(page, "claude:seven_day")
        #expect(weekly.judgement == .behind)
        #expect(weekly.word(now: now) == "Behind pace")
        #expect(weekly.glyph?.icon == .circleExclamationPoint)
        #expect(weekly.share == "77%")
        #expect(weekly.timeLeftRounded == 88)
        #expect(weekly.reset(at: now) == .span("in 6d 4h"))
        #expect(weekly.judgement.tone == .behind)

        let five = try row(page, "claude:five_hour")
        #expect(five.judgement == .onPace)
        #expect(five.word(now: now) == nil)
        #expect(five.glyph == nil)
        #expect(five.reset(at: now) == .span("in 2h 08m"))

        let counting = try row(page, "codex:primary")
        #expect(counting.judgement == .onPace)
        guard case .countdown(let clock, let at, _) = counting.reset(at: now) else {
            Issue.record("the Codex 5-hour Window counts its last hour")
            return
        }
        #expect(clock == "48:00")
        #expect(at == "3:18 PM")
        #expect(LimitsFrame.tick(counting).map { abs($0 - 0.16) < 0.001 } == true)
    }

    @Test("the panel of the selected Window: title, sub-line, figures, verdict and facts (mock `detail`)")
    func panel() throws {
        let (page, _) = page(Data.normal)
        // Nothing selected: the hero's Window, as the mock opens.
        let shown = try #require(page.panelRow(selection: nil))
        #expect(shown.id == "claude:seven_day")
        let facts = LimitsPanelFacts(shown, now: now)
        #expect(facts.title == "Weekly window")
        #expect(facts.subLine == "Window · Claude Code · behind pace")
        #expect(facts.stats.map(\.label) == ["Left", "Time left", "Resets in"])
        #expect(facts.stats.map(\.figure) == ["77%", "88%", "6d 4h"])
        #expect(facts.badge == "Behind pace")
        #expect(facts.badgeTone == .amber)
        #expect(facts.verdict == "Used faster than time is passing: 23% of the window is used, 12% of its time has gone.")
        #expect(facts.facts == [PanelFact(label: "Window length", value: "7 days"),
                                PanelFact(label: "Reading", value: "4 min ago · status line")])
        // A picked row wins; a row that left falls back to the hero's.
        #expect(page.panelRow(selection: "codex:secondary")?.id == "codex:secondary")
        #expect(page.panelRow(selection: "codex:gone")?.id == "claude:seven_day")
        let counting = LimitsPanelFacts(try row(page, "codex:primary"), now: now)
        #expect(counting.stats.last == PanelStat(label: "Resets in", figure: "48:00", unit: "3:18 PM"))
        #expect(counting.badge == "On pace")
        #expect(counting.verdict.hasPrefix("Used slower than time is passing: 29% of the window is used, 84% of its time has gone."))
    }

    @Test("the first-row rule picks the hero's row first; the search keeps matching rows and drops emptied groups")
    func selectionAndSearch() {
        let (page, _) = page(Data.normal)
        #expect(page.selectionOrder(page.rowIDs).first == "claude:seven_day")
        #expect(page.selectionOrder(["codex:primary"]) == ["codex:primary"])
        let codex = page.groups(matching: FrameSearchQuery("codex weekly"))
        #expect(codex.map(\.cliID) == ["codex"])
        #expect(codex.flatMap(\.rows).map(\.id) == ["codex:secondary"])
        #expect(page.groups(matching: FrameSearchQuery("nothing")).isEmpty)
        #expect(page.groups(matching: FrameSearchQuery("")).count == 2)
    }

    @Test("at the 24 h lead a weekly Window counts in H:MM:SS; at the default lead it does not (LC-R1, LC-R2)")
    func weeklyLead() throws {
        let result = CoreLimitsResult(limits: [
            Data.entry(.claude, [Data.window("seven_day", 10080, used: 88, resetsIn: 23 * 60 + 12.1)], source: .claudeStatusline, readAgo: 12),
        ])
        let (long, _) = page(result, lead: .hours24)
        guard case .countdown(let clock, _, _) = try row(long, "claude:seven_day").reset(at: now) else {
            Issue.record("the weekly Window counts at the 24 h lead")
            return
        }
        #expect(clock == "23:12:06")
        let (short, _) = page(result)
        #expect(try row(short, "claude:seven_day").countdown(at: now) == nil)
        #expect(long.redrawInterval(now: now) == LimitsCountdown.tick)
        #expect(short.redrawInterval(now: now) == LimitsPage.minuteInterval)
    }

    // MARK: The mock's edge state (`limits-edge`)

    @Test("edge: over the limit leads, 4% left with no length is almost used up, an 8 h old reading is shown but not judged")
    func edge() throws {
        let (page, world) = page(Data.edge)
        #expect(page.hero == LimitsPage.Hero(id: "claude:five_hour", value: "0%", label: "Left · 5-hour window", agent: "Claude Code",
                                             sub: "Over the limit · resets in 1h 54m", tone: .red))
        // RD54: the sidebar says Over limit, never 0% left.
        #expect(FrameSidebarValue(figure: world.figure(for: .limits, loading: [], failed: []), page: .limits).text == "Over limit")
        let over = try row(page, "claude:five_hour")
        #expect(over.judgement == .over)
        #expect(over.glyph?.icon == .warning)
        #expect(LimitsPanelFacts(over, now: now).verdict == "All of this window is used. It opens again at 4:24 PM.")
        let opus = try row(page, "claude:opus_only")
        #expect(opus.name == "Opus only")
        #expect(opus.judgement == .low)
        #expect(opus.word(now: now) == "Almost used up")
        #expect(LimitsFrame.tick(opus) == nil)
        let opusFacts = LimitsPanelFacts(opus, now: now)
        #expect(opusFacts.badge == "At 5% or less")
        #expect(opusFacts.verdict == LimitsPanelFacts.noLengthText)
        #expect(opusFacts.facts.first == PanelFact(label: "Window length", value: "Not recorded"))
        #expect(opusFacts.stats.map(\.label) == ["Left", "Resets in"])
        let old = try row(page, "codex:secondary")
        #expect(old.judgement == .old)
        #expect(old.word(now: now) == "Read 8 hours ago")
        #expect(old.judgement.tone == .stale)
        #expect(LimitsPanelFacts(old, now: now).verdict == "The last reading is 8 hours old. It is shown, not judged, until a newer one arrives.")
        #expect(page.windows == LimitsPage.Tile(value: "4", unit: "measured", sub: "1 reading is old", tone: .amber))
        #expect(page.nextReset == LimitsPage.Tile(value: "1h 54m", unit: "", sub: "Claude Code · 4:24 PM"))
        #expect(page.groups.map(\.note) == ["Read 3 min ago · usage cache", "Pro plan · read 8 hours ago · session log"])
    }

    @Test("a Window past its reset reads ? and Reset passed, never 0%, and no tick")
    func passed() throws {
        let result = CoreLimitsResult(limits: [
            Data.entry(.claude, [Data.window("five_hour", 300, used: 62, resetsIn: -20, current: false), Data.claudeWeekly],
                       source: .claudeStatusline, readAgo: 3),
        ])
        let (page, _) = page(result)
        let passed = try row(page, "claude:five_hour")
        #expect(passed.judgement == .passed)
        #expect(passed.share == "?")
        #expect(passed.reset(at: now) == .plain("Reset passed"))
        #expect(LimitsFrame.tick(passed) == nil)
        #expect(passed.countdownLead == nil)
        #expect(LimitsPanelFacts(passed, now: now).stats.last == PanelStat(label: "Resets in", figure: "–", unit: "passed"))
        #expect(page.hero?.id == "claude:seven_day")
    }

    @Test("a fresh Window with no length is not judged by pace but still leads at 5% left or less (RD30, RD-A9)")
    func noLength() throws {
        let result = CoreLimitsResult(limits: [
            Data.entry(.claude, [Data.window("opus", nil, used: 50, resetsIn: 600)], readAgo: 1),
        ])
        let (page, _) = page(result)
        let opus = try row(page, "claude:opus")
        #expect(opus.judgement == .noLength)
        #expect(opus.word(now: now) == nil)
        #expect(LimitsPanelFacts(opus, now: now).badge == "Not judged")
        #expect(page.hero?.sub == "Lowest left · resets in 10h 00m")
    }

    @Test("a Window in the first tenth of its time is not judged yet")
    func early() throws {
        let result = CoreLimitsResult(limits: [
            Data.entry(.claude, [Data.window("five_hour", 300, used: 30, resetsIn: 290)], source: .claudeStatusline, readAgo: 1),
        ])
        let (page, _) = page(result)
        let early = try row(page, "claude:five_hour")
        #expect(early.judgement == .early)
        #expect(LimitsPanelFacts(early, now: now).subLine == "Window · Claude Code · too early to judge")
    }

    // MARK: Measuring, failed, stale (`limits-measuring`, the states sheet)

    @Test("measuring: every agent with limits waits in its group, the hero and tiles are pending, no row is selectable")
    func measuring() {
        let (page, _) = page(nil, state: .loading)
        #expect(page.phase == .reading)
        #expect(page.groups.map(\.body) == [.reading, .reading])
        #expect(page.hero == nil)
        #expect(page.windows.value == nil && page.nextReset.value == nil && page.unmeasurableTile.value == nil)
        #expect(page.windows.sub == "Waiting")
        #expect(page.rowIDs.isEmpty)
        #expect(Data.Scenario.measuring.sidebarValue.isPending)
    }

    @Test("a failed first read is the failed card alone; a failed refresh keeps the data under the stale banner")
    func failed() {
        let (first, _) = page(nil, state: .failed("The core could not be started."))
        #expect(first.phase == .failed("The core could not be started."))
        #expect(first.groups.isEmpty)
        #expect(first.hero == nil)
        let (later, _) = page(Data.normal, state: .failed("The core could not be started."))
        #expect(later.phase == .read)
        #expect(later.isStale)
        #expect(later.groups.count == 2)
        #expect(!self.page(Data.normal).0.isStale)
    }

    // MARK: Agents without a reading

    @Test("Claude Code with no reading offers Copy Install Command; the hero falls back to the lowest left, on pace")
    func empty() throws {
        let (page, _) = page(Data.empty)
        #expect(page.groups.map(\.body).first == .noSnapshot)
        #expect(page.groups.first?.rows.isEmpty == true)
        #expect(page.hero?.id == "codex:secondary")
        #expect(page.hero?.sub == "On pace · resets in 4d 6h")
    }

    @Test("Copy Install Command copies the status-line capture's install line for the bundled core (RD24); the app never runs it")
    func installCommand() {
        let helper = URL(fileURLWithPath: "/Applications/Space Vibe's.app/Contents/Helpers/spacevibe")
        let command = LimitsPage.installCommand(helper: helper)
        #expect(command == StatuslineCommand.capture(helper: helper, subcommand: "install"))
        #expect(command.hasSuffix("' statusline install"))
        #expect(LimitsPage.copiedMessage == "Copied to the clipboard")
    }

    @Test("an unreadable record is a group with Try Again, its Windows out of the hero")
    func unreadable() {
        let result = CoreLimitsResult(limits: [
            Data.entry(.claude, [Data.claudeFiveHour, Data.claudeWeekly], source: .claudeStatusline, readAgo: 12),
            Data.entry(.codex, [], readAgo: 0, state: .unreadable),
        ])
        let (page, _) = page(result)
        #expect(page.groups.map(\.body).last == .unreadable)
        #expect(page.hero?.id?.hasPrefix("claude:") == true)
        #expect(LimitsPage.unreadableText("Codex") == "Codex's limit record could not be read, so its Windows are Unmeasurable, not 0%.")
    }

    @Test("Codex with no reading yet says so, without the install command (that is Claude Code's status line)")
    func codexNotRecorded() {
        let result = CoreLimitsResult(limits: [Data.entry(.codex, [], readAgo: 0, state: .notRecorded)])
        #expect(page(result).0.groups.map(\.body) == [.note("No Codex turn has logged limits yet.")])
    }

    // MARK: N agents (RD-R10)

    @Test("agents without limit data collapse into one Unmeasurable line in registry order; not installed is left out")
    func unmeasurable() {
        let none = CoreRegistrySupports(skill: true, agent: true, hook: true, rule: true, logs: true, limits: false)
        let registry = Data.registry + ["Cursor CLI", "OpenCode"].map { CoreRegistryCLI(id: $0.lowercased(), name: $0, supports: none) }
        let (many, _) = page(Data.normal, registry: registry)
        #expect(many.groups.map(\.cliID) == ["claude", "codex"])
        #expect(many.unmeasurable.map(\.name) == ["Cursor CLI", "OpenCode"])
        #expect(many.unmeasurableText == "Cursor CLI and OpenCode keep no limit reading")
        #expect(many.unmeasurableTile == LimitsPage.Tile(value: "2", unit: "agents", sub: "No limit reading"))

        let result = CoreLimitsResult(limits: [
            Data.entry(.claude, [], readAgo: 0, state: .notInstalled),
            Data.entry(.codex, [], readAgo: 0, state: .notMeasurable),
        ])
        let (states, _) = page(result, registry: registry)
        #expect(states.groups.isEmpty)
        #expect(states.unmeasurable.map(\.name) == ["Codex", "Cursor CLI", "OpenCode"])
        #expect(states.unmeasurableText == "Codex, Cursor CLI and OpenCode keep no limit reading")
        #expect(states.hero?.id == nil)
        #expect(states.hero?.value == "?")

        let measuredEmpty = CoreLimitsResult(limits: [Data.entry(.codex, [], readAgo: 1)])
        #expect(page(measuredEmpty).0.unmeasurable.map(\.name) == ["Claude Code", "Codex"])
        #expect(page(Data.normal, hidden: ["claude"]).0.groups.map(\.cliID) == ["codex"])
    }

    // MARK: Region and shots

    @Test("the region has the panel and the search, no filter row and no header button (D69: no Refresh)")
    func region() {
        let model = FrameModel(core: UnservedCore(), toasts: ToastCenter(announce: false), route: FrameRoute(page: .limits))
        let content = FramePageContent.region(.limits, model: model)
        #expect(content.inspector != nil)
        #expect(content.ownsPanel)
        #expect(content.hero != nil)
        #expect(content.searchItems == "windows")
        #expect(content.headerButton == nil)
        #expect(content.filters == nil)
        #expect(FramePage.limits.hasInspector)
    }

    @Test("every shot scenario builds, and its sidebar value is the hero's figure")
    func shotScenarios() {
        for scenario in Data.Scenario.allCases {
            let page = scenario.page
            let sidebar = scenario.sidebarValue
            switch page.phase {
            case .reading: #expect(sidebar.isPending, "\(scenario)")
            case .failed: #expect(sidebar.text == "Unmeasurable", "\(scenario)")
            case .read:
                let hero = page.hero?.value ?? ""
                #expect(sidebar.text == FrameSidebarValue.overLimit || sidebar.text == "\(hero) left", "\(scenario)")
            }
        }
        #expect(Data.Scenario.normal.fileState == nil)
        #expect(Data.Scenario.edge.fileState == "edge")
    }

    @Test("the judgement maps onto the meter's tone: amber behind, red over or low, dim when not judged")
    func tones() {
        let tones = [LimitsPage.Judgement.onPace, .early, .noLength, .inactive, .behind, .over, .low, .old, .passed].map(\.tone)
        #expect(tones == [.onPace, .onPace, .onPace, .onPace, .behind, .over, .over, .stale, .stale])
        #expect(LimitsPanelFacts.length(300) == "5 hours")
        #expect(LimitsPanelFacts.length(10080) == "7 days")
        #expect(LimitsPanelFacts.length(90) == "90 minutes")
        #expect(LimitsPanelFacts.length(nil) == "Not recorded")
    }

    // MARK: RB-F2 (RD46)

    @Test("the mock's time wording: \"3:12 PM\", \"Mon 9:00 AM\", \"Dec 1\"; \"42s\", \"42m\", \"4h 06m\", \"4d 18h\"; \"7 hours ago\"")
    func clockWording() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 19, hour: 13, minute: 0))!
        let at = { (days: Int, hour: Int, minute: Int) in calendar.date(byAdding: DateComponents(day: days, hour: hour - 13, minute: minute), to: now)! }
        #expect(LimitsClockWording.clock(at(0, 15, 12), now: now, calendar: calendar) == "3:12 PM")
        #expect(LimitsClockWording.clock(at(4, 9, 0), now: now, calendar: calendar) == "Mon 9:00 AM")
        #expect(LimitsClockWording.clock(at(12, 0, 0), now: now, calendar: calendar) == "Dec 1")
        #expect(LimitsClockWording.clock(at(-365, 9, 0), now: now, calendar: calendar) == "Nov 19, 2025")
        #expect(LimitsClockWording.clock(at(50, 9, 0), now: now, calendar: calendar) == "Jan 8, 2027")
        #expect(LimitsClockWording.span(42) == "42s")
        #expect(LimitsClockWording.span(42 * 60) == "42m")
        #expect(LimitsClockWording.span(246 * 60) == "4h 06m")
        #expect(LimitsClockWording.span((4 * 24 + 18) * 3600) == "4d 18h")
        #expect(LimitsClockWording.span(-5) == "0s")
        #expect(LimitsClockWording.ago(20) == "just now")
        #expect(LimitsClockWording.ago(12 * 60) == "12 min ago")
        #expect(LimitsClockWording.ago(3600) == "1 hour ago")
        #expect(LimitsClockWording.ago(7 * 3600) == "7 hours ago")
        #expect(LimitsClockWording.ago(50 * 3600) == "2 days ago")
        #expect(LimitsWording.span(246 * 60) == "4 h 6 min")
    }

    @Test("percentages keep one decimal in the hero, the rows and the sidebar alike (RD46)")
    func oneDecimal() throws {
        let result = CoreLimitsResult(limits: [
            Data.entry(.claude, [Data.window("five_hour", 300, used: 95.4, resetsIn: 280)], source: .claudeStatusline, readAgo: 1),
        ])
        let (page, world) = page(result)
        let row = try row(page, "claude:five_hour")
        #expect(row.left == 4.6)
        #expect(row.share == "4.6%")
        #expect(row.judgement == .low)
        #expect(page.hero?.value == "4.6%")
        #expect(FrameSidebarValue(figure: world.figure(for: .limits, loading: [], failed: []), page: .limits).text == "4.6% left")
    }
}
