import SwiftUI

// The Settings window's pane tabs (RB-S3), from the reference mock's `src/style.css`; the main window's sidebar and header
// are `SidebarParts` and `PageTitleBar` (PT-R3). Every one that takes a click sets the
// pointer and shows hover, press, disabled and the 3 pt keyboard focus bar (`focusBar`, RD29) for its own focus only: each
// wrapper binds an own `@FocusState` to its `Button` and hands the value to its style (`FocusBarRule`). The button stays the
// one focusable, as every macOS button, so keyboard navigation reaches it and Space presses it.

// MARK: - Settings window

/// One pane tab of the Settings window (`style.css` `.panes b`, `role="tab"`): the icon over the name; the open pane by fill,
/// ink and weight 500, and read as selected. The row that holds them is the tab bar (`FramePaneTabBar`).
struct FramePaneTab: View {
    let title: String
    let icon: FrameIcon
    let isCurrent: Bool
    let action: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        Button(action: action) {
            VStack(spacing: SpaceRole.step2) {
                SpaceVibeIcon(frame: icon, size: .row)
                Text(title).typeRole(isCurrent ? .quietMedium : .quiet).lineLimit(1)
            }
        }
        .buttonStyle(FramePaneTabStyle(isCurrent: isCurrent, isFocused: focused))
        .focused($focused)
        .focusEffectDisabled()
        .accessibilityLabel(title)
        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
    }
}

/// The Settings window's row of pane tabs (the mock's `.panes`, `role="tablist"`): exposed to VoiceOver as a tab bar.
struct FramePaneTabBar<Tabs: View>: View {
    @ViewBuilder var tabs: Tabs

    var body: some View {
        HStack(spacing: SpaceRole.step4) { tabs }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isTabBar)
            .accessibilityLabel("Settings panes")
    }
}

private struct FramePaneTabStyle: ButtonStyle {
    let isCurrent: Bool
    let isFocused: Bool
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let corner = CornerRole.radius(RadiusRole.step10)
        configuration.label
            .foregroundStyle(isCurrent ? ColorRole.ink : ColorRole.ink2)
            .padding(.vertical, SpaceRole.step6)
            .padding(.horizontal, SpaceRole.step10)
            .frame(minWidth: FrameRole.paneTabMinWidth)
            .background(isCurrent || configuration.isPressed ? ColorRole.selectionFill : isHovered ? ColorRole.hoverFill : .clear,
                        in: CornerRoleShape(corner))
            .contentShape(CornerRoleShape(corner))
            .focusBar(FocusBarRule.isShown(ownFocus: isFocused), edge: corner)
            .onHover { isHovered = $0 }
            .pointerCursor()
    }
}
