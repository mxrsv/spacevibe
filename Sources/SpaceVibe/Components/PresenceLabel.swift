import SwiftUI

/// Whether a thing is on this Mac (the Agents page's On this Mac cell, MC-R4; the mock's `.found`): a small dot, green when it is
/// there and the faint ink when it is not, then the word. The word carries the state, so the colour never does it alone.
struct PresenceLabel: View {
    let text: String
    let isPresent: Bool

    var body: some View {
        HStack(spacing: SpaceRole.step8) {
            Circle()
                .fill(isPresent ? ColorRole.stateOk : ColorRole.faint)
                .frame(width: BlockRole.presenceDot, height: BlockRole.presenceDot)
                .accessibilityHidden(true)
            Text(text)
                .typeRole(.bodyText)
                .foregroundStyle(isPresent ? ColorRole.ink : ColorRole.ink3)
                .lineLimit(1)
        }
    }
}
