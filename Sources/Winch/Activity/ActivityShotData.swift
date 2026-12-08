import Foundation
import SwiftUI

/// `SPACEVIBE_SHOT_SCREEN=activity`: the Activity page of the dark mock from synthetic sessions and failures (S-R2: the mock's
/// names, never a real config), in the frame, in both looks, dark only (PT4), at 1440 x 900, each named after the mock shot it
/// pairs with: `frame-activity-1440-<look>-dark.png` beside `out/activity.png`, `frame-activity-<state>-1440-…` beside
/// `out/activity-<state>.png`, `frame-overlay-stop-1440-…` beside `out/overlay-stop.png` and `frame-overlay-context-1440-…`
/// beside `out/overlay-context.png`. The states the mock does not draw
/// (stale, failed, select, worst) are drawn too. `SPACEVIBE_SHOT_STATE=<state>` draws one.
@MainActor
enum ActivityShots {
    static func run(into directory: URL, state key: String?) throws {
        let states: [ActivityShotState]
        if let key, key != "all" {
            guard let state = ActivityShotState(rawValue: key) else {
                throw ShotHarness.Failure("unknown SPACEVIBE_SHOT_STATE \(key) (all, \(ActivityShotState.allCases.map(\.rawValue).joined(separator: ", ")))")
            }
            states = [state]
        } else {
            states = ActivityShotState.allCases
        }
        for choice in ShotRenderer.appearances {
            for look in ShotRenderer.frameLooks {
                for state in states {
                    let toasts = ToastCenter(announce: false)
                    if let toast = state.toast { toasts.show(toast.message, tone: toast.tone) }
                    let preview = state.preview()
                    let view = ShotHarness.frame(
                        on: .activity, look: look, choice: choice, env: AppEnvironment.shared,
                        content: { page, model in page == .activity ? ActivityPage.content(model, preview: preview) : .region(page, model: model) },
                        sidebarValues: FrameSidebarValues(values: [.activity: FrameSidebarValue(figure: preview.figure, page: .activity)]),
                        toasts: toasts, size: state.size, opensPanel: true)
                    try ShotRenderer.write(view, name: "\(state.fileStem)-\(Int(state.size.width))-\(look)", choice: choice, to: directory)
                }
            }
        }
    }
}

/// The page's states, each a fixed `ActivityPreview` and, where the mock draws one, the toast.
enum ActivityShotState: String, CaseIterable, Sendable {
    case normal, running, unmeasurable, stopping, stopped
    case stopAlive = "stop-alive"
    case stopGone = "stop-gone"
    case stopRefused = "stop-refused"
    case failures
    case failuresEmpty = "failures-empty"
    case empty, reading
    case stopDialog = "stop-dialog"
    /// The running session's context menu (`overlay-context`).
    case context
    /// The compact window with the waiting session opened as the sheet (`compact-activity`, `system.md` section 6).
    case compact
    // Not in the mock: the stale reading, the failed read, select mode, and the break-ui extremes.
    case stale, failed, select, worst

    /// The shot's name before the width: the mock's file name with `frame-` in front.
    var fileStem: String {
        switch self {
        case .normal: "frame-activity"
        case .stopDialog: "frame-overlay-stop"
        case .context: "frame-overlay-context"
        default: "frame-activity-\(rawValue)"
        }
    }

    /// The window: the compact state's 960 x 600, every other state's 1440 x 900.
    var size: CGSize { self == .compact ? ShotRenderer.compactSize : ShotRenderer.size }

    /// The toast the state shows, in the words and tone the real Stop gives (`ActivityStopAnswer` through `FrameWrites`).
    var toast: (message: String, tone: ToastTone)? {
        let run = ActivityShotData.run
        switch self {
        case .stopped: return (ActivityPageData.stoppedLabel([ActivitySessionRow(run, cliName: "Claude Code", elapsedMs: 0)]), .info)
        case .stopAlive: return (ActivityStopAnswer.stillRunning.sentence(title: run.title, pid: run.pid) ?? "", .partial)
        case .stopGone: return (ActivityStopAnswer.gone(ActivityShotData.goneSentence).sentence(title: run.title, pid: run.pid) ?? "", .partial)
        case .stopRefused:
            return (ActivityStopAnswer.unverified(ActivityShotData.unverifiedSentence).sentence(title: run.title, pid: run.pid) ?? "", .partial)
        default: return nil
        }
    }

    func preview(now: Date = ActivityShotData.now) -> ActivityPreview {
        let data = ActivityShotData(now: now)
        var sessions = data.sessions, failures = data.failures
        var source: FrameSourceState? = .ready
        var hasReport = true
        var selection: String? = ActivityShotData.waitID
        var tab: ActivityTable = .sessions
        var stopping: Set<String> = []
        var stopAlert: [String] = []
        var contextMenu: String?
        var ticked: Set<String>?
        switch self {
        case .normal, .compact: break
        case .running, .stopAlive, .stopRefused: selection = ActivityShotData.runID
        case .unmeasurable: selection = ActivityShotData.codexID
        case .stopping: selection = ActivityShotData.runID; stopping = [ActivityShotData.runID]
        case .stopped, .stopGone:
            selection = ActivityShotData.runID
            sessions = sessions.map { session in
                guard session.id == ActivityShotData.run.id else { return session }
                var ended = session
                ended.state = .ended
                ended.currentTool = nil
                ended.lastWriteAgoMs = 0
                return ended
            }
        case .failures: tab = .failures; selection = "claude:command:f1"
        case .failuresEmpty: tab = .failures; failures = []; selection = nil
        case .empty: sessions = []; selection = nil
        case .reading: sessions = []; failures = []; hasReport = false; source = .loading; selection = nil
        case .stopDialog: selection = ActivityShotData.runID; stopAlert = [ActivityShotData.runID]
        case .context: selection = ActivityShotData.runID; contextMenu = ActivityShotData.runID
        case .stale: source = .failed("The core stopped answering.")
        case .failed: sessions = []; failures = []; hasReport = false; source = .failed("The session logs could not be read."); selection = nil
        case .select: ticked = [ActivityShotData.waitID, ActivityShotData.runID]
        case .worst: sessions += data.worstSessions; failures += data.worstFailures; selection = "claude:w1"
        }
        let waiting = sessions.filter { $0.state == .waiting }.count, running = sessions.filter { $0.state == .running }.count
        let figure: PageFigure = switch source {
        case .loading: .pending
        case .failed where !hasReport: .failed
        default: .count(waiting > 0 ? waiting : running, tone: waiting > 0 ? .attention : nil)
        }
        return ActivityPreview(
            clis: ActivityShotData.registry, sessions: sessions, failures: failures, hasReport: hasReport, source: source, figure: figure,
            now: now, tab: tab, selection: selection, isSelecting: self == .select, ticked: ticked, stopping: stopping,
            stopAlertIDs: stopAlert, contextMenuID: contextMenu, hostApp: ActivityShotData.hostApp)
    }
}

/// The mock's sessions and failures (`src/pages/activity.mjs` `SESSIONS`, `FAILS`) as engine values, at the mock's clock.
struct ActivityShotData {
    let now: Date

    /// Saturday 2026-11-28 14:30 local time, the mock's "now" (as the Limits shots).
    static let now = LimitsFrameShotData.now

    static let registry = LimitsFrameShotData.registry

    private static let minute = 60_000.0

    static let waitID = "claude:wait"
    static let runID = "claude:run"
    /// A Codex process with no thread lock yet: the engine binds it to its start (`pid:<n>:<start-ms>`, activity.md).
    static let codexSessionID = "pid:49102:1764337000000"
    static var codexID: String { "codex:\(codexSessionID)" }

    /// The core's sentences (`core/internal/activity/stop.go`).
    static let goneSentence = "That session is no longer running."
    static let unverifiedSentence = "That session could not be verified, so nothing was stopped."
    /// `core/internal/activity/report.go`: a Codex process before its first prompt.
    static let noRollout = "Codex writes no log until the first prompt is sent, so this session cannot be read yet."

    /// Every session runs in Terminal but the idle one (Terminal app not found).
    static let hostApp: @Sendable (Int) -> HostApp? = { pid in
        pid == 50211 ? nil : HostApp(pid: 1, bundleIdentifier: "com.apple.Terminal", name: "Terminal")
    }

    private static func session(_ id: String, cli: CoreCLI = .claude, title: String, project: String?, pid: Int, state: CoreSessionState,
                                reason: String = "", code: String? = nil, tool: (String, String)? = nil, ageMinutes: Double,
                                lastWriteMs: Double?, cost: Double?, costNote: String? = nil) -> CoreActivitySession {
        CoreActivitySession(
            cli: cli, id: id, title: title, project: project, pid: pid, state: state, stateReason: reason, reasonCode: code,
            currentTool: tool.map { CoreActivityTool(name: $0.0, target: $0.1) }, ageMs: ageMinutes * minute,
            lastWriteAgoMs: lastWriteMs, cost: cost.map { CoreActivityCost(usd: $0, estimated: true) }, costNote: costNote)
    }

    static let run = session("run", title: "Fix flaky checkout test", project: "payments-web", pid: 48211, state: .running,
                             reason: "Running a shell command.", tool: ("Bash", "pnpm test --filter checkout"), ageMinutes: 14,
                             lastWriteMs: 3_000, cost: 1.82)

    var sessions: [CoreActivitySession] {
        [
            Self.session("wait", title: "Session in spacevibe-api", project: "spacevibe-api", pid: 47990, state: .waiting,
                         reason: "Waiting for your answer to a question.", tool: ("AskUserQuestion", ""), ageMinutes: 52,
                         lastWriteMs: 2_000, cost: 0.64),
            Self.run,
            Self.session("idle", title: "Add pagination to search", project: "catalog-ui", pid: 50211, state: .idle, ageMinutes: 7,
                         lastWriteMs: 2 * Self.minute, cost: nil, costNote: "No token usage logged yet"),
            Self.session("end", title: "Update README badges", project: "ui-kit", pid: 49340, state: .ended, ageMinutes: 31,
                         lastWriteMs: 6 * Self.minute, cost: 0.41),
            Self.session(Self.codexSessionID, cli: .codex, title: "pid 49102", project: nil, pid: 49102, state: .unmeasurable,
                         reason: Self.noRollout, code: "codex-no-rollout", ageMinutes: 38, lastWriteMs: nil, cost: nil,
                         costNote: "No log to read yet"),
        ]
    }

    /// The break-ui extremes: long titles in both scripts, no project, huge costs, a long open command.
    var worstSessions: [CoreActivitySession] {
        let long = "Investigate the intermittent failure in the nightly integration suite that only reproduces on the second retry"
        return [
            Self.session("w1", title: long, project: nil, pid: 48311, state: .waiting, reason: "Waiting for your answer to a question.",
                         tool: ("AskUserQuestion", ""), ageMinutes: 2_880, lastWriteMs: 4_000, cost: 748.52),
            Self.session("w2", cli: .codex, title: "Sửa lỗi đồng bộ hoá dữ liệu giữa các phân vùng khách hàng khi chạy lại tác vụ",
                         project: "ledger-api-with-a-very-long-folder-name", pid: 49202, state: .running,
                         tool: ("shell", "cargo test --workspace --all-features -- --nocapture --test-threads=1"), ageMinutes: 9,
                         lastWriteMs: 1_000, cost: 1_974.24),
        ]
    }

    private func iso(_ minutesAgo: Double) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: now.addingTimeInterval(-minutesAgo * 60))
    }

    private func failure(_ key: String, cli: CoreCLI = .claude, title: String, count: Int, exit: Int?, reason: String,
                         projects: [String], sessions: Int, lastMinutes: Double, passMinutes: Double? = nil) -> CoreActivityFailure {
        CoreActivityFailure(kind: .command, cli: cli, key: key, title: title, count: count, exit: exit, reason: reason, projects: projects,
                            sessions: sessions, first: nil, last: iso(lastMinutes), laterPass: passMinutes.map(iso), hook: nil)
    }

    var failures: [CoreActivityFailure] {
        let long = "pnpm --filter checkout test --reporter=verbose --testTimeout=30000 --runInBand --coverage --bail -- --grep "
            + "\"refund and partial capture flows\" --update-snapshots=false"
        return [
            failure("f1", title: long, count: 9, exit: 1, reason: "AssertionError: expected 200 to equal 502",
                    projects: ["payments-web", "ledger-api", "ui-kit"], sessions: 3, lastMinutes: 14, passMinutes: 8),
            failure("f2", title: "npx tsc --noEmit", count: 6, exit: 2,
                    reason: "error TS2345: Argument of type 'string' is not assignable to type 'number'.",
                    projects: ["catalog-ui", "ui-kit"], sessions: 2, lastMinutes: 120),
            failure("f3", cli: .codex, title: "curl -sf https://staging.example.dev/health", count: 4, exit: 22,
                    reason: "curl: (22) The requested URL returned error: 503", projects: ["payments-web"], sessions: 1, lastMinutes: 180,
                    passMinutes: 145),
            failure("f4", title: "docker compose up -d", count: 3, exit: 1, reason: "Bind for 0.0.0.0:5432 failed: port is already allocated",
                    projects: ["ledger-api"], sessions: 1, lastMinutes: 26 * 60),
            failure("f5", title: "git push origin main", count: 2, exit: 128, reason: "remote: Permission to ui-kit.git denied",
                    projects: ["ui-kit"], sessions: 1, lastMinutes: 50 * 60),
        ]
    }

    var worstFailures: [CoreActivityFailure] {
        [failure("f9", cli: .codex, title: "make deploy-preview", count: 12_480, exit: nil, reason: "", projects: [], sessions: 1_204,
                 lastMinutes: 3)]
    }
}
