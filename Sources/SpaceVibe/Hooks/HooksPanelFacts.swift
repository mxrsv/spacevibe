import Foundation

/// The words and figures of the Hooks panel (`sel()` and `idle` in the dark mock's `src/pages/hooks.mjs`), pure for the
/// tests. Every figure is the row's own (PT-R5): a CLI that logs no Hook runs reads "unmeasurable", an absent 7-day count
/// reads "unknown", never 0.
enum HooksPanelFacts {
    /// "Hook · matcher Edit|Write · global hook"; "Hook · no matcher · project hook payments-web · read-only".
    static func subLine(_ row: HooksListRow) -> String {
        let matcher = row.matcher.map { "matcher \($0)" } ?? "no matcher"
        let place: String = switch row.readOnly {
        case .project(let name): "project hook \(name) · read-only"
        case .plugin: "plugin hook · read-only"
        case .notClaudeCode, nil: "global hook"
        }
        return ["Hook", matcher, place].joined(separator: " · ")
    }

    /// Runs (all the logs read) and Errors in the last 7 days.
    static func stats(_ row: HooksListRow) -> [PanelStat] {
        let runs: PanelStat = switch row.runs {
        case .count(let n): PanelStat(label: "Runs", figure: NumberWording.count(n), unit: n == 1 ? "run" : "runs")
        case .unmeasurable: PanelStat(label: "Runs", figure: unmeasurable, unit: "", tone: .unmeasured)
        case .unknown: PanelStat(label: "Runs", figure: unknown, unit: "", tone: .unmeasured)
        case .pending: PanelStat(label: "Runs", figure: counting, unit: "", tone: .unmeasured)
        }
        let label = "Errors · last 7 days"
        let errors: PanelStat = switch (row.runs, row.errorsLastWeek) {
        case (_, let n?): PanelStat(label: label, figure: NumberWording.count(n), unit: n == 1 ? "error" : "errors", tone: n > 0 ? .critical : .plain)
        case (.unmeasurable, nil): PanelStat(label: label, figure: unmeasurable, unit: "", tone: .unmeasured)
        case (.pending, nil): PanelStat(label: label, figure: counting, unit: "", tone: .unmeasured)
        default: PanelStat(label: label, figure: unknown, unit: "", tone: .unmeasured)
        }
        return [runs, errors]
    }

    static let unmeasurable = "unmeasurable"
    static let unknown = "unknown"
    static let counting = "counting"

    /// The panel's note under the facts.
    enum Note: Equatable, Sendable {
        /// The amber note of a dead Hook.
        case dead(String)
        /// The amber note of a failing one.
        case failing(String)
        /// One quiet sentence (a CLI that logs no Hook runs).
        case prose(String)
    }

    static func note(_ row: HooksListRow, cli: String) -> Note? {
        if row.isDead {
            return .dead(row.isWritable
                ? "The script this hook points at no longer exists. Remove the hook from the settings file; ⌘Z brings it back."
                : "The script this hook points at no longer exists. SpaceVibe does not edit this file; remove the hook there.")
        }
        if row.isFailing {
            return .failing("Errors in the last 7 days. The app does not keep error text or hook output, so it cannot say why.")
        }
        if row.runs == .unmeasurable {
            return .prose("\(cli) does not log hook runs, so its runs and errors cannot be measured.")
        }
        return nil
    }

    /// The panel's action group (mock S42, S44): only the recommended action is filled. A dead or never ran Hook the page may
    /// write: `Remove Hook` filled and Keep (Stop Keeping once kept); any other writable Hook: the trash icon. Reveal in
    /// Finder and Copy Command sit at the trailing edge. A read-only project Hook has no action group at all (S42).
    struct Actions: Equatable, Sendable {
        enum Keep: Equatable, Sendable { case keep, stopKeeping }

        var removeIsPrimary = false
        var removeIcon = false
        var keep: Keep?
        var reveal = false
        var copy = false

        var isEmpty: Bool { !removeIsPrimary && !removeIcon && keep == nil && !reveal && !copy }
    }

    static func actions(_ row: HooksListRow, kept: Set<String>) -> Actions {
        if row.isProject { return Actions() }
        var actions = Actions(reveal: row.row.hooks.first?.file != nil, copy: !row.command.isEmpty)
        guard row.isWritable else { return actions }
        if row.isDead || row.isNeverRan {
            actions.removeIsPrimary = true
            actions.keep = kept.contains(row.id) ? .stopKeeping : .keep
        } else {
            actions.removeIcon = true
        }
        return actions
    }

    static let removeTitle = "Remove Hook"
    static let removeAllDeadTitle = "Remove All Dead"

    /// "Stop · script missing"; "PostToolUse · Edit|Write"; "PostToolUse · Edit · spacevibe-bench".
    static func taskSubLine(_ row: HooksListRow, tail: String? = nil) -> String {
        ([row.stage, row.matcher, tail].compactMap { $0 }).joined(separator: " · ")
    }

    /// "2 hooks", "1 hook".
    static func hooks(_ count: Int) -> String { NumberWording.plural(count, "hook") }

    /// The select-mode review's button: "Remove 3 Hooks", "Remove Hook".
    static func removeTickedTitle(_ count: Int) -> String { count == 1 ? removeTitle : "Remove \(NumberWording.count(count)) Hooks" }
}
