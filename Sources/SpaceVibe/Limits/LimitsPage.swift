import Foundation

/// What the Limits page of the dark mock shows (PT-R4; `src/pages/limits.mjs`, mock L1 to L9; RD-R2 Limits, RD30, RD24,
/// RD33, RD-R10, RD54). Pure: built from the store's world (`FrameWorld`: the shown CLIs, every `WindowPace` and the hero
/// Window the sidebar also reads, AR3), the state of the `limits.read` source, the clock and the weekly countdown lead, so a
/// test drives every state without a window. Nothing here is invented (PT-R5): every figure is a reading `limits.read`
/// returned or the shell's pace derivation of it (`WindowPace`).
///
/// - Hero: the share left of the Window that needs you (`FrameWorld.heroWindow`), its agent and why.
/// - Tiles: Windows measured (or how many readings are old), the next reset, and how many agents keep no limit reading.
/// - List: one group per agent with limit data in the registry's fixed order, its head naming the plan, the reading's age
///   and its source; one 56 pt row per Window; the agents without limit data on one Unmeasurable line (RD-R10). Claude Code
///   with no reading yet offers Copy Install Command (RD24, S-R4); a record that cannot be read offers Try Again.
/// - Panel: the selected Window (the hero's until another is picked): its figures, the big pace meter, the verdict and
///   what the reading is.
struct LimitsPage: Equatable {
    enum Phase: Equatable {
        /// `limits.read` has not answered yet.
        case reading
        /// The read failed with nothing read before: the failed card alone (mock S74).
        case failed(String)
        case read
    }

    /// How the page judges one Window (mock L1, L7; `WindowPace`).
    enum Judgement: Equatable, Sendable {
        case onPace
        /// Less than a tenth of the Window has passed: pace is not judged yet (RD30).
        case early
        /// The Window's length is not recorded: no pace, still judged at 5% left or less.
        case noLength
        /// The CLI marks the Window as not applying now.
        case inactive
        case behind
        case over
        /// 5% left or less.
        case low
        /// The reading is older than 6 hours: shown, not judged.
        case old
        /// The reset passed with no reading after it: unknown, never 0%.
        case passed

        var tone: PaceTone {
            switch self {
            case .onPace, .early, .noLength, .inactive: .onPace
            case .behind: .behind
            case .over, .low: .over
            case .old, .passed: .stale
            }
        }
    }

    /// One Window row.
    struct Row: Identifiable, Equatable, Sendable {
        /// `cli:windowID`, the route's selection and the countdown pill's id (LC-R7).
        let id: String
        let cliID: String
        let cliName: String
        /// "5-hour", "Weekly", "Weekly · Fable".
        let name: String
        let judgement: Judgement
        /// Share left, one decimal (`WindowPace`); nil past the reset.
        let left: Double?
        /// Share of the Window's time left, 0 to 100; nil without a length or past the reset.
        let timeLeft: Double?
        let resetsAt: Date
        /// The reset's clock time ("6:30 PM", "Fri 6:30 PM").
        let resetTime: String
        /// How long before the reset the countdown runs (LC-R1); nil when this Window never counts.
        let countdownLead: TimeInterval?
        let minutes: Int?
        /// When the agent's reading was taken.
        let readAt: Date?
        /// "status line", "usage cache", "session log".
        let source: String

        /// "Weekly window".
        var title: String { "\(name) window" }
        /// "77%", or "?" past the reset.
        var share: String { left.map(WindowPace.percentText) ?? "?" }
        /// The time share as the page shows it: whole percent ("88%"), so used and gone add up in the verdict.
        var timeLeftRounded: Double? { timeLeft.map { $0.rounded() } }

        /// The word after the name (mock `WORD`); none on pace.
        func word(now: Date) -> String? {
            switch judgement {
            case .behind: "Behind pace"
            case .over: "Over the limit"
            case .low: "Almost used up"
            case .old: "Read \(LimitsClockWording.ago(readAt.map { now.timeIntervalSince($0) } ?? 0))"
            case .passed: "Reset passed"
            case .onPace, .early, .noLength, .inactive: nil
            }
        }

        /// The state glyph and what it says (mock `GLYPH`).
        var glyph: (icon: FrameIcon, help: String)? {
            switch judgement {
            case .behind: (.circleExclamationPoint, "Behind pace")
            case .over: (.warning, "Over the limit")
            case .low: (.warning, "At 5% left or less")
            case .old: (.clock, "Reading older than 6 hours, not judged")
            case .passed: (.clock, "The reset passed with no reading after it")
            case .onPace, .early, .noLength, .inactive: nil
            }
        }

        /// The countdown's seconds left at `now`, nil when it does not count (LC-R1, LC-R2).
        func countdown(at now: Date) -> TimeInterval? {
            LimitsCountdown.remaining(until: resetsAt, lead: countdownLead, now: now)
        }

        /// The row's reset slot at `now` (mock L5): the counting clock and the clock time, else "in 6d 4h".
        func reset(at now: Date) -> PaceRowReset {
            if judgement == .passed { return .plain("Reset passed") }
            if let left = countdown(at: now) {
                return .countdown(clock: LimitsCountdown.clock(left), at: resetTime,
                                  spoken: "Resets at \(resetTime), \(LimitsCountdown.spoken(left))")
            }
            return .span("in \(LimitsClockWording.span(resetsAt.timeIntervalSince(now)))")
        }

        /// What the search reads on the row.
        var searchFields: [String?] { [name, title, cliName] }

        /// VoiceOver: "Claude Code, Weekly, 77% left, 88% of the time left, behind pace".
        func spoken(now: Date) -> String {
            var parts = [cliName, name, left.map { "\(WindowPace.percentText($0)) left" } ?? "not known"]
            if let time = timeLeftRounded { parts.append("\(WindowPace.percentText(time)) of the time left") }
            if let word = word(now: now) { parts.append(word.lowercased()) }
            return parts.joined(separator: ", ")
        }
    }

    /// One agent's group.
    struct Group: Identifiable, Equatable {
        enum Body: Equatable {
            case rows([Row])
            /// The first read has not answered: skeleton rows.
            case reading
            /// Claude Code has no reading yet: Copy Install Command (RD24).
            case noSnapshot
            /// The record could not be read: Try Again. Its Windows are Unmeasurable, not 0%.
            case unreadable
            /// The CLI keeps a record but has nothing yet ("No Codex turn has logged limits yet.").
            case note(String)
        }

        let cliID: String
        let name: String
        /// "Pro plan · read 11 min ago · session log"; nil while reading or without a reading.
        let note: String?
        let body: Body

        var id: String { cliID }
        var rows: [Row] { if case .rows(let rows) = body { rows } else { [] } }
    }

    /// The hero tile (`heroTile`, mock L6).
    struct Hero: Equatable {
        /// The Window's row id; nil when nothing is measured.
        let id: String?
        /// "77%", or "?" when no Window is measured.
        let value: String
        /// "Left · weekly window".
        let label: String
        /// The agent's name.
        let agent: String
        /// "Behind pace · resets in 6d 4h".
        let sub: String
        let tone: FigureTone
    }

    /// One small tile: its figure (nil while reading), unit and sub-line.
    struct Tile: Equatable {
        let value: String?
        let unit: String
        let sub: String
        var tone: FigureTone = .plain
    }

    let phase: Phase
    /// The last refresh failed but an earlier reading is shown (mock S75).
    let isStale: Bool
    /// Nil while reading and when the read failed.
    let hero: Hero?
    let windows: Tile
    let nextReset: Tile
    let unmeasurableTile: Tile
    let groups: [Group]
    /// The registry CLIs without limit data, in registry order whatever the reason: the one Unmeasurable line (RD-R10).
    let unmeasurable: [CoreRegistryCLI]

    /// Every row in page order: what ↑↓ moves over.
    var rows: [Row] { groups.flatMap(\.rows) }
    var rowIDs: [String] { rows.map(\.id) }

    func row(_ id: String?) -> Row? { id.flatMap { id in rows.first { $0.id == id } } }

    /// The row the panel shows: the one selected, else the hero's (mock: "the Window that needs you selected").
    func panelRow(selection: String?) -> Row? { row(selection) ?? row(hero?.id) ?? rows.first }

    /// The order the first-row rule picks from (RD44): the hero's row first, so opening the page selects it.
    func selectionOrder(_ shown: [String]) -> [String] {
        guard let hero = hero?.id, shown.contains(hero) else { return shown }
        return [hero] + shown.filter { $0 != hero }
    }

    /// The groups with only the rows `query` keeps; a group whose rows all go leaves, one without rows stays only while the
    /// search is empty.
    func groups(matching query: FrameSearchQuery) -> [Group] {
        guard !query.isEmpty else { return groups }
        return groups.compactMap { group in
            guard case .rows(let rows) = group.body else { return nil }
            let kept = query.filter(rows) { $0.searchFields }
            return kept.isEmpty ? nil : Group(cliID: group.cliID, name: group.name, note: group.note, body: .rows(kept))
        }
    }

    /// "Antigravity CLI, Cursor CLI and OpenCode keep no limit reading".
    var unmeasurableText: String {
        let names = unmeasurable.map(\.name)
        let joined = names.count < 2 ? names.joined() : names.dropLast().joined(separator: ", ") + " and " + (names.last ?? "")
        return "\(joined) \(names.count == 1 ? "keeps" : "keep") no limit reading"
    }

    // MARK: Building

    /// - `state`: the store's state of `limits.read` (nil before the store started it).
    init(world: FrameWorld, state: FrameSourceState?, now: Date, weeklyLead: WeeklyCountdownLead) {
        let limits = world.snapshot.limits
        let supported = world.clis.filter(\.supports.limits)
        var groups: [Group] = []
        var unmeasurableIDs = Set(world.clis.filter { !$0.supports.limits }.map(\.id))
        var oldReadings = 0

        if let limits {
            phase = .read
            if case .failed = state { isStale = true } else { isStale = false }
            for cli in supported {
                guard let entry = limits.limits.first(where: { $0.cli.rawValue == cli.id }) else {
                    unmeasurableIDs.insert(cli.id)
                    continue
                }
                switch entry.state {
                case .notInstalled:
                    continue
                case .notMeasurable:
                    unmeasurableIDs.insert(cli.id)
                case .notRecorded:
                    let body: Group.Body = cli.id == CLIIdentity.claude.id
                        ? .noSnapshot : .note(LimitsWording.stateNote(entry)?.body ?? "No reading yet.")
                    groups.append(Group(cliID: cli.id, name: cli.name, note: nil, body: body))
                case .unreadable:
                    groups.append(Group(cliID: cli.id, name: cli.name, note: nil, body: .unreadable))
                case .measured:
                    let readAt = entry.at.map { Date(timeIntervalSince1970: $0) }
                    let source = Self.source(entry)
                    let rows = world.windows.filter { $0.cli == cli.id }
                        .map { Self.row($0, cli: cli, entry: entry, readAt: readAt, source: source, now: now, weeklyLead: weeklyLead) }
                    if rows.isEmpty {
                        unmeasurableIDs.insert(cli.id)
                        continue
                    }
                    if readAt.map({ LimitsWording.isStale(at: $0, now: now) }) ?? true { oldReadings += 1 }
                    groups.append(Group(cliID: cli.id, name: cli.name, note: Self.groupNote(entry, readAt: readAt, source: source, now: now),
                                        body: .rows(rows)))
                }
            }
        } else {
            isStale = false
            if case .failed(let message) = state {
                phase = .failed(message)
            } else {
                phase = .reading
                // The first read: each CLI that can have limits waits in its own group (the mock's skeleton rows).
                groups = supported.map { Group(cliID: $0.id, name: $0.name, note: nil, body: .reading) }
            }
        }

        self.groups = groups
        unmeasurable = world.clis.filter { unmeasurableIDs.contains($0.id) }
        let rows = groups.flatMap(\.rows)

        switch phase {
        case .reading, .failed:
            hero = nil
            windows = Tile(value: nil, unit: "", sub: "Waiting")
            nextReset = Tile(value: nil, unit: "", sub: "Waiting")
            unmeasurableTile = Tile(value: nil, unit: "", sub: "Waiting")
        case .read:
            hero = Self.hero(world: world, rows: rows, now: now)
            let names = groups.filter { !$0.rows.isEmpty }.map(\.name).joined(separator: " · ")
            windows = oldReadings > 0
                ? Tile(value: NumberWording.count(rows.count), unit: "measured",
                       sub: oldReadings == 1 ? "1 reading is old" : "\(NumberWording.count(oldReadings)) readings are old", tone: .amber)
                : Tile(value: NumberWording.count(rows.count), unit: "measured", sub: names.isEmpty ? "No Window measured" : names)
            nextReset = Self.nextReset(rows, now: now)
            let count = unmeasurable.count
            unmeasurableTile = Tile(value: NumberWording.count(count), unit: count == 1 ? "agent" : "agents",
                                    sub: count == 0 ? "All agents measured" : "No limit reading")
        }
    }

    // MARK: Parts

    private static func hero(world: FrameWorld, rows: [Row], now: Date) -> Hero {
        guard let pace = world.heroWindow, let row = rows.first(where: { $0.id == pace.id }) else {
            return Hero(id: nil, value: "?", label: "Left", agent: "No Window is measured", sub: "Unmeasurable", tone: .plain)
        }
        let why = row.word(now: now) ?? (row.judgement == .onPace ? "On pace" : "Lowest left")
        let tone: FigureTone = switch row.judgement.tone {
        case .behind: .amber
        case .over: .red
        case .onPace, .stale: .plain
        }
        let resets = "resets in \(LimitsClockWording.span(row.resetsAt.timeIntervalSince(now)))"
        return Hero(id: row.id, value: row.share, label: "Left · \(lowerFirst(row.title))", agent: row.cliName,
                    sub: "\(why) · \(resets)", tone: tone)
    }

    /// The soonest reset among the Windows that are current (mock L6): the counting clock or the time to it, and which.
    private static func nextReset(_ rows: [Row], now: Date) -> Tile {
        guard let next = rows.filter({ $0.left != nil }).min(by: { $0.resetsAt < $1.resetsAt }) else {
            return Tile(value: "–", unit: "", sub: "No reset ahead")
        }
        // A counting clock names its Window ("Codex 5-hour · 3:18 PM"); a span names the agent only, so the longer clock time
        // still fits the tile ("Claude Code · 4:24 PM"), as the mock words the two.
        if let left = next.countdown(at: now) {
            return Tile(value: LimitsCountdown.clock(left), unit: "", sub: "\(next.cliName) \(next.name) · \(next.resetTime)")
        }
        return Tile(value: LimitsClockWording.span(next.resetsAt.timeIntervalSince(now)), unit: "", sub: "\(next.cliName) · \(next.resetTime)")
    }

    static func row(_ pace: WindowPace, cli: CoreRegistryCLI, entry: CoreLimitsEntry, readAt: Date?, source: String, now: Date,
                    weeklyLead: WeeklyCountdownLead) -> Row {
        let window = pace.window
        return Row(id: pace.id, cliID: cli.id, cliName: cli.name, name: LimitsWording.name(window), judgement: judgement(pace),
                   left: pace.left, timeLeft: pace.left == nil ? nil : pace.timeLeft, resetsAt: window.resetsAtDate,
                   resetTime: LimitsClockWording.resetsAt(window, now: now),
                   countdownLead: pace.left == nil ? nil : LimitsCountdown.lead(window, cli: entry.cli, weekly: weeklyLead),
                   minutes: window.minutes, readAt: readAt, source: source)
    }

    static func judgement(_ pace: WindowPace) -> Judgement {
        if pace.left == nil { return .passed }
        if pace.isOld { return .old }
        if pace.isBehind {
            if pace.over > 0 { return .over }
            if pace.isLow { return .low }
            return .behind
        }
        if !pace.window.active { return .inactive }
        guard let time = pace.timeLeft else { return .noLength }
        return 100 - time < WindowPace.judgedAfterElapsed ? .early : .onPace
    }

    /// "status line", "usage cache", "session log": where the agent's reading came from.
    static func source(_ entry: CoreLimitsEntry) -> String {
        switch (entry.cli, entry.source) {
        case (_, .claudeStatusline): "status line"
        case (.claude, _): "usage cache"
        case (.codex, _): "session log"
        case (.gemini, _): "limit record"
        }
    }

    /// "Pro plan · read 11 min ago · session log", "Read 4 min ago · status line".
    static func groupNote(_ entry: CoreLimitsEntry, readAt: Date?, source: String, now: Date) -> String {
        let age = readAt.map { "read \(LimitsClockWording.ago(now.timeIntervalSince($0)))" } ?? "read at no known time"
        let parts = [entry.plan.map { "\(LimitsWording.planName($0)) plan" }, age, source].compactMap { $0 }
        return upperFirst(parts.joined(separator: " · "))
    }

    static func lowerFirst(_ text: String) -> String { text.prefix(1).lowercased() + text.dropFirst() }
    static func upperFirst(_ text: String) -> String { text.prefix(1).uppercased() + text.dropFirst() }

    // MARK: Words the page shares

    /// The toast after Copy Install Command.
    static let copiedMessage = "Copied to the clipboard"

    /// The note under Claude Code when it has no status-line snapshot yet (RD24).
    static let noSnapshotText = "No status-line snapshot yet. Copy the install command, paste it in a terminal, and the next Claude Code prompt fills this in."

    /// The note under an agent whose record could not be read.
    static func unreadableText(_ name: String) -> String {
        "\(name)'s limit record could not be read, so its Windows are Unmeasurable, not 0%."
    }

    /// The command Copy Install Command puts on the clipboard: the status-line capture's install line for the core inside the
    /// app bundle (`StatuslineCommand.capture`). Copy only, never run (RD24, S-R4).
    @MainActor
    static func installCommand(helper: URL) -> String { StatuslineCommand.capture(helper: helper, subcommand: "install") }

    /// How often the live page redraws at `now`: every second while a row counts down (or is about to), else every minute
    /// (pace and "12 min ago" move with the clock).
    func redrawInterval(now: Date) -> TimeInterval {
        let soon = rows.contains { row in
            guard let lead = row.countdownLead else { return false }
            let left = row.resetsAt.timeIntervalSince(now)
            return left > 0 && left <= lead + LimitsCountdown.wakeAhead
        }
        return soon ? LimitsCountdown.tick : Self.minuteInterval
    }

    static let minuteInterval: TimeInterval = 60
}

/// What the panel says about one Window (mock `detail`), pure for the tests.
struct LimitsPanelFacts: Equatable {
    let title: String
    /// "Window · Claude Code · behind pace".
    let subLine: String
    let stats: [PanelStat]
    let badge: String
    let badgeTone: ToneBadge.Tone
    let badgeIcon: FrameIcon?
    let verdict: String
    let facts: [PanelFact]

    init(_ row: LimitsPage.Row, now: Date) {
        title = row.title
        let used = row.left.map { WindowPace.percentText(max(0, 100 - $0)) } ?? "?"
        let gone = row.timeLeftRounded.map { WindowPace.percentText(100 - $0) } ?? "?"
        let tail = "\(used) of the window is used, \(gone) of its time has gone."
        let sub: String
        switch row.judgement {
        case .onPace:
            sub = "on pace"
            (badge, badgeTone, badgeIcon) = ("On pace", .green, nil)
            let gap = (row.timeLeft ?? 0) - (row.left ?? 0)
            verdict = gap > 0 ? "Used about as fast as time is passing: \(tail)" : "Used slower than time is passing: \(tail)"
        case .early:
            sub = "too early to judge"
            (badge, badgeTone, badgeIcon) = ("Not judged yet", .grey, .clock)
            verdict = "Only \(gone) of its time has gone, too early to judge the pace. \(used) of the window is used."
        case .noLength:
            sub = "length not recorded"
            (badge, badgeTone, badgeIcon) = ("Not judged", .grey, .clock)
            verdict = Self.noLengthText
        case .inactive:
            sub = "not applying now"
            (badge, badgeTone, badgeIcon) = ("Not judged", .grey, .clock)
            verdict = "\(row.cliName) marks this window as not applying right now, so it is not judged."
        case .behind:
            sub = "behind pace"
            (badge, badgeTone, badgeIcon) = ("Behind pace", .amber, .circleExclamationPoint)
            verdict = "Used faster than time is passing: \(tail)"
        case .over:
            sub = "over the limit"
            (badge, badgeTone, badgeIcon) = ("Over the limit", .red, .warning)
            verdict = "All of this window is used. It opens again at \(row.resetTime)."
        case .low:
            sub = "almost used up"
            (badge, badgeTone, badgeIcon) = ("At 5% or less", .red, .warning)
            verdict = row.timeLeft == nil ? Self.noLengthText : "Only \(row.share) of this window is left. It resets at \(row.resetTime)."
        case .old:
            sub = "reading is old"
            (badge, badgeTone, badgeIcon) = ("Not judged", .grey, .clock)
            let age = row.readAt.map { LimitsClockWording.ago(now.timeIntervalSince($0)) } ?? "of no known time"
            verdict = "The last reading is \(age.replacingOccurrences(of: " ago", with: "")) old. It is shown, not judged, until a newer one arrives."
        case .passed:
            sub = "reset passed"
            (badge, badgeTone, badgeIcon) = ("Not judged", .grey, .clock)
            verdict = "The reset time passed and no reading came after it, so this window is not known. It is not 0%."
        }
        subLine = "Window · \(row.cliName) · \(sub)"

        var stats = [PanelStat(label: "Left", figure: row.share, unit: "")]
        if let time = row.timeLeftRounded { stats.append(PanelStat(label: "Time left", figure: WindowPace.percentText(time), unit: "")) }
        if row.judgement == .passed {
            stats.append(PanelStat(label: "Resets in", figure: "–", unit: "passed"))
        } else if let left = row.countdown(at: now) {
            stats.append(PanelStat(label: "Resets in", figure: LimitsCountdown.clock(left), unit: row.resetTime))
        } else {
            stats.append(PanelStat(label: "Resets in", figure: LimitsClockWording.span(row.resetsAt.timeIntervalSince(now)), unit: row.resetTime))
        }
        self.stats = stats

        let reading = row.readAt.map { LimitsClockWording.ago(now.timeIntervalSince($0)) } ?? "No known time"
        facts = [PanelFact(label: "Window length", value: Self.length(row.minutes)),
                 PanelFact(label: "Reading", value: "\(reading) · \(row.source)")]
    }

    static let noLengthText = "SpaceVibe does not know how long this window is, so it cannot judge its pace. It still needs you at 5% left or less."

    /// "5 hours", "7 days", "90 minutes", or "Not recorded".
    static func length(_ minutes: Int?) -> String {
        guard let minutes, minutes > 0 else { return "Not recorded" }
        if minutes % 1440 == 0 { return NumberWording.plural(minutes / 1440, "day") }
        if minutes % 60 == 0 { return NumberWording.plural(minutes / 60, "hour") }
        return NumberWording.plural(minutes, "minute")
    }
}
