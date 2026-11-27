import SwiftUI

/// A filter pill (SP-R1; the mock's `.pill`): a 32 pt capsule with a 1 pt `hairline` edge and the label "Name · count" in
/// `ink2`. The chosen pill is filled with the raised surface, has no edge and reads `ink` at 500; the others show the hover
/// fill under the pointer. A row of pills is a single choice, so each reads to VoiceOver as a button that says whether it is
/// selected. Keyboard focus is the RD29 bar, never a ring; the pointer is the pointing hand and the whole pill is the hit area.
/// Each pill reserves the width of its 500 label, so choosing one moves nothing.
struct FramePill: View {
    let title: String
    /// The count after the title ("All · 14"); nil while it is being counted.
    var count: String?
    let isChosen: Bool
    let choose: () -> Void

    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.specimenInteraction) private var specimen
    @State private var hovering = false

    var body: some View {
        let hovered = isEnabled && (hovering || specimen.contains(.hover))
        let shape = CornerRoleShape(.capsule)
        Button(action: choose) {
            label
                .lineLimit(1)
                .foregroundStyle(isChosen ? ColorRole.ink : ColorRole.ink2)
                .padding(.horizontal, SpaceRole.step12)
                .frame(height: SizeRole.controlRegular)
                .background(isChosen ? ColorRole.raisedSurface : hovered ? ColorRole.hoverFill : .clear, in: shape)
                .overlay { if !isChosen { shape.strokeBorder(ColorRole.hairline, lineWidth: StrokeRole.hairline) } }
                .contentShape(shape)
                .focusBar(FocusBarRule.isShown(ownFocus: focused, specimen: specimen.contains(.focus)), edge: .capsule)
        }
        .buttonStyle(.plain)
        .focused($focused)
        .focusEffectDisabled()
        .pointerCursor()
        .onHover { hovering = $0 }
        .accessibilityLabel(Self.spoken(title: title, count: count))
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }

    /// The label with the 500 width reserved, so the chosen pill's heavier text pushes nothing.
    private var label: some View {
        Text(Self.text(title: title, count: count)).typeRole(.bodyMedium).hidden()
            .overlay { Text(Self.text(title: title, count: count)).typeRole(isChosen ? .bodyMedium : .bodyText) }
    }

    /// "All · 14", or the title alone while the count is pending.
    static func text(title: String, count: String?) -> String {
        count.map { "\(title) \u{00B7} \($0)" } ?? title
    }

    /// "All, 14".
    static func spoken(title: String, count: String?) -> String {
        count.map { "\(title), \($0)" } ?? title
    }
}
