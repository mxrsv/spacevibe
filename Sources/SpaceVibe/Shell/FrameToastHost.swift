import SwiftUI

/// Which tone the one `ToastCenter` toast takes in the frame (AR4): a write that went through (or a plain notice), the core's
/// refusal, or a write that did part of what was asked. Pure, so the mapping is tested without a window.
enum FrameToastKind: Equatable, Sendable {
    /// An accepted write (or a plain notice): the green check and the toast's one action, Undo after a write.
    case write(action: String?)
    /// A refused write (`ToastTone.danger`): "Nothing changed" first, 3 quiet lines with Details, the one helping action.
    case refused(action: String?)
    /// A write that did part of what was asked (`ToastTone.partial`, RD65): the amber glyph, its sentence, Undo for what
    /// changed (the mock's `overlay-toast-partial`).
    case partial(action: String?)

    init(_ toast: Toast) {
        switch toast.tone {
        case .info: self = .write(action: toast.action?.title)
        case .danger: self = .refused(action: toast.action?.title)
        case .partial: self = .partial(action: toast.action?.title)
        }
    }

    /// A refusal or a partial write stays until it is dismissed (RD-R17, notshown.md "Toasts"); a write's toast times out,
    /// paused while the pointer is on it.
    var staysUntilDismissed: Bool {
        switch self {
        case .refused, .partial: true
        case .write: false
        }
    }

    /// The card's tone (`ToastCardTone`).
    var tone: ToastCardTone {
        switch self {
        case .write: .done
        case .refused: .refused
        case .partial: .partial
        }
    }

    /// Undo carries its arrow back, Reload its arrow round; any other action is its verb alone.
    static func icon(for action: String?) -> FrameIcon? {
        switch action {
        case ToastText.undoTitle: .arrowCounterClockwise
        case FrameWrites.reloadTitle: .arrowClockwise
        default: nil
        }
    }

    /// The shortcut drawn after Undo (`<kbd>⌘Z</kbd>`, GLOSSARY "Undo"); nil for any other action.
    static func shortcut(for action: String?) -> String? {
        action == ToastText.undoTitle ? "⌘Z" : nil
    }
}

/// Where the toast sits (the mock's `.ov-toast`): at the bottom centre of the list column, 20 above the window edge, never
/// over the panel's filled button or action bar (owner, 2026-12-05); a window with no list column (the Journal) centres it
/// and keeps `margin` clear of each side.
enum FrameToastPlacement: Equatable, Sendable {
    case column(leading: CGFloat, width: CGFloat)
    case centred(margin: CGFloat)
}

/// Draws the current toast as the mock's toast card (`ToastCard`, out/overlay-undo.png and overlay-toast-partial.png):
/// the tone's glyph, what happened and the quiet lines after it, the toast's action (Undo with `⌘Z`, Reload, View), Details
/// when the quiet lines need more than 3 lines, and Dismiss `×`. Mounted once at the frame root by `AppFrame` and in the
/// Journal window. Undo is in reach three ways: the toast's button, Z (`AppFrame`) and ⌘Z (`FrameCommands`), all on the
/// center's one stack (RD39). One toast at a time; a new one replaces it (RD56).
///
/// While mounted it tells the center not to announce (`ToastCenter.hostAnnounces`): the host announces each toast with the
/// action it offers, a refusal or a partial write at high priority (RD-R16), so VoiceOver hears it once.
struct FrameToastHost: View {
    var placement: FrameToastPlacement = .centred(margin: BlockRole.toastWindowMargin)
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            if let toast = toasts.current {
                placed(FrameToastBlock(toast: toast))
                    .padding(.bottom, SpaceRole.step20)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .id(toast.id)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(reduceMotion ? nil : .easeOut(duration: MotionRole.toastSlideDuration), value: toasts.current?.id)
        .allowsHitTesting(toasts.current != nil)
        .onAppear { toasts.hostAnnounces = true }
        .onDisappear { toasts.hostAnnounces = false }
    }

    @ViewBuilder
    private func placed(_ block: FrameToastBlock) -> some View {
        switch placement {
        case .column(let leading, let width):
            block
                .frame(width: max(0, width))
                .padding(.leading, leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .centred(let margin):
            block.padding(.horizontal, margin)
        }
    }
}

/// One toast as its card: the message split into what happened and the quiet lines (`ToastText.parts`), its action and
/// Details. A write's toast pauses its countdown while the pointer is on it; a refusal or a partial one holds it from the start.
private struct FrameToastBlock: View {
    let toast: Toast
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.isShotRendering) private var isShotRendering
    @State private var expanded = false
    @State private var linesWidth: CGFloat = 0

    var body: some View {
        let kind = FrameToastKind(toast)
        let parts = ToastText.parts(toast.message, refused: kind.tone == .refused)
        let action = toast.action?.title
        let detail = parts.lines.joined(separator: "\n")
        let needsDetails = expanded || ToastText.needsDetails(detail, width: linesWidth, role: .quiet)
        ToastCard(tone: kind.tone, title: parts.title, lines: parts.lines, shortcut: FrameToastKind.shortcut(for: action),
                  lineLimit: ToastText.lineLimit(expanded: expanded), dismiss: { toasts.dismiss(id: toast.id) },
                  onLinesWidth: { linesWidth = $0 }) {
            if needsDetails {
                CommandButton(expanded ? "Less" : "Details", icon: .info) { expanded.toggle() }
            }
            if let action {
                CommandButton(action, icon: FrameToastKind.icon(for: action)) { toasts.runCurrentAction() }
            }
        }
        .onHover { inside in
            guard !kind.staysUntilDismissed else { return }
            if inside { toasts.hold() } else { toasts.release() }
        }
        .onAppear {
            if kind.staysUntilDismissed { toasts.hold() }
            if !isShotRendering {
                ToastText.announce(ToastText.spoken(parts.spoken, action: action), refused: kind.staysUntilDismissed)
            }
        }
    }
}
