import SwiftUI

// The surfaces of the redesign's window frame (RB-S3): the material every block reads (AR8), the window's one solid surface
// with the floating sidebar's shape cut out, the sidebar, the toolbar strip and the trailing inspector. Frame-only drawing
// lives here because a screen folder may not paint (`StyleBoundaryTests`); `Shell/AppFrame.swift` composes it.

// MARK: - Material (AR8)

/// Draws the system's Liquid Glass on a view. Only the frame root makes one, inside its single `if #available(macOS 26, *)`
/// (`Shell/FrameLook.swift`), so no other view calls `#available` for the look.
protocol FrameGlassPainter: Sendable {
    @MainActor func paint(_ content: AnyView, in corner: CornerRole, interactive: Bool, tint: Color?) -> AnyView
}

/// The macOS 26 material: `glassEffect` in the corner's shape (DS-R8).
@available(macOS 26, *)
struct SystemGlassPainter: FrameGlassPainter {
    @MainActor func paint(_ content: AnyView, in corner: CornerRole, interactive: Bool, tint: Color?) -> AnyView {
        let base: Glass = interactive ? .regular.interactive() : .regular
        return AnyView(content.glassEffect(tint.map { base.tint($0) } ?? base, in: CornerRoleShape(corner)))
    }
}

/// The window's material, decided once at the frame root (macOS 26 and Reduce Transparency off → Glass) and read by every
/// block through `\.frameMaterial` or `\.materialLook`. Glass carries the painter that draws it, so a Glass look without the
/// system material cannot be expressed.
enum FrameMaterial {
    case solid
    case glass(any FrameGlassPainter)

    var look: MaterialLook {
        switch self {
        case .solid: .solid
        case .glass: .glass
        }
    }
}

private struct FrameMaterialKey: EnvironmentKey {
    static let defaultValue = FrameMaterial.solid
}

extension EnvironmentValues {
    /// The frame's material (AR8). Default Solid: a view drawn outside the frame (a specimen, a shot) is Solid.
    var frameMaterial: FrameMaterial {
        get { self[FrameMaterialKey.self] }
        set { self[FrameMaterialKey.self] = newValue }
    }

    /// The frame's look, for a token that differs by look (`RadiusRole.controlCorner(look)` and the like).
    var materialLook: MaterialLook { frameMaterial.look }
}

/// A `CornerRole` as a shape: a continuous rounded rectangle, or a capsule (the mock's `border-radius: 999px`, round ends).
/// The one shape for a corner role: frame surfaces, buttons, overlay panels and banners all draw it.
struct CornerRoleShape: InsettableShape {
    let corner: CornerRole
    var inset: CGFloat = 0

    init(_ corner: CornerRole) { self.corner = corner }

    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: inset, dy: inset)
        switch corner {
        case .radius(let value): return RoundedRectangle(cornerRadius: max(0, value - inset), style: .continuous).path(in: box)
        case .capsule: return Capsule().path(in: box)
        }
    }

    func inset(by amount: CGFloat) -> CornerRoleShape {
        var copy = self
        copy.inset += amount
        return copy
    }
}

extension View {
    /// The look's surface in `corner`: the system glass in Glass (interactive for a control), `solid` filled in Solid.
    /// `when: false` leaves the view as it is in either look (a block whose variant is never glass), so the view's identity does
    /// not change with the variant.
    func frameGlass(in corner: CornerRole, interactive: Bool = false, solid: Color, tint: Color? = nil, when isGlass: Bool = true) -> some View {
        modifier(FrameGlassSurface(corner: corner, interactive: interactive, solid: solid, tint: tint, isGlass: isGlass))
    }
}

private struct FrameGlassSurface: ViewModifier {
    let corner: CornerRole
    let interactive: Bool
    let solid: Color
    let tint: Color?
    let isGlass: Bool
    @Environment(\.frameMaterial) private var material

    func body(content: Content) -> some View {
        switch material {
        case .glass(let painter) where isGlass: painter.paint(AnyView(content), in: corner, interactive: interactive, tint: tint)
        case .glass: content
        case .solid: content.background(solid, in: CornerRoleShape(corner))
        }
    }
}

// MARK: - Window and sidebar

/// The window's ground (`--bg`, `canvasSurface`) under everything. In Glass the sidebar's column is left out, so the sidebar
/// is the one place the desktop shows through (PT5); in Solid, and in a window without a sidebar (Settings, the Journal,
/// `sidebarWidth` 0), it is the canvas throughout.
struct FrameWindowSurface: View {
    var sidebarWidth: CGFloat = 0
    @Environment(\.materialLook) private var look

    var body: some View {
        HStack(spacing: 0) {
            if look == .glass && sidebarWidth > 0 { Color.clear.frame(width: sidebarWidth) }
            ColorRole.canvasSurface
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension View {
    /// The main window's own background: cleared in Glass, so the desktop shows through the sidebar column that
    /// `FrameWindowSurface` leaves out; the system's in Solid, which `FrameWindowSurface` covers.
    func frameWindowBackground() -> some View {
        modifier(FrameWindowBackground())
    }

    /// The sidebar column (`.side`): no fill of its own in Solid (the window's `--bg` shows), the system glass in Glass, and a
    /// 1 pt `--line` on its trailing side in both.
    func frameSidebarSurface() -> some View {
        modifier(FrameSidebarSurface())
    }
}

private struct FrameWindowBackground: ViewModifier {
    @Environment(\.materialLook) private var look

    func body(content: Content) -> some View {
        if look == .glass {
            content.containerBackground(.clear, for: .window)
        } else {
            content
        }
    }
}

private struct FrameSidebarSurface: ViewModifier {
    @Environment(\.materialLook) private var look

    func body(content: Content) -> some View {
        content
            .frame(maxHeight: .infinity, alignment: .top)
            .background {
                if look == .glass {
                    Rectangle().fill(.clear)
                        .frameGlass(in: .radius(0), solid: ColorRole.canvasSurface, tint: ColorRole.sidebarGlassTint)
                        .ignoresSafeArea()
                }
            }
            .overlay(alignment: .trailing) {
                Rectangle()
                    .fill(ColorRole.hairline)
                    .frame(width: StrokeRole.hairline)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            }
    }
}
