import Foundation
import SwiftUI

/// `SPACEVIBE_SHOT_SCREEN=limits`: the Limits page of the dark mock from synthetic readings at a fixed clock (Sat 14:30, as
/// the mock's), in the frame, in both looks, dark only (PT4), at 1440 x 900, each named after the mock shot it pairs with
/// (`out/<name>.png`). Nothing is read: no core, no home, no defaults. Limits writes nothing, so it has no write state.
///
/// - `frame-limits-1440-<look>-dark.png` (`limits`): Claude Code's weekly Window behind pace is the hero and selected; Codex's
///   5-hour Window counts down its last hour.
/// - `frame-limits-edge-…` (`limits-edge`): Claude Code's 5-hour Window over the limit (hero, selected), a Window with no
///   length at 4% left, Codex's reading 8 hours old.
/// - `frame-limits-measuring-…` (`limits-measuring`): the first `limits.read` has not answered.
/// - `frame-limits-failed-…` (the states sheet's failed card) and `frame-limits-empty-…` (Claude Code with no status-line
///   snapshot: Copy Install Command, RD24), which the mock does not draw.
@MainActor
enum LimitsFrameShots {
    static func run(into directory: URL) throws {
        for choice in ShotRenderer.appearances {
            for look in ShotRenderer.frameLooks {
                for scenario in LimitsFrameShotData.Scenario.allCases {
                    let state = scenario.fileState.map { "-\($0)" } ?? ""
                    try ShotRenderer.write(view(scenario, look: look, choice: choice),
                                           name: "frame-limits\(state)-\(Int(ShotRenderer.size.width))-\(look)",
                                           choice: choice, to: directory)
                }
                // `compact-limits`: the compact window (`system.md` section 6) with the hero Window opened as the sheet.
                let compact = ShotRenderer.compactSize
                try ShotRenderer.write(view(.normal, look: look, choice: choice, size: compact),
                                       name: "frame-limits-compact-\(Int(compact.width))-\(look)", choice: choice, to: directory)
            }
        }
    }

    private static func view(_ scenario: LimitsFrameShotData.Scenario, look: MaterialLook, choice: AppearanceChoice,
                             size: CGSize = ShotRenderer.size) -> some View {
        let page = scenario.page
        let now = LimitsFrameShotData.now
        let selection = page.hero?.id
        let sidebar = FrameSidebarValues(values: [.limits: scenario.sidebarValue])
        let failed: Bool = if case .failed = page.phase { true } else { false }
        return AppFrame(page: .limits, env: AppEnvironment.shared, look: look, sidebarValues: sidebar, windowSize: size,
                        inspectorOpen: true) { _, _ in
            FramePageContent(
                hero: failed ? nil : AnyView(LimitsHeroRow(page: page)),
                searchItems: failed ? nil : "windows",
                body: AnyView(LimitsListCard(page: page, now: now, selection: selection)),
                inspector: failed ? nil : AnyView(LimitsPanel(page: page, now: now, selection: selection)),
                ownsPanel: true)
        }
        .spaceVibeRoot(appearance: AppearanceStore(forced: choice),
                       toasts: ToastCenter(announce: false), env: AppEnvironment.shared)
        .frame(width: size.width, height: size.height)
    }
}

/// Synthetic limit readings for the Limits shots and tests (S-R2): the mock's `W` Windows at the mock's clock.
enum LimitsFrameShotData {
    enum Scenario: String, CaseIterable {
        case normal, edge, measuring, failed, empty

        /// The state part of the shot's name; nil for the mock's default `limits`.
        var fileState: String? { self == .normal ? nil : rawValue }

        var snapshot: FrameSnapshot {
            var snapshot = FrameSnapshot()
            snapshot.registry = LimitsFrameShotData.registry
            switch self {
            case .normal: snapshot.limits = LimitsFrameShotData.normal
            case .edge: snapshot.limits = LimitsFrameShotData.edge
            case .measuring, .failed: snapshot.limits = nil
            case .empty: snapshot.limits = LimitsFrameShotData.empty
            }
            return snapshot
        }

        var state: FrameSourceState {
            switch self {
            case .measuring: .loading
            case .failed: .failed("The core could not be started.")
            default: .ready
            }
        }

        var world: FrameWorld { FrameWorld(snapshot: snapshot, now: LimitsFrameShotData.now) }

        var page: LimitsPage { LimitsPage(world: world, state: state, now: LimitsFrameShotData.now, weeklyLead: .standard) }

        /// What the sidebar shows beside Limits: the same figure the hero reads (AR3).
        var sidebarValue: FrameSidebarValue {
            let loading: Set<FrameSource> = state == .loading ? [.limits] : []
            let failed: Set<FrameSource> = if case .failed = state { [.limits] } else { [] }
            return FrameSidebarValue(figure: world.figure(for: .limits, loading: loading, failed: failed), page: .limits)
        }
    }

    /// Saturday 2026-11-28 14:30 local time, the mock's "now".
    static let now: Date = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 14, minute: 30)) ?? Date()

    static let all = CoreRegistrySupports(skill: true, agent: true, hook: true, rule: true, logs: true, limits: true)
    static let registry = [CoreRegistryCLI(id: "claude", name: "Claude Code", supports: all),
                           CoreRegistryCLI(id: "codex", name: "Codex", supports: all)]

    static func window(_ id: String, _ minutes: Int?, used: Double, resetsIn minutesLeft: Double, scope: String? = nil,
                       current: Bool = true) -> CoreLimitWindow {
        CoreLimitWindow(id: id, minutes: minutes, scope: scope, usedPercent: used, resetsAt: now.timeIntervalSince1970 + minutesLeft * 60,
                        active: true, current: current)
    }

    static func entry(_ cli: CoreLimitsCLI, _ windows: [CoreLimitWindow], plan: String? = nil, source: CoreLimitsSource? = nil,
                      readAgo minutes: Double, state: CoreLimitsState = .measured) -> CoreLimitsEntry {
        CoreLimitsEntry(cli: cli, state: state, plan: plan, source: source,
                        at: state == .measured ? now.timeIntervalSince1970 - minutes * 60 : nil, windows: state == .measured ? windows : [])
    }

    // The mock's default Windows (`W.cc5`, `ccw`, `cx5`, `cxw`): share left 64, 77, 71, 66; time left 43, 88, 16, 61.
    static let claudeFiveHour = window("five_hour", 300, used: 36, resetsIn: 128.5)
    static let claudeWeekly = window("seven_day", 10080, used: 23, resetsIn: 6 * 1440 + 4 * 60)
    static let codexFiveHour = window("primary", 300, used: 29, resetsIn: 48)
    static let codexWeekly = window("secondary", 10080, used: 34, resetsIn: 4 * 1440 + 6 * 60)

    static let normal = CoreLimitsResult(limits: [
        entry(.claude, [claudeFiveHour, claudeWeekly], source: .claudeStatusline, readAgo: 4),
        entry(.codex, [codexFiveHour, codexWeekly], plan: "pro", readAgo: 11),
        // `limits.read` still answers for Gemini CLI; the registry does not list it, so it never shows (RD21).
        entry(.gemini, [], readAgo: 0, state: .notMeasurable),
    ])

    // The mock's edge Windows (`W.e5`, `ew`, `eo`, `exw`): over the limit, on pace, 4% left with no length, a reading 8 h old.
    static let edge = CoreLimitsResult(limits: [
        entry(.claude, [window("five_hour", 300, used: 100.4, resetsIn: 114), window("seven_day", 10080, used: 19, resetsIn: 3 * 1440 + 20 * 60),
                        window("opus_only", nil, used: 96, resetsIn: 2 * 1440 + 3 * 60)],
              source: .claudeCache, readAgo: 3),
        entry(.codex, [window("secondary", 10080, used: 37, resetsIn: 4 * 1440 + 6 * 60)], plan: "pro", readAgo: 8 * 60),
    ])

    /// Claude Code has no status-line snapshot yet (RD24); Codex reads as normal.
    static let empty = CoreLimitsResult(limits: [
        entry(.claude, [], readAgo: 0, state: .notRecorded),
        entry(.codex, [codexFiveHour, codexWeekly], plan: "pro", readAgo: 11),
    ])
}
