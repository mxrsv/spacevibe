import SwiftUI

extension MaterialLook {
    /// The owner's pick (`preferred`, Settings › General, PT5), but Glass only where the system material exists (macOS 26)
    /// and Reduce Transparency is off; Solid otherwise (DS-R8, RB-T0 (d)). Pure, so the rule is tested without either OS.
    static func decide(preferred: MaterialLook = .glass, glassAvailable: Bool, reduceTransparency: Bool) -> MaterialLook {
        preferred == .glass && glassAvailable && !reduceTransparency ? .glass : .solid
    }

    /// Whether this Mac draws the Glass material (macOS 26). The other `#available` of the frame's look.
    static var glassAvailable: Bool {
        if #available(macOS 26, *) { return true }
        return false
    }
}

extension View {
    /// The frame's one platform decision (plan AR8): which material the window uses, put into `\.frameMaterial` for every
    /// view below. Applied once at each window root of the redesign (the main window, the Journal window). It follows the
    /// stored look (`AppearanceStore.look`, PT5) when one is in the environment. `forced` pins a look for a screenshot; Glass
    /// can only be forced where the system draws it.
    func frameLookRoot(forced: MaterialLook? = nil) -> some View {
        modifier(FrameLookRoot(forced: forced))
    }
}

private struct FrameLookRoot: ViewModifier {
    let forced: MaterialLook?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(AppearanceStore.self) private var appearance: AppearanceStore?

    func body(content: Content) -> some View {
        content.environment(\.frameMaterial, material)
    }

    /// The only `#available` the frame has for its look.
    private var material: FrameMaterial {
        if #available(macOS 26, *) {
            let look = forced ?? MaterialLook.decide(preferred: appearance?.look ?? .glass, glassAvailable: true,
                                                     reduceTransparency: reduceTransparency)
            return look == .glass ? .glass(SystemGlassPainter()) : .solid
        }
        return .solid
    }
}
