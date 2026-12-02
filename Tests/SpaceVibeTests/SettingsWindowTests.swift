import Foundation
import Testing
@testable import SpaceVibe

/// RB-R8, the redesign's Settings window: Open at login, the Limits pane's snapshot line, the Data pane's folders, the Journal
/// window and the window's states. Agents are managed on the Agents page, not here (ND32).
@Suite("Settings window")
@MainActor
struct SettingsWindowTests {

    private func suite() -> (UserDefaults, String) {
        let name = "dev.spacevibe.tests.settings-window.\(UUID().uuidString)"
        return (UserDefaults(suiteName: name)!, name)
    }

    // MARK: Stores shared with v5

    @Test("theme, Session widget and Weekly lead keep one stored value each, under the keys both shells read")
    func sharedKeys() {
        #expect(AppearanceStore.defaultsKey == "spacevibe.appearance")
        #expect(GlancePreferences.enabledKey == "spacevibe.glanceWidgetEnabled")
        #expect(LimitsCountdownPreferences.weeklyLeadKey == "spacevibe.weeklyCountdownLead")
    }

    // MARK: Open at login

    @Test("Open at login follows a change made in System Settings: the pane re-reads it on its timeline and on activation")
    func loginItemFollowsSystemSettings() throws {
        let service = StandInLoginItem(status: .off)
        let item = LoginItem(service: service)
        service.status = .on
        item.refresh()
        #expect(item.status == .on)
        let panes = try String(contentsOf: StyleBoundaryTests.appSources.appendingPathComponent("Settings/SettingsPanes.swift"), encoding: .utf8)
        #expect(panes.contains(".loginItemStatusFollows(context.loginItem, now: context.now)"), "not only on appearance")
        let source = try String(contentsOf: StyleBoundaryTests.appSources.appendingPathComponent("Settings/LoginItem.swift"), encoding: .utf8)
        #expect(source.contains(".onChange(of: now)") && source.contains("didBecomeActiveNotification"))
    }

    @Test("Open at login is off until the switch asks; macOS's answer is reported as it is and a refusal changes nothing")
    func loginItem() {
        let service = StandInLoginItem(status: .off)
        let item = LoginItem(service: service)
        #expect(!item.status.isOn)
        #expect(item.set(true) == nil)
        #expect(item.status == .needsApproval && item.status.isOn, "registered, waiting for approval in System Settings")
        service.status = .on
        item.refresh()
        #expect(item.status == .on)
        service.failure = "Operation not permitted."
        #expect(item.set(false) == "Couldn\u{2019}t turn off Open at login: Operation not permitted. Nothing changed.")
        #expect(item.status == .on)

        let unavailable = LoginItem(service: StandInLoginItem(status: .unavailable(LoginItemWording.testLaunch)))
        #expect(unavailable.set(true) == nil && !unavailable.status.isOn && !unavailable.status.canChange)
        #expect(LoginItem.shared.status == .unavailable(LoginItemWording.testLaunch), "a test launch never reaches macOS")
        #expect(LoginItemWording.refused(turningOn: true, reason: nil) == "Couldn\u{2019}t turn on Open at login. Nothing changed.")
    }

    // MARK: Limits and Data

    @Test("the capture row ages the last snapshot, says when there is none, and reads a failed read as Unmeasurable")
    func snapshotLine() {
        let now = Date(timeIntervalSince1970: 2_000_000)
        #expect(SettingsLimitsWording.snapshot(SettingsFacts(statuslineAt: now.addingTimeInterval(-720), limits: .ready), now: now)
            == "Last snapshot 12 min ago.")
        #expect(SettingsLimitsWording.snapshot(SettingsFacts(limits: .ready), now: now)
            == "No snapshot yet, so Claude Code Windows are Unmeasurable.")
        let failed = SettingsFacts(limits: .failed("could not read limits.read"))
        #expect(SettingsLimitsWording.snapshot(failed, now: now).hasPrefix("Unmeasurable"))
        #expect(SettingsLimitsWording.failure(failed) == "could not read limits.read")
        #expect(SettingsLimitsWording.snapshot(SettingsFacts(), now: now).hasPrefix("Reading"))
        let helper = URL(fileURLWithPath: "/Applications/Space Vibe.app/Contents/Helpers/spacevibe")
        #expect(SettingsLimitsWording.command(remove: false, helper: helper) == "'/Applications/Space Vibe.app/Contents/Helpers/spacevibe' statusline install")
        #expect(SettingsLimitsWording.command(remove: true, helper: helper).hasSuffix("' statusline uninstall"))
    }

    @Test("the data folder is SPACEVIBE_HOME in a development build, else ~/.spacevibe; the trash sits inside it")
    func dataFolder() {
        let home = "/Users/someone"
        let plain = SettingsDataWording.dataFolder(environment: [:], home: home, overridesAllowed: true)
        #expect(plain.path == "/Users/someone/.spacevibe")
        #expect(SettingsDataWording.shown(plain, home: home) == "~/.spacevibe")
        let dev = SettingsDataWording.dataFolder(environment: ["SPACEVIBE_HOME": "/tmp/sv"], home: home, overridesAllowed: true)
        #expect(dev.path == "/tmp/sv" && SettingsDataWording.shown(dev, home: home) == "/tmp/sv")
        #expect(SettingsDataWording.dataFolder(environment: ["SPACEVIBE_HOME": "/tmp/sv"], home: home, overridesAllowed: false).path
            == "/Users/someone/.spacevibe", "a distribution build ignores the variable")
        #expect(SettingsDataWording.trashFolder(in: plain).path == "/Users/someone/.spacevibe/trash")
        #expect(SettingsDataWording.shown(URL(fileURLWithPath: "/Users/someoneelse/x"), home: home) == "/Users/someoneelse/x")
    }

    // MARK: Journal

    @Test("the Journal lists at most 200 newest first, marks undone rows, says empty plainly and never reads a failure as empty")
    func journalList() {
        let now = Date(timeIntervalSince1970: 1_763_900_000)
        func entry(_ n: Int, undone: Bool = false, label: String = "Removed a") -> CoreJournalEntry {
            CoreJournalEntry(id: "e\(n)", at: ISO8601DateFormatter().string(from: now.addingTimeInterval(TimeInterval(-n * 60))),
                             label: label, undone: undone, count: 1)
        }
        #expect(JournalList(history: nil, state: .loading, now: now).content == .pending)
        #expect(JournalList(history: nil, state: nil, now: now).content == .pending)
        let unreadable = JournalList(history: nil, state: .failed("journal is not valid"), now: now)
        #expect(unreadable.content == .unreadable && unreadable.failure == "journal is not valid")
        #expect(JournalList(history: CoreJournalHistory(entries: []), state: .ready, now: now).content == .empty)

        let entries = [entry(3), entry(1, undone: true), entry(2, label: "")] + (4...230).map { entry($0) }
        let list = JournalList(history: CoreJournalHistory(entries: entries), state: .failed("refresh failed"), now: now)
        guard case .rows(let rows) = list.content else { Issue.record("rows expected"); return }
        #expect(rows.count == 200)
        #expect(rows.prefix(3).map(\.id) == ["e1", "e2", "e3"], "newest first")
        #expect(rows[0].isUndone && !rows[1].isUndone)
        #expect(rows[1].label == "Change", "an unnamed change still reads as something")
        #expect(list.failure == "refresh failed", "a failed refresh keeps the rows and shows the error over them")
        #expect(rows[0].control == "journalUndo:e1")
        #expect(JournalList.date("2026-11-21T10:00:00Z") != nil && JournalList.date("2026-11-21T10:00:00.123Z") != nil)
        // The redesign's time wording (RD46, `LimitsClockWording`): "2:02 PM", never the v5 "14:02".
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let afternoon = utc.date(from: DateComponents(year: 2026, month: 11, day: 21, hour: 14, minute: 30))!
        let today = JournalList(history: CoreJournalHistory(entries: [CoreJournalEntry(id: "t", at: "2026-11-21T14:02:00Z", label: "x",
                                                                                         undone: false, count: 1)]),
                                state: .ready, now: afternoon, calendar: utc)
        guard case .rows(let todayRows) = today.content else { Issue.record("rows expected"); return }
        #expect(todayRows[0].time == "2:02 PM")
    }

    @Test("a Journal entry from another year carries the year; this year's do not (break-ui, RB-F3)")
    func journalYear() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let now = utc.date(from: DateComponents(year: 2026, month: 11, day: 21, hour: 14, minute: 30))!
        let entries = [("a", "2026-11-10T09:00:00Z"), ("b", "2025-11-10T09:00:00Z"), ("c", "2025-12-30T09:00:00Z")].map {
            CoreJournalEntry(id: $0.0, at: $0.1, label: "Removed \($0.0)", undone: false, count: 1)
        }
        let list = JournalList(history: CoreJournalHistory(entries: entries), state: .ready, now: now, calendar: utc)
        guard case .rows(let rows) = list.content else { Issue.record("rows expected"); return }
        #expect(rows.map(\.time) == ["Nov 10", "Dec 30, 2025", "Nov 10, 2025"])
        #expect(JournalList.labelLines == 2, "a long label wraps to two lines, its tooltip holds it whole")
    }

    @Test("Undo from the Journal runs journal.undo, toasts without Undo, re-reads the Journal; a 409 shows the refusal")
    func journalUndo() async {
        let core = FrameFakeCore()
        let toasts = ToastCenter(announce: false)
        let store = FrameStore(core: core)
        let writes = store.makeWrites(toasts: toasts)
        let entry = FrameTestData.entry("e7", label: "Removed ponytail")
        let accepted = await writes.perform(.journalUndo(entry, label: entry.label, touches: FrameWrite.journalSources(store)))
        #expect(accepted)
        #expect(core.calls.contains("journal.undo:e7") && core.calls.contains("journal.history"))
        #expect(toasts.current?.message == "Undid Removed ponytail" && toasts.current?.action == nil)
        #expect(FrameWrite.journalSources(store).isSuperset(of: [.inventory, .loadout, .kept, .rules(.global)]))

        core.undoResult = .failure(CoreError("Nothing changed: the file changed since this edit.", status: 409))
        core.reset()
        let refused = await writes.perform(.journalUndo(entry, label: entry.label, touches: [.loadout]))
        #expect(!refused)
        #expect(toasts.current?.tone == .danger && toasts.current?.message == "Nothing changed: the file changed since this edit.")
        #expect(!writes.isPending(FrameWrite.journalUndoControl("e7")))
    }

    // MARK: Blocks

    @Test("the switch block: primary track with a white knob when on, faint track with an ink knob in dark and white in light")
    func switchBlock() {
        #expect(FrameSwitch.knobInk(isOn: true) == ColorRole.switchKnobOn && FrameSwitch.knobInk(isOn: false) == ColorRole.switchKnobOff)
        #expect(ColorRoleValues.switchKnobOn == ColorRoleValues.onPrimaryAction)
        #expect(ColorRoleValues.switchKnobOff.dark == ColorRoleValues.ink.dark && ColorRoleValues.switchKnobOff.light.hex == 0xFFFFFF)
        #expect(FrameSwitch.trackHeight >= SizeRole.controlMini && FrameSwitch.knob < FrameSwitch.trackHeight)
    }

    // MARK: States

    @Test("each state opens the pane it changes, from synthetic data; there is no CLIs pane (ND32)")
    func states() {
        #expect(SettingsWindowState.empty.openingPane == .limits && SettingsWindowState.error.openingPane == .limits)
        #expect(SettingsWindowState.normal.openingPane == nil && SettingsWindowState.refused.openingPane == nil)
        #expect(SettingsPane.allCases.map(\.title) == ["General", "Limits", "Data", "Updates"])
        let glance = GlancePreferences(defaults: UserDefaults(suiteName: "dev.spacevibe.tests.glance.\(UUID().uuidString)")!)
        #expect(SettingsWindowShots.preview(.empty, glance: glance).facts.statuslineAt == nil)
        #expect(SettingsWindowShots.preview(.refused, glance: glance).refusal?.hasSuffix("Nothing changed.") == true)
        #expect(SettingsWindowShots.preview(.normal, glance: glance).refusal == nil)
    }
}
