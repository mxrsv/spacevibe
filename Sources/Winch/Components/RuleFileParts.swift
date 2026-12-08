import SwiftUI

// The dark mock's Rules parts (`pages/rules.mjs`; mock S39, S42, S48, S49, D18, D19): the file list's column head and row
// columns, the read-only agent row under the files, the verdict dropdown, a capability cell, a rule row of the panel and the
// key and value rows of a read-only summary. Verdicts are neutral grey; amber marks a wide allow only, with the unlock glyph
// (S48). Pure views: the screen hands them words, figures and actions.

/// The column head over the file rows (`.rl-head`): "File" at the left, then Rules, Allow, Ask and Deny right-aligned in their
/// columns and the empty wide column, 12 `ink3`, 24 high. It sits in the rows' column, so its text edges are the rows'.
struct RuleFileColumnHead: View {
    var body: some View {
        HStack(spacing: RulesPartRole.columnGap) {
            caption("File").frame(maxWidth: .infinity, alignment: .leading)
            caption("Rules").frame(width: RulesPartRole.rulesColumn, alignment: .trailing)
            ForEach(["Allow", "Ask", "Deny"], id: \.self) { word in
                caption(word).frame(width: RulesPartRole.verdictColumn, alignment: .trailing)
            }
            Color.clear.frame(width: RulesPartRole.wideColumn, height: 0)
        }
        .padding(.horizontal, SpaceRole.step8)
        .frame(height: RulesPartRole.headHeight)
        .accessibilityHidden(true)
    }

    private func caption(_ text: String) -> some View {
        Text(text).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
    }
}

/// One file row's columns (`.rl-list li`): the name (500 on a lit row) with its scope word at 12 `ink3`, the rule count at 500,
/// the allow, ask and deny counts at `ink2` (`ink3` for a zero), then the wide allows in amber with the unlock glyph, empty
/// when there are none. A count that is not known (the file could not be read) is "–".
struct RuleFileRowColumns: View {
    let name: String
    let scope: String
    let total: Int?
    let allow: Int?
    let ask: Int?
    let deny: Int?
    let wide: Int

    @Environment(\.listRowLight) private var light

    var body: some View {
        HStack(spacing: RulesPartRole.columnGap) {
            HStack(alignment: .firstTextBaseline, spacing: RulesPartRole.nameGap) {
                Text(name)
                    .typeRole(light.isSelected ? .bodyMedium : .bodyText)
                    .foregroundStyle(ColorRole.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(scope).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1).fixedSize()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            FigureText(Self.figure(total), role: .bodyMedium)
                .foregroundStyle(ColorRole.ink)
                .frame(width: RulesPartRole.rulesColumn, alignment: .trailing)
            ForEach(Array([allow, ask, deny].enumerated()), id: \.offset) { _, count in
                FigureText(Self.figure(count), role: .bodyText)
                    .foregroundStyle(count == nil || count == 0 ? ColorRole.ink3 : ColorRole.ink2)
                    .frame(width: RulesPartRole.verdictColumn, alignment: .trailing)
            }
            HStack(spacing: RulesPartRole.wideGap) {
                if wide > 0 {
                    FrameGlyph(.lockOpen, side: RulesPartRole.markGlyph, ink: ColorRole.stateAttention)
                    FigureText("\(wide)", role: .bodyMedium).foregroundStyle(ColorRole.stateAttention)
                }
            }
            .frame(width: RulesPartRole.wideColumn, alignment: .trailing)
        }
    }

    static func figure(_ count: Int?) -> String { count.map(NumberWording.count) ?? "\u{2013}" }
}

/// A file row while the global file is read (`skRow` in the file grid, mock S73): a name block whose width cycles through
/// `PendingRole.skeletonNameWidths`, then a number block in each figure column.
struct RuleFileSkeletonColumns: View {
    let index: Int

    var body: some View {
        let widths = PendingRole.skeletonNameWidths
        HStack(spacing: RulesPartRole.columnGap) {
            SkeletonBlock(width: widths[index % widths.count], height: PendingRole.skeletonLineHeight,
                          corner: .radius(PendingRole.skeletonLineCorner))
                .frame(maxWidth: .infinity, alignment: .leading)
            number.frame(width: RulesPartRole.rulesColumn, alignment: .trailing)
            ForEach(0..<3, id: \.self) { _ in number.frame(width: RulesPartRole.verdictColumn, alignment: .trailing) }
            Color.clear.frame(width: RulesPartRole.wideColumn, height: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading")
    }

    private var number: some View {
        SkeletonBlock(width: PendingRole.skeletonNumberWidth, height: PendingRole.skeletonLineHeight,
                      corner: .radius(PendingRole.skeletonLineCorner))
    }
}

/// A list card's muted foot (`p.card-foot`): a hairline, then 12 under it one line at 12 `ink3` (Rules: the agents the core
/// reports with no rules support, mock S38, S41).
struct ListCardFootNote: View {
    let text: String

    var body: some View {
        Text(text)
            .typeRole(.quiet)
            .foregroundStyle(ColorRole.ink3)
            .lineLimit(2)
            .padding(.top, PendingRole.footTop)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { PanelHairline() }
    }
}

/// An agent whose rules are shown read only (`.rl-codex-list li`): its logo tile, the name at `ink2` (`ink` on a lit row) and
/// the lock (mock S42: read-only is the lock glyph, no badge). No figures.
struct ReadOnlyAgentRowColumns: View {
    let name: String
    let glyph: AgentTileGlyph

    @Environment(\.listRowLight) private var light

    var body: some View {
        HStack(spacing: RulesPartRole.nameGap) {
            AgentLogoTile(name, glyph: glyph)
            Text(name)
                .typeRole(light.isSelected ? .bodyMedium : .bodyText)
                .foregroundStyle(light.isSelected ? ColorRole.ink : ColorRole.ink2)
                .lineLimit(1)
            FrameGlyph(.lockSimple, side: RulesPartRole.markGlyph, ink: ColorRole.ink3, label: "Read-only summary")
            Spacer(minLength: 0)
        }
    }
}

/// The hairline and room that set the read-only agents apart from the files (`.rl-codex-list` margin, border and padding).
struct ReadOnlyListDivider: View {
    var body: some View {
        Rectangle()
            .fill(ColorRole.hairline)
            .frame(height: StrokeRole.hairline)
            .padding(.horizontal, SpaceRole.step8)
            .padding(.vertical, RulesPartRole.readOnlyGap)
            .accessibilityHidden(true)
    }
}

/// A verdict dropdown (`.rl-dd`): a 32 pt capsule with a 1 pt `controlBorder` edge, the word at 12 `ink` and a 13 pt `ink3`
/// caret; 70 wide in a rule row (`isFixedWidth`), hugging its word in a capability cell. A press opens the Allow / Ask / Deny
/// menu; a pick that differs from the shown verdict reaches `pick`. While a write runs (`pending`) it shows the verdict being
/// written with the spinner and takes no press. Hover: `hoverFill` and `hoverBorder`.
struct VerdictMenuPill: View {
    let title: String
    let label: String
    var isFixedWidth = true
    var pending: String?
    let options: [(id: String, title: String)]
    let chosen: String?
    let pick: (String) -> Void

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.specimenInteraction) private var specimen
    @State private var isHovered = false
    @State private var isOpen = false

    var body: some View {
        let lit = isEnabled && pending == nil && (isHovered || isOpen || specimen.contains(.hover))
        Button { isOpen.toggle() } label: {
            HStack(spacing: isFixedWidth ? RulesPartRole.verdictPillGap : RulesPartRole.cellPillGap) {
                Text(pending ?? title).typeRole(.quiet).foregroundStyle(ColorRole.ink).lineLimit(1).fixedSize()
                if isFixedWidth { Spacer(minLength: 0) }
                if pending != nil {
                    ButtonSpinner().frame(width: RulesPartRole.caretGlyph, height: RulesPartRole.caretGlyph)
                } else {
                    FrameGlyph(.caretDown, side: RulesPartRole.caretGlyph, ink: ColorRole.ink3)
                }
            }
            .padding(.leading, isFixedWidth ? RulesPartRole.verdictPillLeading : RulesPartRole.cellPillLeading)
            .padding(.trailing, isFixedWidth ? RulesPartRole.verdictPillTrailing : RulesPartRole.cellPillTrailing)
            .frame(width: isFixedWidth ? RulesPartRole.verdictPillWidth : nil, height: RulesPartRole.verdictPillHeight)
            .background(lit ? ColorRole.hoverFill : .clear, in: Capsule())
            .overlay(Capsule().strokeBorder(lit ? ColorRole.hoverBorder : ColorRole.controlBorder, lineWidth: StrokeRole.hairline))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .focusEffectDisabled()
        .disabled(pending != nil)
        .opacity(isEnabled ? 1 : OpacityRole.disabled)
        .onHover { isHovered = $0 }
        .help("Change verdict")
        .accessibilityLabel(label)
        .accessibilityValue(pending ?? title)
        .anchoredOverlay(isPresented: isOpen, id: "verdict.menu", placement: .menu(.trailing), onOutsideTap: { isOpen = false }) {
            MenuPanel(entries: options.map { MenuPanelEntry(id: $0.id, title: $0.title, isChosen: $0.id == chosen) },
                      pick: { id in
                          isOpen = false
                          if id != chosen { pick(id) }
                      },
                      close: { isOpen = false })
        }
    }
}

/// One capability of a file (`.rl-cap`, mock D19): its short label at 12 `ink3` over its control, with the amber unlock mark
/// after the label when a wide allow opens it (`why` is the mark's tooltip). The control is the screen's: a verdict dropdown,
/// or `MixedCapabilityWord`.
struct CapabilityCell<Control: View>: View {
    let label: String
    var help = ""
    var openedBy: String?
    private let control: Control

    init(label: String, help: String = "", openedBy: String? = nil, @ViewBuilder control: () -> Control) {
        self.label = label
        self.help = help
        self.openedBy = openedBy
        self.control = control()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: RulesPartRole.capabilityLabelGap) {
            HStack(spacing: RulesPartRole.capabilityMarkGap) {
                Text(label).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1).fixedSize()
                if let openedBy {
                    FrameGlyph(.lockOpen, side: RulesPartRole.markGlyph, ink: ColorRole.stateAttention, label: openedBy)
                        .help(openedBy)
                }
            }
            .help(help)
            control
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

/// "Mixed" in a capability cell (`.rl-mixed`): 12 `ink3`, 32 high, 8 in. Narrow rules decide the cell; it cannot be set.
struct MixedCapabilityWord: View {
    var body: some View {
        Text("Mixed")
            .typeRole(.quiet)
            .foregroundStyle(ColorRole.ink3)
            .padding(.leading, RulesPartRole.mixedLeading)
            .frame(height: RulesPartRole.verdictPillHeight)
            .help("Narrow rules decide this; change them below")
    }
}

/// One rule in the panel (`.rl-rules li`): 40 high, a hairline above all but the first; `leading` (a checkbox in select mode,
/// then the verdict dropdown), the pattern in 12 monospace `ink` cut in the middle, the amber `Wide` badge on a wide allow,
/// and `trailing` (the remove button).
struct PanelRuleRow<Leading: View, Trailing: View>: View {
    let pattern: String
    let isWide: Bool
    var isFirst = false
    private let leading: Leading
    private let trailing: Trailing

    init(pattern: String, isWide: Bool, isFirst: Bool = false, @ViewBuilder leading: () -> Leading,
         @ViewBuilder trailing: () -> Trailing) {
        self.pattern = pattern
        self.isWide = isWide
        self.isFirst = isFirst
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: RulesPartRole.ruleRowGap) {
            leading
            MiddleTruncatedText(pattern)
                .typeRole(.mono)
                .foregroundStyle(ColorRole.ink)
                .help(pattern)
                .frame(maxWidth: .infinity, alignment: .leading)
            if isWide { ToneBadge("Wide", tone: .amber, icon: .lockOpen) }
            trailing
        }
        .frame(height: RulesPartRole.ruleRowHeight)
        .overlay(alignment: .top) { if !isFirst { PanelHairline() } }
        .accessibilityElement(children: .contain)
    }
}

/// One key and value of a read-only summary (`.kv.flush`): the key at 13 `ink`, the value at the trailing edge at 13 `ink2`,
/// in 12 monospace when it is a setting's own word (`isCode`); a hairline between rows.
struct PanelKeyValueRow: View {
    let key: String
    let value: String
    var isCode = false
    var isFirst = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step12) {
            Text(key).typeRole(.bodyText).foregroundStyle(ColorRole.ink).lineLimit(1)
            Spacer(minLength: 0)
            Text(value)
                .typeRole(isCode ? .mono : .bodyText)
                .foregroundStyle(ColorRole.ink2)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(value)
        }
        .padding(.top, isFirst ? 0 : RulesPartRole.factRowPadding)
        .padding(.bottom, RulesPartRole.factRowPadding)
        .overlay(alignment: .top) { if !isFirst { PanelHairline() } }
        .accessibilityElement(children: .combine)
    }
}
