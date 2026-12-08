import SwiftUI

/// One line of a menu (the mock's `.ov-mi`): an optional lead (an agent tile or an icon), the title, and at the trailing edge
/// the check of the chosen line, else a count ("13 skills"), a quiet note ("Not supported") or a shortcut ("⇧⌘T"). A
/// disabled line is shown dimmed and cannot be picked; a destructive one (Remove…, Stop…) is red and sits after a separator.
struct MenuPanelEntry: Hashable, Identifiable, Sendable {
    enum Lead: Hashable, Sendable {
        case none
        case cli(CLIIdentity)
        case icon(FrameIcon)
    }

    let id: String
    let title: String
    var lead: Lead = .none
    /// A figure ("13 skills") at the trailing edge.
    var count: String?
    /// A quiet word that is not a figure ("Not supported").
    var note: String?
    var shortcut: String?
    var isChosen = false
    var isEnabled = true
    var isDestructive = false
    /// A separator before the line (`.ov-sep`): after "All Agents", before a destructive line.
    var separatorBefore = false

    /// What the line shows at its trailing edge: the chosen line's check wins.
    var trailing: MenuCardTrailing {
        if isChosen { return .check }
        if let count { return .count(count) }
        if let note { return .note(note) }
        if let shortcut { return .shortcut(shortcut) }
        return .none
    }

    /// What VoiceOver reads after the title.
    var spokenValue: String {
        [isChosen ? "selected" : nil, count, note, shortcut].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The keyboard of a menu: ↑ and ↓ move over enabled lines, wrapping; nothing highlighted starts at the chosen line, else the
/// first. Pure (`FrameBlockLogicTests`).
enum MenuPanelKeys {
    static func start(_ entries: [MenuPanelEntry]) -> String? {
        (entries.first { $0.isChosen && $0.isEnabled } ?? entries.first(where: \.isEnabled))?.id
    }

    static func step(from id: String?, by delta: Int, in entries: [MenuPanelEntry]) -> String? {
        let enabled = entries.filter(\.isEnabled)
        guard !enabled.isEmpty else { return nil }
        guard let id, let index = enabled.firstIndex(where: { $0.id == id }) else { return start(entries) }
        return enabled[(index + delta % enabled.count + enabled.count) % enabled.count].id
    }
}

/// A dropdown or context menu drawn as the mock's menu card (`MenuCard`, out/overlay-menu.png and overlay-context.png): an
/// optional caption, then the lines. The pointer and ↑↓ move one highlight; Return or a click picks; Esc closes (`close`).
/// The caller anchors it with `anchoredOverlay(… placement: .menu(.trailing) or .context(at:), onOutsideTap:)`, so an outside
/// click closes it too, and gives the focus back to its button.
struct MenuPanel: View {
    var heading: String?
    let entries: [MenuPanelEntry]
    var width: CGFloat = OverlayRole.menuMinWidth
    /// The line highlighted when it opens (a shot); nil starts at the chosen line, else the first.
    var initialHighlight: String?
    let pick: (String) -> Void
    let close: () -> Void

    @State private var highlighted: String?
    @FocusState private var focused: Bool

    var body: some View {
        MenuCard(width: width) {
            if let heading { MenuCardCaption(heading) }
            ForEach(entries) { entry in
                if entry.separatorBefore { MenuCardSeparator() }
                MenuCardRow(entry.title, trailing: entry.trailing, isPicked: entry.isChosen, isHighlighted: highlighted == entry.id,
                            isDestructive: entry.isDestructive, isEnabled: entry.isEnabled,
                            onHover: { inside in if inside, entry.isEnabled { highlighted = entry.id } },
                            action: { if entry.isEnabled { pick(entry.id) } }) {
                    MenuPanelLead(lead: entry.lead)
                }
                .accessibilityLabel(entry.title)
                .accessibilityValue(entry.spokenValue)
            }
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onAppear {
            highlighted = initialHighlight ?? MenuPanelKeys.start(entries)
            focused = true
        }
        .onKeyPress(.downArrow) { highlighted = MenuPanelKeys.step(from: highlighted, by: 1, in: entries); return .handled }
        .onKeyPress(.upArrow) { highlighted = MenuPanelKeys.step(from: highlighted, by: -1, in: entries); return .handled }
        .onKeyPress(.return) {
            guard let highlighted, entries.contains(where: { $0.id == highlighted && $0.isEnabled }) else { return .ignored }
            pick(highlighted)
            return .handled
        }
        .onExitCommand(perform: close)
    }
}

/// A menu line's lead: an agent's 20 pt tile, an icon at 16, or nothing.
private struct MenuPanelLead: View {
    let lead: MenuPanelEntry.Lead

    var body: some View {
        switch lead {
        case .none: EmptyView()
        case .cli(let cli): AgentLogoTile(cli.name, glyph: CoreLimitsCLI(rawValue: cli.id).map(AgentTileGlyph.mark) ?? .letter(of: cli.name))
        case .icon(let icon): MenuCardIcon(icon: icon)
        }
    }
}
