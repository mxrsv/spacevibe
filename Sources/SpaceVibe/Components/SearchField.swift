import SwiftUI

/// The list's state when the search hides every row (the mock's "not shown": "No <items> match" with Clear Search): the
/// empty state with the magnifying glass and the button that clears the field.
struct SearchNoMatchState: View {
    /// "No skills match".
    let title: String
    let text: String
    let clear: () -> Void

    var body: some View {
        PageEmptyState(icon: .magnifyingGlass, title: title, text: text) {
            Button(action: clear) { PushButtonLabel(Self.clearTitle, icon: .x, size: .small) }
                .buttonStyle(PushButtonStyle(.control, size: .small))
                .focusEffectDisabled()
        }
    }

    static let clearTitle = "Clear Search"
}
