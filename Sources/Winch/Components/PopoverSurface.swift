import Foundation

// The v5 popover surface and its parts are gone (layer 4a: overlays draw `OverlayCards`); the hover timing they used stays
// for the glance widget's list.

/// When a hover popover opens and closes (the kit's `popover.show` and `hide`): the pointer on the anchor or keyboard focus
/// on it opens it after 150 ms; leaving both the anchor and the surface closes it after 100 ms, so the pointer can cross the
/// gap; Esc closes it at once and gives the focus back to the anchor without opening it again. A click toggles it. Pure,
/// so `OverlayPlacementTests` can drive it; focus anywhere inside the surface also keeps it open.
struct PopoverPresence: Equatable {
    enum Event: Equatable {
        case anchorHover(Bool)
        case surfaceHover(Bool)
        case anchorFocus(Bool)
        case surfaceFocus(Bool)
        case activate
        case escape
    }

    enum Effect: Equatable {
        /// Nothing changes.
        case none
        /// Cancel a pending change and set `isOpen` after this delay (`settle()` then reads what the inputs want).
        case settle(after: Duration)
        /// Changed now; `refocusAnchor` gives the keyboard focus back to the anchor.
        case changed(refocusAnchor: Bool)
    }

    private(set) var isOpen = false
    private var overAnchor = false
    private var overSurface = false
    private var anchorFocused = false
    private var surfaceFocused = false
    /// Set by Esc: the anchor keeps (or gets back) the focus but must not open the popover again until the focus leaves it
    /// or the pointer comes back.
    private var muted = false

    private var wanted: Bool { !muted && (overAnchor || overSurface || anchorFocused || surfaceFocused) }

    mutating func handle(_ event: Event) -> Effect {
        switch event {
        case .anchorHover(let inside):
            overAnchor = inside
            if inside { muted = false }
        case .surfaceHover(let inside): overSurface = inside
        case .surfaceFocus(let focused): surfaceFocused = focused
        case .anchorFocus(let focused):
            anchorFocused = focused
            if !focused { muted = false }
        case .activate:
            muted = false
            isOpen.toggle()
            return .changed(refocusAnchor: false)
        case .escape:
            guard isOpen else { return .none }
            isOpen = false
            overAnchor = false
            overSurface = false
            surfaceFocused = false
            muted = true
            return .changed(refocusAnchor: true)
        }
        if wanted == isOpen { return .settle(after: .zero) }
        return .settle(after: wanted ? Metrics.Popover.openDelay : Metrics.Popover.closeDelay)
    }

    /// After the delay: open while something still wants it, closed otherwise.
    mutating func settle() {
        isOpen = wanted
    }
}
