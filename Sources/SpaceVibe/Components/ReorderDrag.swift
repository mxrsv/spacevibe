import SwiftUI

extension View {
    /// A row of a list the person reorders by dragging (the Agents page's pinned order): the row drags its `id`, and a dropped
    /// id lands in this row's place through `drop`, which answers whether it took it. Off while `isEnabled` is false (a write is
    /// running) and in a headless shot, which cannot draw a drag source (`ImageRenderer` paints its placeholder instead).
    func reorderDrag(id: String, isEnabled: Bool = true, drop: @escaping (String) -> Bool) -> some View {
        modifier(ReorderDrag(id: id, isEnabled: isEnabled, drop: drop))
    }
}

private struct ReorderDrag: ViewModifier {
    let id: String
    let isEnabled: Bool
    let drop: (String) -> Bool
    @Environment(\.isShotRendering) private var isShotRendering

    func body(content: Content) -> some View {
        if isShotRendering {
            content
        } else {
            content
                .draggable(id)
                .dropDestination(for: String.self) { ids, _ in
                    guard isEnabled, let moved = ids.first else { return false }
                    return drop(moved)
                }
        }
    }
}
