import AppKit
import SwiftUI

extension View {
    /// A right click or Control-click on this view reports where it landed, top-left origin (a row's context menu,
    /// `frameRowActions`); every other click still reaches the view. Off while `isEnabled` is false (a headless shot, which
    /// draws no AppKit view).
    func onSecondaryClick(isEnabled: Bool = true, perform: @escaping (CGPoint) -> Void) -> some View {
        overlay {
            if isEnabled { SecondaryClickCatcher(onClick: perform) }
        }
    }
}

/// Takes only the secondary click (a right click, or Control with the primary button) over the view it covers and reports
/// where it landed, top-left origin; every other click passes through to the SwiftUI content beneath.
private struct SecondaryClickCatcher: NSViewRepresentable {
    let onClick: (CGPoint) -> Void

    func makeNSView(context: Context) -> CatcherView {
        let view = CatcherView()
        view.onClick = onClick
        return view
    }

    func updateNSView(_ view: CatcherView, context: Context) { view.onClick = onClick }

    final class CatcherView: NSView {
        var onClick: ((CGPoint) -> Void)?

        override var isFlipped: Bool { true }

        static func isSecondary(_ event: NSEvent?) -> Bool {
            guard let event else { return false }
            switch event.type {
            case .rightMouseDown: return true
            case .leftMouseDown: return event.modifierFlags.contains(.control)
            default: return false
            }
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            Self.isSecondary(NSApp.currentEvent) ? super.hitTest(point) : nil
        }

        override func rightMouseDown(with event: NSEvent) { report(event) }

        override func mouseDown(with event: NSEvent) {
            if Self.isSecondary(event) { report(event) } else { super.mouseDown(with: event) }
        }

        private func report(_ event: NSEvent) {
            onClick?(convert(event.locationInWindow, from: nil))
        }
    }
}
