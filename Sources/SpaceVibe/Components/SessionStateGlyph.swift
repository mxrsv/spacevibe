import AppKit
import QuartzCore
import SwiftUI

/// How each glance state is drawn (spec `docs/specs/2026-11-19-session-glance-widget.md`, GW-R2, GW9, GW19, GW20): a Phosphor
/// Bold glyph in the state's muted token, or for idle a small dot. `ink` is the token's value, so a test checks the token
/// itself and not a copy of it.
extension GlanceState {
    /// Nil for idle, which is a dot rather than a glyph.
    var glyph: StateGlyph? {
        switch self {
        case .working: .circleNotch
        case .waiting: .chatCircleDots
        case .done: .checkCircle
        case .unmeasurable: .circleDashed
        case .idle: nil
        }
    }

    /// Working, waiting and done have their own state colours; unmeasurable and idle are `mute` (GW9).
    var ink: ColorValue {
        switch self {
        case .working: PaletteValue.sessionWorking
        case .waiting: PaletteValue.sessionWaiting
        case .done: PaletteValue.sessionDone
        case .unmeasurable, .idle: PaletteValue.mute
        }
    }

    /// Unmeasurable and idle are faint, so they never compete with a session that needs the user.
    var inkOpacity: Double {
        switch self {
        case .working, .waiting, .done: 1
        case .unmeasurable: Metrics.Glance.unmeasurableOpacity
        case .idle: Metrics.Glance.idleOpacity
        }
    }

    /// Only the working ring moves (GW-R11).
    var rotates: Bool { self == .working }
}

/// One session's state glyph, 12 by default (the smallest icon size): the glyph in its state colour, or the idle dot. The working ring
/// turns once a second; it holds still under Reduce Motion, in a headless shot, and when `isAnimating` is false (the widget
/// is hidden or covered, GW-R11). Core Animation turns the ring (`TurningGlyph`), so a turning ring costs the app no SwiftUI
/// update per frame, and a still ring is the plain glyph. Decorative: the entry or row around it says the state in words.
struct SessionStateGlyph: View {
    let state: GlanceState
    /// False while the widget is not on screen.
    var isAnimating = true
    /// The glyph's side: 12 in the widget (unchanged since v5), 16 in the Activity page's rows (RD46, the mock's `ic(…, 16)`).
    /// The idle dot keeps its 6 at any size.
    var size: IconSize = .small

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isShotRendering) private var isShotRendering

    var body: some View {
        Group {
            if let glyph = state.glyph {
                let icon = SpaceVibeIcon(state: glyph, size: size, ink: state.ink.color).opacity(state.inkOpacity)
                if state.rotates && isAnimating && !reduceMotion && !isShotRendering {
                    TurningGlyph(glyph: icon, side: size.points)
                } else {
                    icon
                }
            } else {
                Circle()
                    .fill(state.ink.color)
                    .frame(width: Metrics.Glance.idleDot, height: Metrics.Glance.idleDot)
                    .opacity(state.inkOpacity)
            }
        }
        .frame(width: size.points, height: size.points)
        .accessibilityHidden(true)
    }

    /// The ring's turn at `date`: one full turn per `spinPeriod`, from the clock, so every ring on screen turns together.
    static func angle(at date: Date) -> Angle {
        let period = Metrics.Glance.spinPeriod
        return .degrees(date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period * 360)
    }
}

/// The working ring turning (GW-R11), run by Core Animation: the glyph is drawn once into a layer and the render server turns
/// it clockwise, one turn per `spinPeriod`. A `TimelineView` drew it 30 times a second instead, and each frame updated and laid
/// out the whole window around it (a full core on the Activity page while a session worked). The glyph is drawn again when
/// SwiftUI updates the view: the light or dark look, the screen's scale or the glyph changed.
private struct TurningGlyph<Glyph: View>: NSViewRepresentable {
    let glyph: Glyph
    let side: CGFloat

    func makeNSView(context: Context) -> TurningGlyphView { TurningGlyphView() }

    func updateNSView(_ view: TurningGlyphView, context: Context) {
        let renderer = ImageRenderer(content: glyph.frame(width: side, height: side)
            .environment(\.colorScheme, context.environment.colorScheme))
        renderer.scale = context.environment.displayScale
        view.show(renderer.cgImage, scale: renderer.scale)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: TurningGlyphView, context: Context) -> CGSize? {
        CGSize(width: side, height: side)
    }
}

/// The layer `TurningGlyph` turns. The view hosts its own layer tree (no subviews), so AppKit never resets the turning layer's
/// anchor or transform; the layer is not flipped, so a clockwise turn is a negative angle.
final class TurningGlyphView: NSView {
    static let animationKey = "turn"
    let turning = CALayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        layer = CALayer()
        wantsLayer = true
        turning.contentsGravity = .center
        layer?.addSublayer(turning)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// It draws only: clicks go to the row around it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        turning.bounds = bounds
        turning.position = CGPoint(x: bounds.midX, y: bounds.midY)
        CATransaction.commit()
    }

    /// A window again (a row scrolled back, the window reopened): the turn restarts in step with the clock.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        turning.removeAnimation(forKey: Self.animationKey)
        if window != nil { startTurning() }
    }

    func show(_ image: CGImage?, scale: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        turning.contents = image
        turning.contentsScale = scale
        CATransaction.commit()
        if turning.animation(forKey: Self.animationKey) == nil { startTurning() }
    }

    /// One turn per `spinPeriod`, repeated, starting where `SessionStateGlyph.angle(at:)` puts the ring now.
    private func startTurning() {
        let period = Metrics.Glance.spinPeriod
        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        turn.fromValue = 0
        turn.toValue = -2 * Double.pi
        turn.duration = period
        turn.repeatCount = .infinity
        turn.isRemovedOnCompletion = false
        turn.timeOffset = SessionStateGlyph.angle(at: Date()).degrees / 360 * period
        turning.add(turn, forKey: Self.animationKey)
    }
}
