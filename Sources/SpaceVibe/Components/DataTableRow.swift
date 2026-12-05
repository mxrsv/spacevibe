import SwiftUI

/// One row of a page-local table (the Agents page's `.tr` / `.td`, mock D10): the columns are the page's (`content`), 12
/// apart, padding 0 12. The header row is 40 high in 12 pt `ink3` with no line above; a body row is 40 high in 13 pt with a
/// 1 pt `hairline` above.
struct DataTableRow<Content: View>: View {
    enum Kind: Hashable, Sendable { case header, body }

    let kind: Kind
    let content: Content

    init(_ kind: Kind = .body, @ViewBuilder content: () -> Content) {
        self.kind = kind
        self.content = content()
    }

    var body: some View {
        HStack(spacing: SpaceRole.step12) { content }
            .typeRole(kind == .header ? .quiet : .bodyText)
            .foregroundStyle(kind == .header ? ColorRole.ink3 : ColorRole.ink)
            .lineLimit(1)
            .padding(.horizontal, SpaceRole.step12)
            .frame(height: SizeRole.listRow)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) {
                if kind == .body { Rectangle().fill(ColorRole.hairline).frame(height: StrokeRole.hairline) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(kind == .header ? .isHeader : [])
    }
}

/// The Agents table's track switch (`.sw`): a 34 x 20 capsule, a 16 pt knob 2 in. On: `primaryAction` track, white knob. Off:
/// `switchOffTrack` with the `switchKnobOff` knob (raised for contrast, mock S91). Disabled at the disabled opacity, no click.
/// `FrameSwitch` keeps the redesign's `faint` off track and its 28 pt hit cell, so this is the mock's own.
struct TrackSwitch: View {
    let label: String
    let isOn: Bool
    var isDisabled = false
    let toggle: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ label: String, isOn: Bool, isDisabled: Bool = false, toggle: @escaping () -> Void) {
        self.label = label
        self.isOn = isOn
        self.isDisabled = isDisabled
        self.toggle = toggle
    }

    var body: some View {
        Button(action: toggle) {
            Capsule()
                .fill(isOn ? ColorRole.primaryAction : ColorRole.switchOffTrack)
                .frame(width: BlockRole.switchTrackWidth, height: BlockRole.switchTrackHeight)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle()
                        .fill(isOn ? ColorRole.switchKnobOn : ColorRole.switchKnobOff)
                        .frame(width: BlockRole.switchKnob, height: BlockRole.switchKnob)
                        .padding(SpaceRole.step2)
                }
                .animation(reduceMotion ? nil : .easeOut(duration: MotionRole.switchKnobDuration), value: isOn)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .disabled(isDisabled)
        .opacity(isDisabled ? OpacityRole.disabled : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }
}
