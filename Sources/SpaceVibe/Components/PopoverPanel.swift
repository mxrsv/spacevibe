import SwiftUI

/// The surface of an in-content popover (DS-R10 "popover"; the mock's `.tpop`, `.lgp`), beside v5's `PopoverSurface`: 300
/// wide unless the content asks less, padding 12, parts 10 apart, graphite with the float shadow in Solid (DS-R8). Esc closes
/// it (`close`); the caller anchors it with `anchoredOverlay(isPresented:id:placement: .popover, onOutsideTap:)` so an outside
/// click closes it too, and gives the focus back to the control that opened it.
struct PopoverPanel<Content: View>: View {
    var width: CGFloat? = BlockRole.popoverWidth
    var label: String
    let close: () -> Void
    @ViewBuilder var content: Content

    init(label: String, width: CGFloat? = BlockRole.popoverWidth, close: @escaping () -> Void,
         @ViewBuilder content: () -> Content) {
        self.label = label
        self.width = width
        self.close = close
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpaceRole.step10) { content }
            .padding(SpaceRole.step12)
            .frame(width: width, alignment: .leading)
            .fixedSize(horizontal: width == nil, vertical: true)
            .overlayPanelSurface()
            .onExitCommand(perform: close)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }
}
