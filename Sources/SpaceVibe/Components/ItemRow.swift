import SwiftUI

/// A row's height (DS-R5): 48 in a table, 60 when its logo toggles wrap to a second line (from 6 CLIs at 5 per line), 44 in
/// a list, 40 in the ranked Skills list (one line, no sub-line).
enum ItemRowHeight: Hashable, Sendable {
    case table, tableWrapped, list, ranked

    var points: CGFloat {
        switch self {
        case .table: SizeRole.tableRow
        case .tableWrapped: SizeRole.tableRowWrapped
        case .list: SizeRole.listRow
        case .ranked: SizeRole.rankedRow
        }
    }
}

/// How the selected row shows: the neutral selection fill across the row (every table), or in the ranked list the raised
/// fill inside a 1 pt ring in the primary, rounded like the card's rows, or the raised fill alone for a row ticked in select mode
/// (the ring means "open in the panel", RS-T9).
enum ItemRowSelection: Hashable, Sendable {
    case fill, ring, raised
}

/// A row's checkbox (see `ItemRow.Check`).
struct ItemRowCheck {
    let value: CheckboxValue
    let label: String
    let toggle: () -> Void
    /// A box that cannot be ticked (a plugin's skill): dimmed and inert, its `help` saying why.
    var isEnabled = true
    var help: String?
}

/// One row of a list or table in the new frame (DS-R10 "Row"; the mock's `.tr`), beside v5's `ListRow`. Plain, hover
/// (`hoverFill`), selected (`selectionFill`, neutral, never the primary), keyboard focus (the 3 pt bar, RD29) and disabled
/// (.42). Height: 48 in a table, 60 when its logo toggles wrap to a second line, 44 in a list (DS-R5); the content decides
/// nothing about it, so a long name or a warning never moves the rows below (FE-L1).
///
/// - Checkbox: only where the list has a bulk action (RD40), as a `CheckboxCell` in the 28 pt cell at the leading end; the
///   whole cell ticks it, and a click elsewhere selects the row instead. Nothing is ticked at first (RD41).
/// - Actions: a row without `actions` inserts nothing and reserves nothing, selected or not. With `actions`, every row keeps
///   a fixed-width trailing cell (`actionsWidth`), and only the selected row fills it (RD41), so selecting a row never moves
///   a column (FE-L1); a button label that does not fit is cut, the cell never grows. The same actions are menu commands,
///   context-menu items and accessibility actions, because Tab does not enter table cells (RB-T0c, R3): the page hands one
///   `[FrameRowAction]` to `FrameRowActionButtons`, `frameRowActions` and `frameSelectedRowActions`
///   (`Shell/FrameRowActions.swift`).
/// - Selecting is a click on the row or the arrow keys of the list (`listKeyboardSelection`; in the frame `frameListKeys`);
///   it never opens the overlay inspector or starts work (FE-I2).
struct ItemRow<Content: View, Actions: View>: View {
    typealias Height = ItemRowHeight

    /// The row's checkbox, when the list has a bulk action. One type whatever the row's content (`ItemRowCheck`), so a page can
    /// build it before it has its content's type.
    typealias Check = ItemRowCheck

    var height: Height = .table
    var selection: ItemRowSelection = .fill
    var isSelected = false
    /// The arrow keys moved the selection here (draws the focus bar).
    var isKeyboardFocused = false
    var check: Check?
    /// The name VoiceOver reads for the row.
    let label: String
    /// Nil: the row is never selected (a list with no inspector, Clean): a click does nothing, the pointer stays the arrow.
    let select: (() -> Void)?
    /// The trailing actions cell's width on every row; nil: the row has no actions and no cell.
    var actionsWidth: CGFloat?
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.specimenInteraction) private var specimen
    @State private var hovering = false

    init(label: String, height: Height = .table, isSelected: Bool = false, isKeyboardFocused: Bool = false,
         check: Check? = nil, actionsWidth: CGFloat = TableColumnWidth.action, select: @escaping () -> Void,
         @ViewBuilder content: () -> Content, @ViewBuilder actions: () -> Actions) {
        self.init(label: label, height: height, isSelected: isSelected, isKeyboardFocused: isKeyboardFocused, check: check,
                  cellWidth: actionsWidth, select: select, content: content(), actions: actions())
    }

    private init(label: String, height: Height, isSelected: Bool, isKeyboardFocused: Bool, check: Check?, cellWidth: CGFloat?,
                 select: (() -> Void)?, content: Content, actions: Actions) {
        self.label = label
        self.height = height
        self.isSelected = isSelected
        self.isKeyboardFocused = isKeyboardFocused
        self.check = check
        self.actionsWidth = cellWidth
        self.select = select
        self.content = content
        self.actions = actions
    }

    var body: some View {
        let hovered = isEnabled && (hovering || specimen.contains(.hover))
        HStack(spacing: SpaceRole.step12) {
            if let check {
                checkbox(check)
            }
            content
                .frame(maxWidth: .infinity, alignment: .leading)
            if let width = ItemRowLayout.actionsCellWidth(actionsWidth) {
                HStack(spacing: SpaceRole.step8) {
                    if ItemRowLayout.fillsActions(isSelected: isSelected) { actions }
                }
                .lineLimit(1)
                .frame(width: width, alignment: .trailing)
            }
        }
        .padding(.horizontal, SpaceRole.step12)
        .frame(maxWidth: .infinity, minHeight: height.points, alignment: .leading)
        .modifier(ItemRowGround(selection: selection, isSelected: isSelected, hovered: hovered))
        .focusBar(FocusBarRule.isShown(ownFocus: isKeyboardFocused, specimen: specimen.contains(.focus)))
        .opacity(isEnabled ? 1 : OpacityRole.disabled)
        .contentShape(Rectangle())
        .onTapGesture { if isEnabled { select?() } }
        .pointerStyle(isEnabled && select != nil ? .link : .default)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : select == nil ? [] : .isButton)
        .accessibilityAction { select?() }
    }

    @ViewBuilder
    private func checkbox(_ check: Check) -> some View {
        let box = CheckboxCell(check.value, label: check.label, toggle: check.toggle).disabled(!check.isEnabled)
        if let help = check.help { box.help(help) } else { box }
    }

    /// The ranked list's selected row: the raised fill and a ring in the primary (see `ItemRowSelection.ring`).
    func selectionRing() -> Self {
        var copy = self
        copy.selection = .ring
        return copy
    }

    /// The selection style by value (the ranked Skills list picks ring or raised per row).
    func selectionStyle(_ style: ItemRowSelection) -> Self {
        var copy = self
        copy.selection = style
        return copy
    }

    /// A row ticked in select mode: the raised fill, no ring (the ring means "open in the panel").
    func selectionRaised() -> Self {
        var copy = self
        copy.selection = .raised
        return copy
    }

    /// Selected wins over hover; a plain row draws no ground.
    static func fill(selected: Bool, hovered: Bool) -> Color {
        selected ? ColorRole.selectionFill : hovered ? ColorRole.hoverFill : .clear
    }
}

extension ItemRow where Actions == EmptyView {
    /// A row with no actions: no trailing cell, so selecting it inserts and spaces nothing.
    init(label: String, height: Height = .table, isSelected: Bool = false, isKeyboardFocused: Bool = false,
         check: Check? = nil, select: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(label: label, height: height, isSelected: isSelected, isKeyboardFocused: isKeyboardFocused, check: check,
                  cellWidth: nil, select: select, content: content(), actions: EmptyView())
    }

    /// A row that is never selected (the mock's `cursor:default` rows of Clean, a page with no inspector): no click target and
    /// the arrow pointer; only its own controls act. The keyboard focus bar still shows on the row the arrows reached.
    init(label: String, height: Height = .table, isKeyboardFocused: Bool = false, @ViewBuilder content: () -> Content) {
        self.init(label: label, height: height, isSelected: false, isKeyboardFocused: isKeyboardFocused, check: nil,
                  cellWidth: nil, select: nil, content: content(), actions: EmptyView())
    }
}

/// The ground of a row: the fill, or in the ring style the raised fill with the primary ring when selected, and the hover
/// fill in the same rounded shape otherwise.
private struct ItemRowGround: ViewModifier {
    let selection: ItemRowSelection
    let isSelected: Bool
    let hovered: Bool

    func body(content: Content) -> some View {
        switch selection {
        case .fill:
            content.background(ItemRow<EmptyView, EmptyView>.fill(selected: isSelected, hovered: hovered))
        case .raised:
            let shape = CornerRoleShape(.radius(RadiusRole.step8))
            content.background(isSelected ? ColorRole.raisedSurface : hovered ? ColorRole.hoverFill : .clear, in: shape)
        case .ring:
            let shape = CornerRoleShape(.radius(RadiusRole.step8))
            content
                .background(isSelected ? ColorRole.raisedSurface : hovered ? ColorRole.hoverFill : .clear, in: shape)
                .overlay { if isSelected { shape.strokeBorder(ColorRole.primaryAction, lineWidth: StrokeRole.hairline) } }
        }
    }
}

/// The trailing cell rule of `ItemRow` (FE-L1), pure so the tests read it: the cell's width depends only on whether the row
/// has actions, never on selection; only what fills it does.
enum ItemRowLayout {
    static func actionsCellWidth(_ actionsWidth: CGFloat?) -> CGFloat? { actionsWidth }
    static func fillsActions(isSelected: Bool) -> Bool { isSelected }
}

/// A row's name and its sub-line (the mock's `.nm`): the name in `bodyMedium` `ink` (the mock's `.nm b` at 500), cut in
/// the middle with the full text as its tooltip (RD-R17), and 2 pt under it a quiet sub-line in `ink3` that ends in an
/// ellipsis. An optional category icon leads the name line, inline, in its tone (the mock's `cat-` span, 8 apart); the
/// sub-line starts under the icon, at the cell's leading edge.
struct ItemRowTitle: View {
    let name: String
    var sub: String?
    var icon: FrameIcon?
    var iconInk: Color?

    var body: some View {
        VStack(alignment: .leading, spacing: SpaceRole.step2) {
            HStack(spacing: SpaceRole.step8) {
                if let icon { FrameGlyph(icon, side: SizeRole.icon16, ink: iconInk ?? ColorRole.ink3) }
                MiddleTruncatedText(name)
                    .typeRole(.bodyMedium)
                    .foregroundStyle(ColorRole.ink)
            }
            if let sub {
                Text(sub)
                    .typeRole(.quiet)
                    .foregroundStyle(ColorRole.ink3)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }
}
