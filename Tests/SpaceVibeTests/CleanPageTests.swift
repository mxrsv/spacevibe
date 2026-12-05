import Foundation
import Testing
@testable import SpaceVibe

/// What Clean shows in each state (PT-R4, the dark mock's `src/pages/clean.mjs`: C1 to C12, S101, S102, D47), from
/// `CleanSynthetic` at 2 and 10 CLIs. Codex logs at 90 days (118 MB) and the Codex cache (108 MB) are open; Claude Code's
/// logs and caches are held by its waiting session.
@Suite("Clean page")
struct CleanPageTests {
    private typealias S = CleanSynthetic

    private func page(_ state: S.State, clis: Int = 2, ticked: Set<String> = [], selecting: Bool = false,
                      move: CleanMoveRun.Snapshot = .idle, query: String = "") -> CleanPage {
        CleanPage(S.inputs(state, clis: clis), ticked: ticked, isSelecting: selecting, move: move, query: FrameSearchQuery(query))
    }

    @Test("D47: sizes in MB, one decimal under 10 MB, whole from 10, never a 0 for a size above zero")
    func megabytes() {
        #expect(NumberWording.megabytes(0) == "0 MB")
        #expect(NumberWording.megabytes(40_000) == "<0.1 MB")
        #expect(NumberWording.megabytes(400_000) == "0.4 MB")
        #expect(NumberWording.megabytes(2_000_000) == "2.0 MB")
        #expect(NumberWording.megabytes(9_940_000) == "9.9 MB")
        #expect(NumberWording.megabytes(10_000_000) == "10 MB")
        #expect(NumberWording.megabytes(780_400_000) == "780 MB")
        #expect(NumberWording.megabytes(6_490_000_000) == "6,490 MB")
        #expect(NumberWording.megabyteParts(-1).figure == NumberWording.missing)
    }

    @Test("the hero is what can be cleaned, the same figure as the sidebar, in MB, at 2 and 10 CLIs")
    func heroIsSidebar() {
        for clis in [2, 10] {
            let world = S.world(.normal, clis: clis)
            guard case .bytes(let bytes) = world.figure(for: .clean, loading: [], failed: []) else {
                Issue.record("no byte figure at \(clis) CLIs")
                continue
            }
            let shown = page(.normal, clis: clis)
            #expect(shown.cleanableBytes == bytes)
            #expect(shown.heroValue.map { "\($0) MB" } == NumberWording.megabytes(bytes))
            #expect(FrameSidebarValue(figure: .bytes(bytes), page: .clean).text == NumberWording.megabytes(bytes))
            #expect(shown.heroSub == "Plus \(NumberWording.megabytes(world.clean.lockedBytes)) in use")
        }
    }

    @Test("the three tiles: what can go per kind, with what is held as the sub-line; select mode says what is selected")
    func tiles() {
        let shown = page(.normal)
        #expect(shown.tiles.map(\.kind) == [.logs, .caches, .equipment])
        let logs = shown.tiles[0], caches = shown.tiles[1], equipment = shown.tiles[2]
        #expect(logs.value == "118" && logs.sub == "291 MB in use", "Codex at 90 days; Claude Code's 90-day logs are held")
        #expect(caches.value == "108" && caches.sub == "79 MB in use", "Claude Code's cache 58 MB and shell snapshots 21 MB are held")
        #expect(equipment.sub == "1 read-only", "the brand-kit plugin's skill")
        let selected = page(.normal, ticked: ["logs:codex"], selecting: true)
        #expect(selected.isSelecting && selected.heroSub == "118 MB selected" && selected.selectedBytes == 118_000_000)
    }

    @Test("groups: Equipment, Logs, Caches; each total is what can go in that group, in MB")
    func groups() {
        let shown = page(.normal)
        #expect(shown.groups.map(\.kind) == [.equipment, .logs, .caches])
        #expect(shown.groups[1].total == "118 MB" && shown.groups[2].total == "108 MB")
        let world = S.world(.normal, clis: 2)
        let equipment = world.clean.agentRows.filter { world.clean.openIDs.contains($0.id) }.compactMap(\.bytes).reduce(0, +)
        #expect(shown.groups[0].total == NumberWording.megabytes(equipment))
        #expect(shown.groups.allSatisfy { $0.skeletons == 0 })
    }

    @Test("C1, C2: open rows largest first, held rows after; rows of 1 MB or more get a meter, the three largest bright")
    func orderAndMeters() throws {
        let shown = page(.normal)
        #expect(shown.groups[1].rows.map(\.id) == ["logs:codex", "logs:claude"])
        #expect(shown.groups[2].rows.first?.id == "codex:cache")
        let codexLogs = try #require(shown.row("logs:codex"))
        #expect(codexLogs.middle == .meter(share: 1, isHigh: true) && codexLogs.size == .figure("118 MB"))
        #expect(shown.row("codex:cache")?.middle == .meter(share: Double(108_000_000) / Double(118_000_000), isHigh: true))
        #expect(shown.row("skill::pdf-extract")?.middle == .meter(share: Double(1_400_000) / Double(118_000_000), isHigh: true))
        #expect(shown.row("skill::changelog-writer")?.middle == SizedRowMiddle.none, "under 1 MB: no meter")
        let equipment = shown.groups[0].rows
        let held = equipment.firstIndex { $0.hold != nil } ?? equipment.count
        #expect(equipment[..<held].allSatisfy { $0.hold == nil }, "no open row after a held one")
    }

    @Test("C6: a locked row says In use, carries the lock with the core's sentence, and cannot be ticked; its panel sends to Activity")
    func locked() throws {
        let world = S.world(.normal, clis: 2)
        let shown = page(.normal)
        let logs = try #require(shown.row("logs:claude"))
        let lock = try #require(world.clean.logs.first { $0.id == "logs:claude" }?.lock)
        #expect(logs.hold == .locked(lock) && logs.isDimmed && !logs.isOpen)
        #expect(logs.middle == .word("In use") && logs.marker == .lockSimple && logs.markerHelp == lock.message)
        #expect(logs.size == .figure("291 MB"), "a held row still shows its size, dimmed")
        #expect(CleanPanelFacts.note(logs, world: world) == CleanWording.sentence(lock.message) + " Stopping a session is done in Activity.")
        #expect(CleanPanelFacts.inUseTitle(logs) == "In Use by 1 Session")
        #expect(!shown.tickable.contains("logs:claude") && !shown.tickable.contains("claude:cache"))
    }

    @Test("C7: an unreadable logs folder is Unknown, never 0, and is never offered")
    func unknown() throws {
        let world = S.world(.error, clis: 2)
        let shown = page(.error)
        let logs = try #require(shown.row("logs:codex"))
        #expect(logs.hold == .unknown && logs.bytes == nil && logs.size == .quiet("Unknown") && !logs.isOpen)
        #expect(CleanPanelFacts.note(logs, world: world)?.contains("never guesses a size") == true)
        #expect(CleanPanelFacts.buckets(logs, world: world).isEmpty)
        #expect(shown.tiles[0].value == "0", "nothing in logs can go")
    }

    @Test("C8: a plugin's skill is listed read-only, with no size and no action")
    func readOnly() throws {
        let world = S.world(.normal, clis: 2)
        let row = try #require(page(.normal).rows.first { $0.title == "brand-voice" })
        #expect(row.hold == .readOnly && row.size == .quiet("–") && row.marker == .lockSimple && !row.isOpen)
        #expect(row.markerHelp == "From the brand-kit plugin: it can be opened, not moved")
        #expect(CleanPanelFacts.primaryTitle(row, world: world) == nil)
    }

    @Test("C9, C10: a row added 2 hours ago carries the clock and its panel says why; the long name is listed whole")
    func freshAndLong() throws {
        let world = S.world(.normal, clis: 2)
        let shown = page(.normal)
        let fresh = try #require(shown.rows.first { $0.title == "release-notes" })
        #expect(fresh.isFresh && fresh.marker == .clock)
        #expect(fresh.markerHelp.contains("2 hours ago") && fresh.markerHelp.hasSuffix(", too new to judge. It starts unselected"))
        #expect(CleanPanelFacts.note(fresh, world: world) == "Added in the last day, too little history to judge, so it starts unselected.")
        #expect(shown.ticked.isEmpty, "nothing is ticked at first (RD41)")
        #expect(shown.rows.contains { $0.title == S.longName })
    }

    @Test("the first scan: no hero figure, pending tiles and sizes, skeleton caches, nothing to tick or select")
    func measuring() {
        let shown = page(.scanning)
        #expect(shown.phase == .measuring && shown.heroValue == nil && shown.heroSub == "Measuring sizes")
        #expect(shown.tiles.allSatisfy { $0.value == nil })
        #expect(shown.groups.allSatisfy { $0.total == nil })
        #expect(shown.groups.first { $0.kind == .caches }?.skeletons == 2)
        #expect(shown.groups.first { $0.kind == .logs }?.rows.allSatisfy { $0.size == .pending } == true)
        #expect(shown.rows.allSatisfy { !$0.isOpen } && !shown.canSelect)
        #expect(page(.scanning, clis: 10).groups.first { $0.kind == .logs }?.rows.count == 2, "only the CLIs clean.scan covers (RD42)")
    }

    @Test("C12: nothing to clean: no groups, no tiles, a 0 hero that is final, no select mode")
    func empty() {
        let shown = page(.empty, selecting: true)
        #expect(shown.isEmpty && shown.groups.isEmpty && shown.tiles.isEmpty)
        #expect(shown.heroValue == "0" && shown.heroSub == "Nothing left")
        #expect(!shown.canSelect && !shown.isSelecting)
    }

    @Test("a failed first scan: the core's sentence with Try Again, nothing listed; a failed rescan keeps the last rows")
    func failed() {
        let world = S.world(.normal, clis: 2)
        let failed = CleanPage(CleanInputs(world: world, figure: .failed, failure: "Could not read ~/.claude.", now: S.now))
        #expect(failed.phase == .failed && failed.groups.isEmpty && !failed.canSelect)
        #expect(failed.banners.first == .failed("Could not read ~/.claude.") && failed.banners.first?.retries == true)
        let rescan = CleanPage(CleanInputs(world: world, figure: world.figure(for: .clean, loading: [], failed: []), rescanFailure: "x", now: S.now))
        #expect(rescan.banners.contains(.rescanFailed("x")) && !rescan.groups.isEmpty)
    }

    @Test("an unreadable usage archive and a stranded move are shown, never dropped")
    func problems() {
        let worst = page(.worst)
        #expect(worst.banners.contains { if case .usage(let p) = $0 { !p.isEmpty } else { false } })
        #expect(worst.banners.contains { if case .stranded(let p) = $0 { p.first?.contains("interrupted Clean move") == true } else { false } })
    }

    @Test("S101, S102: the review names its places: Move to Trash for logs and caches, Remove for equipment, both when mixed")
    func review() {
        let world = S.world(.normal, clis: 2)
        let none = CleanReview(page: page(.normal, selecting: true), world: world)
        #expect(none.form == .none && none.title == "Review before cleaning")
        let trash = CleanReview(page: page(.normal, ticked: ["logs:codex", "codex:cache"], selecting: true), world: world)
        #expect(trash.form == .trash && trash.title == "Review before moving" && trash.buttonTitle == "Move 2 to Trash")
        #expect(trash.trash.map(\.line) == ["301 files · older than 90 days", "214 entries"])
        #expect(trash.trashBytes == 226_000_000 && trash.note == CleanReview.trashNote)
        let equipment = CleanReview(page: page(.normal, ticked: ["skill::pdf-extract"], selecting: true), world: world)
        #expect(equipment.form == .equipment && equipment.title == "Review before removing" && equipment.buttonTitle == "Remove 1 Item")
        let mixed = CleanReview(page: page(.normal, ticked: ["logs:codex", "skill::pdf-extract"], selecting: true), world: world)
        #expect(mixed.form == .mixed && mixed.buttonTitle == "Clean 2 Items" && mixed.subLine == "2 items selected · they go to 2 places")
        #expect(mixed.note?.hasSuffix("Undo (⌘Z) puts both back.") == true, "one Undo for both journal entries")
        #expect(mixed.staysBytes == page(.normal).cleanableBytes - 118_000_000 - 1_400_000)
        #expect(CleanReview.headCount(2, bytes: 226_000_000) == "2 items · 226 MB")
    }

    @Test("the request takes only open rows: a locked tick is dropped; logs at their age, caches by id")
    func request() {
        let world = S.world(.normal, clis: 2)
        let shown = page(.normal, ticked: ["skill::pdf-extract", "logs:codex", "logs:claude", "claude:cache", "codex:cache"])
        #expect(shown.ticked == ["skill::pdf-extract", "logs:codex", "codex:cache"])
        let request = shown.request(world)
        #expect(request.rows.map(\.id) == ["skill::pdf-extract"])
        #expect(request.logs == [CoreCleanLogPick(cli: "codex", olderThanDays: 90)] && request.caches == ["codex:cache"])
        #expect(request.groupNames["logs:codex"] == "Codex session logs")
        let one = shown.request(world, ids: ["codex:cache"])
        #expect(one.rows.isEmpty && one.logs.isEmpty && one.caches == ["codex:cache"], "the panel's button takes its one row")
        #expect(shown.request(world, ids: ["logs:claude"]).isEmpty, "a locked row is never taken")
    }

    @Test("at 2 CLIs no file is shared, so removal never asks; at 10 the shared file and every log it moves are named")
    func confirmation() {
        let two = S.world(.normal, clis: 2)
        #expect(page(.normal, ticked: ["skill::pdf-extract"]).sharedRows(two).isEmpty)
        let ten = S.world(.normal, clis: 10)
        let shown = page(.normal, clis: 10, ticked: ["skill::pdf-extract", "logs:codex"])
        #expect(shown.sharedRows(ten).map(\.id) == ["skill::pdf-extract"])
        let items = shown.confirmationItems(ten)
        #expect(items.map(\.id) == ["skill::pdf-extract", "logs:codex"])
        #expect(items[1].detail == "301 files older than 90 days, to the macOS Trash")
    }

    @Test("the panel: titles per kind, the log buckets with the shown age current, and where Reveal points")
    func panelFacts() throws {
        let world = S.world(.normal, clis: 2)
        let shown = page(.normal)
        let logs = try #require(shown.row("logs:codex"))
        #expect(CleanPanelFacts.primaryTitle(logs, world: world) == "Move to Trash")
        let buckets = CleanPanelFacts.buckets(logs, world: world)
        #expect(buckets.map(\.days) == [30, 90, 180] && buckets.map(\.isCurrent) == [false, true, false])
        #expect(buckets.first?.share == 1 && buckets.map(\.size) == ["232 MB", "118 MB", "41 MB"])
        #expect(CleanPanelFacts.revealPath(logs, world: world)?.hasSuffix("/sessions") == true)
        let skill = try #require(shown.row("skill::pdf-extract"))
        #expect(CleanPanelFacts.primaryTitle(skill, world: world) == "Remove 2 Folders", "Claude Code's and Codex's own copies")
        let cache = try #require(shown.row("codex:cache"))
        #expect(CleanPanelFacts.primaryTitle(cache, world: world) == "Move to Trash" && cache.title == "cache/" && cache.isMono)
        #expect(CleanPanelFacts.revealPath(cache, world: world) == "\(S.home)/.codex/cache")
        #expect(CleanPanelFacts.inUseTitle(cache) == nil)
    }

    @Test("while moving: nothing can be ticked or selected, the review shows the progress and the button its percent")
    func moving() {
        let progress = CoreCleanProgress(phase: "moving", done: 150, total: 301, bytes: 59_000_000)
        let shown = page(.normal, ticked: ["logs:codex"], selecting: true, move: CleanMoveRun.Snapshot(isRunning: true, progress: progress))
        #expect(shown.phase == .moving && shown.ticked == ["logs:codex"] && !shown.canSelect)
        #expect(shown.rows.allSatisfy { !$0.isOpen })
        #expect(shown.moveBand?.text == "Moving 150 of 301 files · 59 MB of 118 MB")
        #expect(CleanMoveBand.buttonTitle(progress) == "Moving 49%" && CleanMoveBand.buttonTitle(nil) == "Moving…")
        let reading = CleanMoveBand(progress: CoreCleanProgress(phase: "reading", done: 3, total: 9, bytes: 0), selectedBytes: 1, isCancelling: false)
        #expect(reading.text == "Keeping the usage of 3 of 9 logs" && CleanMoveBand.percent(nil) == nil)
    }

    @Test("search filters the rows by name and kind; a query that hides every row is a miss, not an empty page")
    func search() {
        let logs = page(.normal, query: "logs")
        #expect(logs.rows.map(\.id).sorted() == ["logs:claude", "logs:codex"])
        let miss = page(.normal, query: "zzzz-nothing")
        #expect(miss.isSearchMiss && !miss.isEmpty && miss.groups.isEmpty)
    }

    @Test("a tick the search hides is never taken: the review, the button, the hero, Stays and the request hold only shown ticks")
    func searchNarrowsTicks() {
        let world = S.world(.normal, clis: 2)
        let both: Set<String> = ["logs:codex", "codex:cache"]
        let all = page(.normal, ticked: both, selecting: true)
        let searched = page(.normal, ticked: both, selecting: true, query: "cache")
        #expect(searched.rows.map(\.id).contains("codex:cache") && !searched.rows.map(\.id).contains("logs:codex"))
        #expect(searched.ticked == ["codex:cache"])
        #expect(searched.selectedBytes == 108_000_000 && all.selectedBytes == 226_000_000)
        #expect(searched.heroSub == "108 MB selected")
        let request = searched.request(world)
        #expect(request.logs.isEmpty && request.caches == ["codex:cache"] && request.rows.isEmpty, "the press takes only the shown tick")
        let review = CleanReview(page: searched, world: world)
        #expect(review.count == 1 && review.buttonTitle == "Move 1 to Trash")
        #expect(review.staysBytes == searched.cleanableBytes - 108_000_000)
        #expect(page(.normal, ticked: both, selecting: true).ticked == ["logs:codex", "codex:cache"], "cleared search: both again")
    }

    @Test("select mode: a press ticks an open row only; Space ticks only there; leaving it drops every tick")
    @MainActor
    func selectMode() throws {
        let model = FrameModel(core: UnservedCore(), toasts: ToastCenter(announce: false))
        let state = CleanPageState()
        let world = S.world(.normal, clis: 2)
        let browsing = CleanActions(model: model, state: state, page: page(.normal), world: world)
        #expect(!browsing.toggleFocused("logs:codex") && state.ticked.isEmpty, "outside select mode Space ticks nothing")
        let selecting = CleanActions(model: model, state: state, page: page(.normal, selecting: true), world: world)
        selecting.press(try #require(selecting.page.row("logs:codex")))
        selecting.press(try #require(selecting.page.row("logs:claude")))
        #expect(state.ticked == ["logs:codex"], "a locked row takes no tick")
        #expect(selecting.toggleFocused("codex:cache") && state.ticked == ["logs:codex", "codex:cache"])
        state.setSelecting(true)
        state.setSelecting(false)
        #expect(state.ticked.isEmpty)
    }

    @Test("CLIs the scan does not cover are named once in the foot; at 2 CLIs there is none")
    func notSupported() {
        #expect(page(.normal).notSupportedLine == nil)
        let line = page(.normal, clis: 10).notSupportedLine ?? ""
        #expect(line.hasPrefix("Cursor CLI, GitHub Copilot") && line.hasSuffix(CleanPage.notSupportedSuffix))
    }

    @Test("worst-case data: every figure is worded, no NaN, no made-up zero")
    func worst() {
        for clis in [2, 10] {
            let shown = page(.worst, clis: clis, ticked: Set(S.world(.worst, clis: clis).clean.openIDs), selecting: true)
            let sizes = shown.rows.compactMap { row -> String? in
                switch row.size {
                case .figure(let text), .quiet(let text): text
                case .pending: nil
                }
            }
            let texts = shown.rows.map(\.title) + sizes + shown.tiles.map(\.sub) + [shown.heroSub, shown.heroValue ?? ""]
            #expect(!texts.contains { $0.contains("NaN") || $0.contains("nil") })
            #expect(shown.heroValue != nil && !shown.ticked.isEmpty)
            #expect(CleanReview(page: shown, world: S.world(.worst, clis: clis)).form != .none)
        }
    }
}
