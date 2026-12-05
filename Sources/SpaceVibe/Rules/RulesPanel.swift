import AppKit
import SwiftUI

/// The right panel of Rules (`panel()`, mock S39, S46, S49, D19): with a file selected its detail (`railFile`): the title,
/// the stats, "What this file permits" and "Rules in this file", then Change N Wide Allows to Ask and Add Rule; with a
/// read-only agent selected its summary (`railCodex`), no action group; with nothing selected the wide allows of every file
/// (`railIdle`). While the global file is read the wide allows are skeletons (S73).
struct RulesPanel: View {
    let state: RulesPageState
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        if let list = state.list() {
            switch list.phase {
            case .failed:
                // The failed card stands alone (mock S74).
                Color.clear
            case .loading:
                RightPanel(scrolls: true, isSheet: isSheet) {
                    VStack(alignment: .leading, spacing: 0) {
                        PanelListHead(title: "Wide allows")
                        PanelTaskList { ForEach(0..<3, id: \.self) { PanelSkeletonTaskRow(index: $0) } }
                    }
                }
            case .normal:
                if let file = list.shown {
                    RulesFilePanel(state: state, list: list, file: file)
                } else if let row = list.shownReadOnly {
                    RulesReadOnlyPanel(state: state, row: row)
                } else {
                    RulesIdlePanel(state: state, list: list)
                }
            }
        }
    }
}

// MARK: One file selected

private struct RulesFilePanel: View {
    let state: RulesPageState
    let list: RulesListModel
    let file: RulesFileRow
    @Environment(\.isPanelSheet) private var isSheet
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: .rules, title: file.name, subLine: RulesPanelFacts.subLine(file), close: {
                state.closePanel()
                chrome.closeOverlays()
            })
            VStack(alignment: .leading, spacing: 0) {
                PanelStatsRow(stats: RulesPanelFacts.stats(file))
                if let problem = file.problem { PanelNote(text: problem, icon: .warning) }
            }
            if file.isReadable, !file.capabilities.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    PanelListHead(title: "What this file permits")
                    HStack(alignment: .top, spacing: RulesPartRole.capabilityGap) {
                        ForEach(file.capabilities) { row in capabilityCell(row) }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Rules in this file", count: file.total.map(NumberWording.count))
                ruleRows
            }
        } actions: {
            actions
        }
    }

    private func capabilityCell(_ row: RulesCapabilityRow) -> some View {
        let isOpen = state.preview.map { $0.capability == row.id && $0.file == file.file } ?? false
        return CapabilityCell(label: row.shortLabel, help: row.label, openedBy: row.openedBy) {
            if row.isMixed {
                MixedCapabilityWord()
            } else {
                VerdictMenuPill(title: row.selection.map(PermissionDial.title) ?? "Not set", label: row.label, isFixedWidth: false,
                                pending: state.pendingCapability(row.id).map(PermissionDial.title), options: RulesFrame.verdictOptions,
                                chosen: row.selection?.rawValue) { id in
                    if let verdict = CoreVerdict(rawValue: id) { state.requestPreview(row, to: verdict) }
                }
                .disabled(!row.isEditable || !list.isWritable)
            }
        }
        .anchoredOverlay(isPresented: isOpen, id: "rules.preview", placement: .popover, onOutsideTap: { state.closePreview() }) {
            if let request = state.preview {
                RulesPreviewPopover(row: row, request: request, fileName: file.fileName, state: state)
            }
        }
    }

    @ViewBuilder
    private var ruleRows: some View {
        let rows = list.rows
        if file.rules.isEmpty {
            emptyLine(file.isReadable ? "No rules in this file yet." : "The rules of this file are not known.")
        } else if rows.isEmpty {
            emptyLine("No rule in this file matches the search.")
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in ruleRow(row, isFirst: index == 0) }
            }
        }
    }

    private func ruleRow(_ row: RulesRuleRow, isFirst: Bool) -> some View {
        let selecting = state.view.isSelecting
        let removing = state.isPending(RulesPageState.removeControl(file.file))
        return PanelRuleRow(pattern: row.rule.rule, isWide: row.isWideAllow, isFirst: isFirst) {
            if selecting {
                RowCheckbox(label: "Select \(row.rule.rule)", isChecked: state.view.ticked.contains(row.id), isDisabled: !file.isWritable) {
                    state.toggle(row.id)
                }
            }
            VerdictMenuPill(title: PermissionDial.title(row.rule.verdict), label: "Verdict of \(row.rule.rule)",
                            pending: state.pendingVerdict(row.rule).map(PermissionDial.title), options: RulesFrame.verdictOptions,
                            chosen: row.rule.verdict.rawValue) { id in
                if let verdict = CoreVerdict(rawValue: id) { state.change(row.rule, to: verdict, fileName: file.fileName) }
            }
            .disabled(!file.isWritable)
        } trailing: {
            PanelRowIconButton(icon: .trash, title: "Remove \(row.rule.rule)", isPending: removing) {
                state.remove(row.rule, fileName: file.fileName)
            }
            .disabled(!file.isWritable || removing)
        }
    }

    private func emptyLine(_ text: String) -> some View {
        Text(text).typeRole(.bodyText).foregroundStyle(ColorRole.ink3).fixedSize(horizontal: false, vertical: true)
    }

    /// Select mode: Remove N Rules and Cancel. Otherwise Change N Wide Allows to Ask, filled when the file holds one (the
    /// page's recommended action, mock S44), then Add Rule, filled only when there is no wide allow (PT9: one filled button),
    /// and Reveal in Finder at the right.
    @ViewBuilder
    private var actions: some View {
        if state.view.isSelecting {
            let picked = list.removal
            PanelActionGroup {
                CommandButton(picked.isEmpty ? "Remove" : RulesFrame.removeTitle(picked.count), icon: .trash, tone: .primary,
                              isLoading: state.isPending(RulesPageState.removeControl(file.file))) {
                    state.removeSelected(picked, fileName: file.fileName)
                }
                .disabled(picked.isEmpty)
                CommandButton("Cancel") { state.setSelecting(false) }
            }
        } else {
            let wide = file.wideRules
            PanelActionGroup {
                if !wide.isEmpty {
                    CommandButton(RulesWriteWording.changeWideTitle(wide.count), tone: .primary,
                                  isLoading: state.isPending(RulesPageState.changeWideControl(file.file))) {
                        state.changeWideToAsk(wide.map(\.rule), fileName: file.fileName)
                    }
                    .disabled(!file.isWritable)
                }
                CommandButton("Add Rule", icon: .plus, tone: wide.isEmpty ? .primary : .secondary) { state.openAdd() }
                    .disabled(!file.isWritable)
                    .help("Add an Allow, Ask or Deny rule to \(file.fileName)")
            } trailing: {
                let path = RulesPanelFacts.path(file, roots: state.store?.snapshot.loadout?.roots ?? [:])
                CommandButton("Reveal in Finder", icon: .folderOpen, size: .icon) {
                    if let path { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)]) }
                }
                .disabled(path == nil)
            }
        }
    }
}

// MARK: A read-only agent selected

private struct RulesReadOnlyPanel: View {
    let state: RulesPageState
    let row: RulesReadOnlyRow
    @Environment(\.isPanelSheet) private var isSheet
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let page = row.page
        RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: .rules, title: row.name, subLine: "Rules \u{00B7} read-only summary", close: {
                state.closePanel()
                chrome.closeOverlays()
            })
            if let banner = page.banner {
                PanelNote(text: "\(banner.title). \(banner.detail)", icon: .warning)
            }
            if !page.facts.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(page.facts.enumerated()), id: \.offset) { index, fact in
                        PanelKeyValueRow(key: fact.key, value: fact.value, isCode: RulesPanelFacts.isCode(fact.key), isFirst: index == 0)
                    }
                }
            }
            let notes = page.notes + (page.source.map { [$0] } ?? [])
            if !notes.isEmpty {
                VStack(alignment: .leading, spacing: SpaceRole.step8) {
                    ForEach(notes, id: \.self) { note in
                        Text(note).typeRole(.bodyText).foregroundStyle(ColorRole.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

// MARK: Nothing selected: the wide allows

private struct RulesIdlePanel: View {
    let state: RulesPageState
    let list: RulesListModel
    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        let wide = list.wideAllows
        RightPanel(scrolls: true, isSheet: isSheet) {
            VStack(alignment: .leading, spacing: 0) {
                PanelListHead(title: "Wide allows", count: NumberWording.plural(wide.count, "rule"))
                if wide.isEmpty {
                    Text("No rule opens a whole tool.").typeRole(.bodyText).foregroundStyle(ColorRole.ink3)
                } else {
                    PanelTaskList {
                        ForEach(wide, id: \.rule.id) { item in
                            PanelTaskRow(name: item.rule.rule.rule, isMono: true) {
                                Text(item.file.label)
                            } trailing: {
                                CommandButton("Change to Ask", isLoading: state.pendingVerdict(item.rule.rule, in: item.file.file) != nil) {
                                    state.change(item.rule.rule, to: .ask, fileName: item.file.fileName, in: item.file.file)
                                }
                                .disabled(!item.file.isWritable)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// The panel's words and paths, pure for the tests.
enum RulesPanelFacts {
    /// "Rules · shared · .claude/settings.json", "Rules · all projects · ~/.claude/settings.json".
    static func subLine(_ file: RulesFileRow) -> String {
        let scope = file.file == .global ? "all projects" : file.scopeWord
        return "Rules \u{00B7} \(scope) \u{00B7} \(file.shownPath)"
    }

    /// Rules in this file, its wide allows, and Allow · ask · deny ("2 · 3 · 1"); "–" for a file that could not be read.
    static func stats(_ file: RulesFileRow) -> [PanelStat] {
        let counts = CoreVerdict.allCases.map { RuleFileRowColumns.figure(file.count($0)) }.joined(separator: " \u{00B7} ")
        return [
            PanelStat(label: "Rules", figure: RuleFileRowColumns.figure(file.total), unit: "in this file"),
            PanelStat(label: "Wide allows", figure: NumberWording.count(file.wide), unit: file.wide == 1 ? "rule" : "rules"),
            PanelStat(label: "Allow \u{00B7} ask \u{00B7} deny", figure: counts, unit: ""),
        ]
    }

    /// The file on disk for Reveal in Finder: a project's under its folder; the global one under Claude Code's root as
    /// `loadout.rows` reports it. Nil when that root is not known.
    static func path(_ file: RulesFileRow, roots: [String: String]) -> String? {
        let name = file.file.scope == .local ? "settings.local.json" : "settings.json"
        if let dir = file.file.dir { return (dir as NSString).appendingPathComponent(".claude/\(name)") }
        return roots["claude"].map { (($0 as NSString).expandingTildeInPath as NSString).appendingPathComponent(name) }
    }

    /// A summary value that is a setting's own word (`on-request`, `workspace-write`) is set in monospace.
    static func isCode(_ key: String) -> Bool { key == "Approval policy" || key == "Sandbox" }
}

/// What a capability change will write, before it writes (the mock's `capPreview`): the change, the file, the warning when
/// the cell will still not read the chosen verdict, Cancel and `Change to …`. A same-value pick reads "Nothing to change"
/// with the button disabled, so nothing is written. Esc and an outside click close it.
struct RulesPreviewPopover: View {
    let row: RulesCapabilityRow
    let request: RulesPreviewRequest
    let fileName: String
    let state: RulesPageState

    var body: some View {
        PopoverPanel(label: "Preview", close: { state.closePreview() }) {
            switch request.phase {
            case .loading:
                Text("\(row.label) \u{2192} \(PermissionDial.title(request.verdict))").typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                Text("Reading what would change\u{2026}").typeRole(.quiet).foregroundStyle(ColorRole.ink3)
                buttons(confirm: "Change to \(PermissionDial.title(request.verdict))", enabled: false, loading: true)
            case .failed(let message):
                Text("\(row.label) \u{2192} \(PermissionDial.title(request.verdict))").typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step6) {
                    FrameGlyph(.xCircleFill, side: SizeRole.icon12, ink: ColorRole.stateCritical, label: "Refused")
                    Text(message).typeRole(.quiet).foregroundStyle(ColorRole.ink2).fixedSize(horizontal: false, vertical: true)
                }
                buttons(confirm: nil, enabled: false, loading: false)
            case .ready(let preview):
                let text = RulesPreviewText(row: row, preview: preview, fileName: fileName)
                Text(text.title).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                InlineCodeText(text.whatSpans)
                if let warning = text.warningSpans {
                    HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step6) {
                        FrameGlyph(.warningFill, side: SizeRole.icon12, ink: ColorRole.stateAttention, label: "Needs attention")
                        InlineCodeText(warning)
                    }
                }
                buttons(confirm: text.confirmTitle, enabled: !text.isNothing, loading: false)
            }
        }
    }

    private func buttons(confirm: String?, enabled: Bool, loading: Bool) -> some View {
        HStack(spacing: SpaceRole.step8) {
            Spacer(minLength: 0)
            CommandButton("Cancel") { state.closePreview() }
                .keyboardShortcut(.cancelAction)
            if let confirm {
                CommandButton(confirm, tone: .primary, isLoading: loading) { state.confirmPreview(row, fileName: fileName) }
                    .disabled(!enabled)
            }
        }
    }
}
