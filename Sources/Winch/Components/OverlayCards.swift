import SwiftUI

// The dark mock's overlays (`src/overlay-parts.mjs`, `pages/overlays.mjs`; out/overlay-*.png; PT-R2): the toast after a
// write, the confirmation, and the menu card for a dropdown and a context menu. These are looks only: the write paths stay
// in `FrameWrites` and `ToastCenter`; `FrameToastHost` places the toast, a page's `FrameDialog` the confirmation, and
// `MenuPanel` (through `anchoredOverlay`) the menus.

/// The overlay surface every card here shares: `raisedSurface` (the confirmation: `groupSurface`), a 1 pt `controlBorder`
/// edge, radius 14 and the overlay shadow.
private extension View {
    func overlayCard(fill: Color = ColorRole.raisedSurface) -> some View {
        edgedCard(fill: fill, edge: ColorRole.controlBorder, radius: RadiusRole.step14)
            .shadow(color: ColorRole.menuCardShadow, radius: OverlayRole.shadowRadius, y: OverlayRole.shadowY)
    }
}

/// What a toast reports: a write that went through, one that went through in part, or one the core refused.
enum ToastCardTone: Hashable, Sendable {
    /// Green check: the write is done (`.ov-toast`).
    case done
    /// Amber warning: some of it changed (`.ov-toast.warn`, RD65); never red, because something did change.
    case partial
    /// Red: nothing changed, the core refused the write.
    case refused

    var icon: FrameIcon {
        switch self {
        case .done: .checkCircleFill
        case .partial: .warning
        case .refused: .xCircleFill
        }
    }

    var ink: Color {
        switch self {
        case .done: ColorRole.stateOk
        case .partial: ColorRole.stateAttention
        case .refused: ColorRole.stateCritical
        }
    }

    /// The glyph's spoken name.
    var spokenState: String {
        switch self {
        case .done: "Done"
        case .partial: "Partly done"
        case .refused: "Refused"
        }
    }

    /// A partial or refused toast holds more than one line, so its parts align to the top (`.ov-toast.warn.tall`).
    var alignsTop: Bool { self != .done }
}

/// The toast (`.ov-toast`): the tone's glyph, what happened at 13/500 and up to a few 12 `ink3` lines under it, the
/// actions the host hands in (Undo, Details) with the shortcut that does the same (`⌘Z`), a 1 pt separator and the Dismiss
/// `×`. `raisedSurface`, `controlBorder` edge, radius 14, at least 56 high, at most as wide as the list column; the host puts
/// it at the bottom centre of the list column, 20 above the window edge.
struct ToastCard<Actions: View>: View {
    let tone: ToastCardTone
    let title: String
    var lines: [String] = []
    var shortcut: String?
    /// The most lines the quiet lines take together until Details opens them (`ToastText.refusedLineLimit`); nil for all.
    var lineLimit: Int?
    var dismiss: (() -> Void)?
    /// The width the quiet lines are laid out at, so the host can tell whether Details is needed.
    var onLinesWidth: ((CGFloat) -> Void)?
    private let actions: Actions

    @State private var dismissHovered = false

    init(tone: ToastCardTone = .done, title: String, lines: [String] = [], shortcut: String? = nil, lineLimit: Int? = nil,
         dismiss: (() -> Void)? = nil, onLinesWidth: ((CGFloat) -> Void)? = nil, @ViewBuilder actions: () -> Actions) {
        self.tone = tone
        self.title = title
        self.lines = lines
        self.shortcut = shortcut
        self.lineLimit = lineLimit
        self.dismiss = dismiss
        self.onLinesWidth = onLinesWidth
        self.actions = actions()
    }

    var body: some View {
        HStack(alignment: tone.alignsTop ? .top : .center, spacing: OverlayRole.toastGap) {
            FrameGlyph(tone.icon, side: SizeRole.icon16, ink: tone.ink, label: tone.spokenState)
                .padding(.top, tone.alignsTop ? OverlayRole.toastGlyphDrop : 0)
            VStack(alignment: .leading, spacing: OverlayRole.toastLineGap) {
                Text(title)
                    .typeRole(.bodyMedium)
                    .foregroundStyle(ColorRole.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !lines.isEmpty {
                    // One text, so the line limit counts every quiet line together (RD-R17: 3 lines, then Details).
                    Text(lines.joined(separator: "\n"))
                        .typeRole(.quiet)
                        .foregroundStyle(ColorRole.ink3)
                        .lineLimit(lineLimit)
                        .truncationMode(.tail)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { onLinesWidth?($0) }
                }
            }
            .frame(maxWidth: OverlayRole.toastTextMaxWidth, alignment: .leading)
            HStack(spacing: OverlayRole.toastHintGap) {
                actions
                if let shortcut {
                    Text(shortcut)
                        .typeRole(.quiet)
                        .foregroundStyle(ColorRole.ink3)
                        .accessibilityHidden(true)
                }
            }
            .fixedSize()
            .padding(.leading, OverlayRole.toastHintLead)
            if let dismiss {
                Rectangle()
                    .fill(ColorRole.controlBorder)
                    .frame(width: StrokeRole.hairline, height: OverlayRole.toastSeparatorHeight)
                    .padding(.horizontal, OverlayRole.toastSeparatorMargin)
                    .padding(.top, tone.alignsTop ? OverlayRole.toastSeparatorMargin : 0)
                    .accessibilityHidden(true)
                Button(action: dismiss) {
                    FrameGlyph(.x, side: SizeRole.icon16, ink: ColorRole.ink2)
                        .frame(width: OverlayRole.toastDismissSide, height: OverlayRole.toastDismissSide)
                        .background(RoundedRectangle(cornerRadius: RadiusRole.step8).fill(dismissHovered ? ColorRole.controlBorder : .clear))
                        .contentShape(RoundedRectangle(cornerRadius: RadiusRole.step8))
                }
                .buttonStyle(.plain)
                .pointerCursor()
                .onHover { dismissHovered = $0 }
                .accessibilityLabel("Dismiss")
            }
        }
        .padding(.leading, OverlayRole.toastLeading)
        .padding(.trailing, OverlayRole.toastPadding)
        .padding(.vertical, tone.alignsTop ? OverlayRole.toastTallPadding : OverlayRole.toastPadding)
        .frame(minHeight: OverlayRole.toastMinHeight)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: OverlayRole.toastMaxWidth)
        .overlayCard()
        .accessibilityElement(children: .contain)
    }
}

extension ToastCard where Actions == EmptyView {
    /// A toast with no action (Stop: the one write with no Undo).
    init(tone: ToastCardTone = .done, title: String, lines: [String] = [], dismiss: (() -> Void)? = nil) {
        self.init(tone: tone, title: title, lines: lines, shortcut: nil, lineLimit: nil, dismiss: dismiss) { EmptyView() }
    }
}

/// The confirmation in front of the one action outside the journal (`.ov-dialog`; GLOSSARY "Stop"): a 440 card in the middle
/// of the window. The title names the target ("Stop “Fix flaky checkout test”?"); a raised block shows the target (logo,
/// name, where and how long); the consequence at 13 on a 1.55 line with its key fact at 500 (the pid); an optional 12 `ink3`
/// note; then the buttons the screen hands in at the trailing edge: Cancel (the default) and the action (red only for Stop,
/// mock S109). `ConfirmCardOverlay` draws the scrim behind it.
struct ConfirmCard<Logo: View, Buttons: View>: View {
    /// The target block's lines: the name, then "<lead> · <detail>" with the lead in `ink2` ("payments-web · running 14 min").
    struct Target: Hashable, Sendable {
        let name: String
        var lead: String?
        var detail: String?
    }

    let title: String
    var target: Target?
    let consequence: String
    /// The part of `consequence` drawn at 500 (the pid); nil for none.
    var emphasis: String?
    var note: String?
    private let logo: Logo
    private let buttons: Buttons

    init(title: String, target: Target? = nil, consequence: String, emphasis: String? = nil, note: String? = nil,
         @ViewBuilder logo: () -> Logo, @ViewBuilder buttons: () -> Buttons) {
        self.title = title
        self.target = target
        self.consequence = consequence
        self.emphasis = emphasis
        self.note = note
        self.logo = logo()
        self.buttons = buttons()
    }

    /// `consequence` split around the first `emphasis`; nil when there is none to draw.
    static func split(_ consequence: String, emphasis: String?) -> (before: String, emphasis: String, after: String)? {
        guard let emphasis, !emphasis.isEmpty, let range = consequence.range(of: emphasis) else { return nil }
        return (String(consequence[..<range.lowerBound]), emphasis, String(consequence[range.upperBound...]))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .typeRole(.panelFigure)
                .foregroundStyle(ColorRole.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let target {
                HStack(spacing: OverlayRole.targetGap) {
                    logo
                    VStack(alignment: .leading, spacing: OverlayRole.targetLineGap) {
                        Text(target.name)
                            .typeRole(.bodyMedium)
                            .foregroundStyle(ColorRole.ink)
                            .lineLimit(1)
                        targetLine(target)
                            .lineLimit(1)
                    }
                }
                .padding(.vertical, OverlayRole.targetPaddingVertical)
                .padding(.horizontal, OverlayRole.targetPaddingHorizontal)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: RadiusRole.step10).fill(ColorRole.raisedSurface))
                .padding(.top, OverlayRole.dialogBlockTop)
            }
            consequenceText
                .typeRole(.panelProse)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, OverlayRole.dialogBlockTop)
            if let note {
                Text(note)
                    .typeRole(.quiet)
                    .foregroundStyle(ColorRole.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, OverlayRole.dialogNoteTop)
            }
            HStack(spacing: OverlayRole.dialogButtonGap) {
                Spacer(minLength: 0)
                buttons
            }
            .padding(.top, OverlayRole.dialogButtonsTop)
        }
        .padding(OverlayRole.dialogPadding)
        .frame(width: OverlayRole.dialogWidth)
        .overlayCard(fill: ColorRole.groupSurface)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel(title)
    }

    private func targetLine(_ target: Target) -> Text {
        let lead = target.lead.map { Text($0).typeRole(.quiet).foregroundStyle(ColorRole.ink2) }
        let detail = target.detail.map { Text($0).typeRole(.quiet).foregroundStyle(ColorRole.ink3) }
        switch (lead, detail) {
        case let (lead?, detail?): return lead + Text(" · ").typeRole(.quiet).foregroundStyle(ColorRole.ink3) + detail
        case let (lead?, nil): return lead
        case let (nil, detail?): return detail
        case (nil, nil): return Text("")
        }
    }

    private var consequenceText: Text {
        guard let parts = Self.split(consequence, emphasis: emphasis) else {
            return Text(consequence).typeRole(.panelProse).foregroundStyle(ColorRole.ink2)
        }
        return Text(parts.before).typeRole(.panelProse).foregroundStyle(ColorRole.ink2)
            + Text(parts.emphasis).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
            + Text(parts.after).typeRole(.panelProse).foregroundStyle(ColorRole.ink2)
    }
}

extension ConfirmCard where Logo == EmptyView {
    init(title: String, target: Target? = nil, consequence: String, emphasis: String? = nil, note: String? = nil,
         @ViewBuilder buttons: () -> Buttons) {
        self.init(title: title, target: target, consequence: consequence, emphasis: emphasis, note: note, logo: { EmptyView() },
                  buttons: buttons)
    }
}

/// The scrim behind a confirmation (`.ov-scrim`: the whole window dims, as the compact sheet's scrim does) and the card in
/// its middle. Esc and a click on the scrim cancel (an overlay closes on an outside click, never confirms), except while the
/// confirmed write runs (`isWorking`), when nothing closes it.
struct ConfirmCardOverlay<Card: View>: View {
    var isWorking = false
    let cancel: () -> Void
    private let card: Card

    init(isWorking: Bool = false, cancel: @escaping () -> Void, @ViewBuilder card: () -> Card) {
        self.isWorking = isWorking
        self.cancel = cancel
        self.card = card()
    }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(ColorRole.sheetScrimFill)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { if !isWorking { cancel() } }
                .accessibilityHidden(true)
            card
        }
        .onExitCommand { if !isWorking { cancel() } }
    }
}

/// The menu card of a dropdown and a context menu (`.ov-menu`): `raisedSurface`, `controlBorder` edge, radius 14, padding
/// 6, the overlay shadow, 248 wide (`OverlayRole.contextMenuMinWidth` for a context menu; the mock's `min-width`, which its
/// rows fit, so every row's highlight spans the card). Its content is `MenuCardRow`, `MenuCardSeparator` and
/// `MenuCardCaption`.
struct MenuCard<Content: View>: View {
    var width = OverlayRole.menuMinWidth
    private let content: Content

    init(width: CGFloat = OverlayRole.menuMinWidth, @ViewBuilder content: () -> Content) {
        self.width = width
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(OverlayRole.menuPadding)
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)
            .overlayCard()
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
    }
}

/// What a menu row shows at its trailing edge (`.ov-mi .tv`): nothing, the check of the picked entry, a count ("13 skills")
/// or the keyboard shortcut ("⇧⌘T").
enum MenuCardTrailing: Hashable, Sendable {
    case none
    case check
    case count(String)
    case shortcut(String)
    /// A quiet word that is not a figure ("Not supported").
    case note(String)
}

/// The leading glyph of a menu row: a Lucide icon at 16 or nothing.
struct MenuCardIcon: View {
    let icon: FrameIcon?

    var body: some View {
        if let icon { FrameGlyph(icon, side: SizeRole.icon16) }
    }
}

/// One menu row (`.ov-mi`): 32 high, 8 beside, radius 8, parts 12 apart: the leading glyph or agent tile (`ink2`), the label
/// at 13 (500 when it is the picked entry), the trailing value at 12 `ink3` (the picked entry's check in `ink`). Highlighted
/// (hover or keyboard) = `controlBorder` fill; destructive = `stateCritical` label and glyph (Stop…); disabled = the disabled
/// opacity and no click.
struct MenuCardRow<Leading: View>: View {
    let label: String
    var trailing: MenuCardTrailing = .none
    var isPicked = false
    /// Draws the highlight without a pointer over it (the keyboard's current row, a specimen).
    var isHighlighted = false
    var isDestructive = false
    var isEnabled = true
    /// The menu owns the one highlight (pointer and arrow keys move it together, `MenuPanel`): the row reports the pointer
    /// and draws only `isHighlighted`. Nil: the row draws its own hover.
    var onHover: ((Bool) -> Void)?
    let action: () -> Void
    private let leading: Leading

    @State private var hovered = false

    init(_ label: String, trailing: MenuCardTrailing = .none, isPicked: Bool = false, isHighlighted: Bool = false,
         isDestructive: Bool = false, isEnabled: Bool = true, onHover: ((Bool) -> Void)? = nil, action: @escaping () -> Void,
         @ViewBuilder leading: () -> Leading) {
        self.label = label
        self.trailing = trailing
        self.isPicked = isPicked
        self.isHighlighted = isHighlighted
        self.isDestructive = isDestructive
        self.isEnabled = isEnabled
        self.onHover = onHover
        self.action = action
        self.leading = leading()
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: OverlayRole.menuRowGap) {
                leading
                    .foregroundStyle(isDestructive ? ColorRole.stateCritical : ColorRole.ink2)
                Text(label)
                    .typeRole(isPicked ? .bodyMedium : .bodyText)
                    .foregroundStyle(isDestructive ? ColorRole.stateCritical : ColorRole.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                trailingView
            }
            .padding(.horizontal, OverlayRole.menuRowInset)
            .frame(height: OverlayRole.menuRowHeight)
            .background(
                RoundedRectangle(cornerRadius: RadiusRole.step8)
                    .fill(isEnabled && ((onHover == nil && hovered) || isHighlighted) ? ColorRole.controlBorder : .clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: RadiusRole.step8))
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .onHover { inside in
            if let onHover { onHover(inside) } else { hovered = inside }
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : OpacityRole.disabled)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    @ViewBuilder private var trailingView: some View {
        switch trailing {
        case .none:
            EmptyView()
        case .check:
            FrameGlyph(.check, side: SizeRole.icon14, ink: ColorRole.ink, label: "Picked")
        case .count(let text):
            FigureText(text, role: .quiet).foregroundStyle(ColorRole.ink3)
        case .shortcut(let keys), .note(let keys):
            Text(keys).typeRole(.quiet).foregroundStyle(ColorRole.ink3).lineLimit(1).fixedSize()
        }
    }
}

extension MenuCardRow where Leading == MenuCardIcon {
    init(_ label: String, icon: FrameIcon? = nil, trailing: MenuCardTrailing = .none, isPicked: Bool = false,
         isHighlighted: Bool = false, isDestructive: Bool = false, isEnabled: Bool = true, onHover: ((Bool) -> Void)? = nil,
         action: @escaping () -> Void) {
        self.init(label, trailing: trailing, isPicked: isPicked, isHighlighted: isHighlighted, isDestructive: isDestructive,
                  isEnabled: isEnabled, onHover: onHover, action: action) { MenuCardIcon(icon: icon) }
    }
}

/// A menu separator (`.ov-sep`): 1 pt `controlBorder`, 6 above and below, running to the card's edges.
struct MenuCardSeparator: View {
    var body: some View {
        Rectangle()
            .fill(ColorRole.controlBorder)
            .frame(height: StrokeRole.hairline)
            .padding(.vertical, OverlayRole.menuSeparatorMargin)
            .padding(.horizontal, -OverlayRole.menuPadding)
            .accessibilityHidden(true)
    }
}

/// A caption over a group of menu rows (`.ov-cap`, "Tracked, not pinned"): 24 high, 12 `ink3`.
struct MenuCardCaption: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .typeRole(.quiet)
            .foregroundStyle(ColorRole.ink3)
            .padding(.horizontal, OverlayRole.menuRowInset)
            .frame(height: OverlayRole.menuCaptionHeight, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}
