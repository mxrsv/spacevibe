import SwiftUI

/// Button labels are Title Case on every button (mock D50, the `tc()` helper in the mock's `build.mjs`): each word's first
/// letter is raised, except the short words (to, in, of, a, the, and…) after the first word. A word that holds a digit, a dot
/// or a capital ("SKILL.md", "CLI", "macOS") or does not start with a lower-case letter is kept; "id" becomes "ID".
enum TitleCase {
    static let smallWords: Set<String> = ["to", "in", "of", "a", "an", "the", "and", "or", "for", "from", "by", "on", "at", "as", "with"]

    static func apply(_ label: String) -> String {
        label.split(separator: " ", omittingEmptySubsequences: false).enumerated().map { index, part in
            let word = String(part)
            if word == "id" { return "ID" }
            guard let first = word.first, first.isLowercase, first.isLetter else { return word }
            if word.contains(where: { $0.isNumber || $0 == "." || $0.isUppercase }) { return word }
            if index > 0 && smallWords.contains(word) { return word }
            return first.uppercased() + word.dropFirst()
        }.joined(separator: " ")
    }
}

/// The interaction state a control draws. `rest` follows the pointer and the press; a specimen forces `hover` or `pressed`.
/// Keyboard focus looks like hover (mock D44, S76: no focus ring).
enum ControlFace: CaseIterable, Sendable {
    case rest, hover, pressed
}

/// Which button: the 40 pt header button (`.btn`), the 32 pt small text button (`.btn.sm`) or the 32 x 32 icon button
/// (`.btn.sm.icon`).
enum CommandButtonSize: CaseIterable, Sendable {
    case header, small, icon

    var height: CGFloat { self == .header ? SizeRole.listRow : SizeRole.smallButtonHeight }
    /// Padding beside the label (none on the icon button, which is square).
    var sidePadding: CGFloat {
        switch self {
        case .header: SpaceRole.step16
        case .small: SpaceRole.step12
        case .icon: 0
        }
    }
    var corner: CGFloat { self == .header ? RadiusRole.step10 : RadiusRole.step8 }
    var gap: CGFloat { self == .header ? ChromeRole.headerButtonGap : ChromeRole.smallButtonGap }
    var minWidth: CGFloat? {
        switch self {
        case .header: ChromeRole.headerButtonMinWidth
        case .small: nil
        case .icon: SizeRole.smallButtonHeight
        }
    }
    var label: TypeRole { self == .header ? .buttonLabel : .bodyMedium }
}

/// The button's tone: neutral, the one filled primary of a surface (`.primary`), or Stop's red tint (S109).
enum CommandButtonTone: CaseIterable, Sendable {
    case secondary, primary, stop
}

/// One button's colours in one state: fill, border, label and icon.
struct CommandButtonColors: Equatable {
    let fill: ColorRoleValue
    let border: ColorRoleValue
    let label: ColorRoleValue
    let icon: ColorRoleValue

    /// The mock's state rules (D44, S87, S109): secondary hover = raised fill and hover line, pressed = press fill; primary
    /// hover and pressed are darker violets; Stop steps its red tint. Disabled is the rest colours at `OpacityRole.disabled`.
    static func of(_ tone: CommandButtonTone, _ face: ControlFace) -> CommandButtonColors {
        typealias V = ColorRoleValues
        switch (tone, face) {
        case (.secondary, .rest): return .init(fill: V.groupSurface, border: V.controlBorder, label: V.ink, icon: V.ink2)
        case (.secondary, .hover): return .init(fill: V.raisedSurface, border: V.hoverBorder, label: V.ink, icon: V.ink2)
        case (.secondary, .pressed): return .init(fill: V.pressedFill, border: V.hoverBorder, label: V.ink, icon: V.ink2)
        case (.primary, .rest): return .init(fill: V.primaryAction, border: V.primaryAction, label: V.onPrimaryAction, icon: V.onPrimaryAction)
        case (.primary, .hover):
            return .init(fill: V.primaryActionHover, border: V.primaryActionHover, label: V.onPrimaryAction, icon: V.onPrimaryAction)
        case (.primary, .pressed):
            return .init(fill: V.primaryActionPressed, border: V.primaryActionPressed, label: V.onPrimaryAction, icon: V.onPrimaryAction)
        case (.stop, .rest): return .init(fill: V.criticalBadgeFill, border: V.criticalBadgeFill, label: V.stateCritical, icon: V.stateCritical)
        case (.stop, .hover): return .init(fill: V.stopHoverFill, border: V.stopActiveBorder, label: V.stateCritical, icon: V.stateCritical)
        case (.stop, .pressed): return .init(fill: V.stopPressedFill, border: V.stopActiveBorder, label: V.stateCritical, icon: V.stateCritical)
        }
    }
}

/// The one button style of the dark frame: every size and tone, hover, pressed, disabled (`.disabled(true)` dims it to
/// `OpacityRole.disabled` and drops the pointer) and loading (a spinner before the label, no clicks). `face` forces a
/// state for a specimen.
struct CommandButtonStyle: ButtonStyle {
    var size: CommandButtonSize = .small
    var tone: CommandButtonTone = .secondary
    var isLoading = false
    var face: ControlFace = .rest

    func makeBody(configuration: Configuration) -> some View {
        CommandButtonBody(configuration: configuration, style: self)
            .pointerCursor()
    }
}

private struct CommandButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let style: CommandButtonStyle
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    private var face: ControlFace {
        if style.face != .rest { return style.face }
        guard isEnabled, !style.isLoading else { return .rest }
        if configuration.isPressed { return .pressed }
        return hovering ? .hover : .rest
    }

    var body: some View {
        let colors = CommandButtonColors.of(style.tone, face)
        let size = style.size
        let shape = RoundedRectangle(cornerRadius: size.corner, style: .continuous)
        HStack(spacing: size.gap) {
            if style.isLoading { ButtonSpinner().foregroundStyle(colors.label.color) }
            configuration.label
        }
        .typeRole(size.label)
        .foregroundStyle(colors.label.color)
        .environment(\.commandButtonIconInk, colors.icon.color)
        .lineLimit(1)
        .padding(.horizontal, size.sidePadding)
        .frame(minWidth: size.minWidth)
        .frame(height: size.height)
        .background(shape.fill(colors.fill.color))
        .overlay(shape.strokeBorder(colors.border.color, lineWidth: StrokeRole.hairline))
        .contentShape(shape)
        .opacity(isEnabled ? 1 : OpacityRole.disabled)
        .allowsHitTesting(!style.isLoading)
        .onHover { hovering = $0 }
    }
}

private struct CommandButtonIconInkKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

extension EnvironmentValues {
    /// The icon colour inside a `CommandButtonStyle` label (`--text-2` on a neutral button, white on the primary).
    var commandButtonIconInk: Color? {
        get { self[CommandButtonIconInkKey.self] }
        set { self[CommandButtonIconInkKey.self] = newValue }
    }
}

/// A button's leading icon or trailing caret in the style's icon colour.
private struct CommandButtonGlyph: View {
    let icon: FrameIcon
    let side: CGFloat
    @Environment(\.commandButtonIconInk) private var ink

    var body: some View { FrameGlyph(icon, side: side, ink: ink) }
}

/// A button of the dark frame: an optional leading icon, a Title Case label and an optional caret (`sbtn(…, caret)`), or
/// an icon alone (`size: .icon`, whose `title` is the accessible name and the help text).
struct CommandButton: View {
    let title: String
    var icon: FrameIcon?
    var showsCaret = false
    var size: CommandButtonSize = .small
    var tone: CommandButtonTone = .secondary
    var isLoading = false
    var face: ControlFace = .rest
    let action: () -> Void

    init(_ title: String, icon: FrameIcon? = nil, showsCaret: Bool = false, size: CommandButtonSize = .small,
         tone: CommandButtonTone = .secondary, isLoading: Bool = false, face: ControlFace = .rest, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.showsCaret = showsCaret
        self.size = size
        self.tone = tone
        self.isLoading = isLoading
        self.face = face
        self.action = action
    }

    var body: some View {
        let label = TitleCase.apply(title)
        Button(action: action) {
            if size == .icon, let icon {
                if !isLoading { CommandButtonGlyph(icon: icon, side: ChromeRole.buttonIcon) }
            } else {
                HStack(spacing: size.gap) {
                    if let icon, !isLoading { CommandButtonGlyph(icon: icon, side: ChromeRole.buttonIcon) }
                    Text(label)
                    if showsCaret { CommandButtonGlyph(icon: .caretDown, side: ChromeRole.buttonCaret) }
                }
            }
        }
        .buttonStyle(CommandButtonStyle(size: size, tone: tone, isLoading: isLoading, face: face))
        .help(size == .icon ? label : "")
        .accessibilityLabel(label)
    }
}

/// The loading spinner (`.btn .spin`): a 14 pt ring with its right quarter open, in the label colour at 80%, one turn every
/// 0.9 s. A headless shot draws it at rest, and so does Reduce Motion.
struct ButtonSpinner: View {
    @Environment(\.isShotRendering) private var isShot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if isShot || reduceMotion {
            ring(.zero)
        } else {
            TimelineView(.animation) { context in
                let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: ChromeRole.spinnerTurn)
                ring(.degrees(turn / ChromeRole.spinnerTurn * 360))
            }
        }
    }

    private func ring(_ angle: Angle) -> some View {
        Circle()
            .trim(from: 0, to: ChromeRole.spinnerArc)
            .stroke(style: StrokeStyle(lineWidth: ChromeRole.spinnerStroke, lineCap: .butt))
            .rotationEffect(ChromeRole.spinnerRestAngle + angle)
            .frame(width: ChromeRole.spinnerSide, height: ChromeRole.spinnerSide)
            .opacity(ChromeRole.spinnerOpacity)
            .accessibilityLabel("Loading")
    }
}

/// The Add (`.mini-add`): 24 high, a dashed edge, a 12 pt plus and a 12/500 label. Violet when the agent is worth adding,
/// grey (`plain`, S21) otherwise. Hover lays the row hover fill under it.
struct MiniAddButton: View {
    var title = "Add"
    var plain = false
    var face: ControlFace = .rest
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: ChromeRole.addGap) {
                FrameGlyph(.plus, side: ChromeRole.addIcon)
                Text(TitleCase.apply(title))
            }
        }
        .buttonStyle(MiniAddButtonStyle(plain: plain, face: face))
    }
}

struct MiniAddButtonStyle: ButtonStyle {
    var plain = false
    var face: ControlFace = .rest

    /// The dashed edge and the label colour (`--accent-hi` on `#6A58C9`, or `--text-2` on `#6B686A`).
    static func colors(plain: Bool) -> (edge: ColorRoleValue, ink: ColorRoleValue) {
        plain ? (ColorRoleValues.plainAddDash, ColorRoleValues.ink2) : (ColorRoleValues.addDash, ColorRoleValues.suggestInk)
    }

    func makeBody(configuration: Configuration) -> some View {
        MiniAddBody(configuration: configuration, style: self)
            .pointerCursor()
    }
}

private struct MiniAddBody: View {
    let configuration: ButtonStyleConfiguration
    let style: MiniAddButtonStyle
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    var body: some View {
        let colors = MiniAddButtonStyle.colors(plain: style.plain)
        let shape = RoundedRectangle(cornerRadius: RadiusRole.step6, style: .continuous)
        let lit = style.face != .rest || (isEnabled && (hovering || configuration.isPressed))
        configuration.label
            .typeRole(.quietMedium)
            .foregroundStyle(colors.ink.color)
            .lineLimit(1)
            .padding(.leading, ChromeRole.addLeadingPadding)
            .padding(.trailing, ChromeRole.addTrailingPadding)
            .frame(height: SizeRole.badgeHeight)
            .background(shape.fill(lit ? ColorRole.hoverFill : .clear))
            .overlay(shape.strokeBorder(colors.edge.color, style: StrokeStyle(lineWidth: StrokeRole.hairline, dash: ChromeRole.addDash)))
            .contentShape(shape)
            .opacity(isEnabled ? 1 : OpacityRole.disabled)
            .fixedSize()
            .onHover { hovering = $0 }
    }
}
