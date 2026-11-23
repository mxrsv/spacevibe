import SwiftUI

/// Arrow-key selection inside a list block (RD39, D11; RD-R16): ↑ and k move to the previous row, ↓ and j to the next,
/// clamped at the ends (no wrap, as the mock's `onKey`). Moving the selection never opens the overlay inspector and never
/// starts work (FE-I2); Return or ⌘I opens the inspector, and that stays with the frame. Pure, so `FrameBlocksTests` drives it.
enum ListSelection {
    enum Move: Hashable, Sendable {
        case previous, next

        /// The move a key stands for: the arrows and the vi letters j and k, nothing else.
        init?(key: KeyEquivalent) {
            switch key {
            case .upArrow, KeyEquivalent("k"): self = .previous
            case .downArrow, KeyEquivalent("j"): self = .next
            default: return nil
            }
        }
    }

    /// The row selected after `move` from `current` among `ids` (the rows shown, in order). Nothing selected, or a selection
    /// no longer shown, starts at the first row; an empty list selects nothing.
    static func moved(_ move: Move, from current: String?, in ids: [String]) -> String? {
        guard !ids.isEmpty else { return nil }
        guard let current, let index = ids.firstIndex(of: current) else { return ids[0] }
        let next = move == .next ? min(ids.count - 1, index + 1) : max(0, index - 1)
        return ids[next]
    }
}

extension View {
    /// Makes a list block take ↑↓ and j/k while it has the keyboard focus. `selection` is the page's selected row id;
    /// `keyboardRow` is the row that shows the focus bar, set when a key moved the selection and cleared by the pointer (the
    /// mock's `kbdId`), so a click never leaves a stray bar.
    ///
    /// The list is the one view the keys are read on, so the frame hands it the focus instead of holding it on a wrapper
    /// around the page: `focusRequest` changing gives the list the keyboard (a page just opened, a dialog or the overlay
    /// inspector just closed, Esc left the search field), and the arrows work without a click on a row first. A row the keys
    /// move to is scrolled into view, as a native table does. Each new `revealRequest` scrolls the selected row to the middle
    /// once, as soon as the list shows it (a route from outside the window names a row that may be far down the list, on a
    /// page that mounts with the request already made and may list the row only after its first reading). Rows are found by
    /// their id, the one their `ForEach` gives them.
    func listKeyboardSelection(ids: [String], selection: Binding<String?>, keyboardRow: Binding<String?>, focusRequest: Int = 0,
                               revealRequest: Int = 0) -> some View {
        modifier(ListKeyboardSelection(ids: ids, selection: selection, keyboardRow: keyboardRow, focusRequest: focusRequest,
                                       revealRequest: revealRequest))
    }
}

private struct ListKeyboardSelection: ViewModifier {
    let ids: [String]
    @Binding var selection: String?
    @Binding var keyboardRow: String?
    let focusRequest: Int
    let revealRequest: Int
    @FocusState private var focused: Bool
    /// The request already answered: nil until the first one is.
    @State private var revealed: Int?

    func body(content: Content) -> some View {
        ScrollViewReader { scroll in
            content
                .focusable()
                .focused($focused)
                .focusEffectDisabled()
                .onKeyPress(keys: [.upArrow, .downArrow, KeyEquivalent("j"), KeyEquivalent("k")]) { press in
                    guard press.modifiers.isDisjoint(with: [.command, .control, .option]), let move = ListSelection.Move(key: press.key),
                          let next = ListSelection.moved(move, from: selection, in: ids) else { return .ignored }
                    selection = next
                    keyboardRow = next
                    return .handled
                }
                .onChange(of: focused) { _, now in if !now { keyboardRow = nil } }
                .onChange(of: focusRequest) { focused = true }
                // No anchor: the least scroll that shows the whole row, and none when it already shows.
                .onChange(of: keyboardRow) { _, row in if let row { scroll.scrollTo(row) } }
                .onChange(of: ListReveal(request: revealRequest, row: selection.flatMap { ids.contains($0) ? $0 : nil }), initial: true) { _, reveal in
                    guard let row = reveal.row, ListReveal.isDue(request: reveal.request, answered: revealed) else { return }
                    revealed = reveal.request
                    scroll.scrollTo(row, anchor: .center)
                }
        }
    }
}

/// What the reveal watches: the request and the selected row while the list shows it. Pure, so the tests read the rule.
struct ListReveal: Equatable {
    let request: Int
    let row: String?

    /// A request is answered once: again only when a newer one comes.
    static func isDue(request: Int, answered: Int?) -> Bool { answered != request }
}
