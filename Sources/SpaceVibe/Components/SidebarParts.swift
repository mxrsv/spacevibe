import SwiftUI

// The dark frame's sidebar parts (mock `system.md` section 2, `base.css` `.side` … `.ws`, section 6 for the icon rail). Each
// part takes `rail: true` for the 76 pt icon rail of a window under `FrameRole.compactBelowWidth` (S92): labels, counts,
// the brand name, the search text and the workspace card hidden, group labels drawn as hairlines.

/// The row the window's traffic lights sit in (`.lights`, 40 high). The real window draws its own buttons there, so the
/// app leaves it empty; a specimen sets `drawsLights` to draw the mock's three dots.
struct SidebarTrafficLightRow: View {
    var drawsLights = false

    private static let lights = [ColorRole.trafficLightClose, ColorRole.trafficLightMinimize, ColorRole.trafficLightZoom]

    var body: some View {
        HStack(spacing: ChromeRole.trafficLightGap) {
            if drawsLights {
                ForEach(Self.lights.indices, id: \.self) { index in
                    Circle().fill(Self.lights[index]).frame(width: ChromeRole.trafficLightDot, height: ChromeRole.trafficLightDot)
                }
            }
        }
        .padding(.top, ChromeRole.trafficLightTop)
        .padding(.leading, ChromeRole.trafficLightLeading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: ChromeRole.trafficLightRowHeight)
        .accessibilityHidden(true)
    }
}

/// The brand logo (`.logo`): the app mark in white on the 28 pt violet gradient tile with an 8 radius.
struct BrandLogoTile: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ChromeRole.brandLogoCorner, style: .continuous)
        ZStack {
            shape.fill(LinearGradient(colors: [ColorRole.brandGradientStart, ColorRole.brandGradientEnd],
                                      startPoint: ChromeRole.brandGradientStart, endPoint: ChromeRole.brandGradientEnd))
            ZStack {
                ForEach(MarkPart.allCases, id: \.self) { part in
                    MarkShape(part: part, scale: MarkShape.glyphScale).fill(ColorRole.onPrimaryAction)
                }
            }
            .frame(width: ChromeRole.brandGlyph, height: ChromeRole.brandGlyph)
        }
        .frame(width: ChromeRole.brandLogoSide, height: ChromeRole.brandLogoSide)
        .accessibilityHidden(true)
    }
}

/// The brand row (`.brand`): logo, the product name 15/500 and the panel toggle at the right. On the rail only the logo,
/// centred; `railExpands` (the owner collapsed the sidebar, not a narrow window) makes that logo the button that brings the
/// sidebar back, as the rail draws no toggle.
struct SidebarBrandRow: View {
    var rail = false
    var railExpands = false
    var onToggleSidebar: () -> Void = {}

    var body: some View {
        HStack(spacing: ChromeRole.brandRowGap) {
            if rail && railExpands {
                Button(action: onToggleSidebar) { BrandLogoTile().contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .pointerCursor()
                    .help("Show Sidebar")
                    .accessibilityLabel("Show Sidebar")
            } else {
                BrandLogoTile()
            }
            if !rail {
                Text(SpaceVibeMark.productName)
                    .typeRole(.leadText)
                    .foregroundStyle(ColorRole.ink)
                Spacer(minLength: 0)
                Button(action: onToggleSidebar) {
                    FrameGlyph(.sidebarSimple, side: ChromeRole.brandToggleIcon, ink: ColorRole.ink3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointerCursor()
                .help("Hide Sidebar")
                .accessibilityLabel("Hide Sidebar")
            }
        }
        .padding(.horizontal, rail ? 0 : ChromeRole.brandRowInset)
        .frame(maxWidth: .infinity, alignment: rail ? .center : .leading)
        .frame(height: ChromeRole.brandRowHeight)
    }
}

/// A key hint (`kbd`): the caption size in `ink3` on the raised fill, 2 by 6 inside, a 4 radius.
struct KeyHint: View {
    let keys: String

    init(_ keys: String) { self.keys = keys }

    var body: some View {
        Text(keys)
            .typeRole(.quiet)
            .foregroundStyle(ColorRole.ink3)
            .padding(.vertical, ChromeRole.keyHintVertical)
            .padding(.horizontal, ChromeRole.keyHintHorizontal)
            .background(RoundedRectangle(cornerRadius: ChromeRole.keyHintCorner, style: .continuous).fill(ColorRole.raisedSurface))
            .fixedSize()
            .accessibilityHidden(true)
    }
}

/// The sidebar search (`.side-search`): 40 high on the surface with a 1 pt line and a 10 radius, the search icon, the
/// placeholder "Search..." and the ⌘K hint; a press opens the search. On the rail the icon alone, centred.
struct SidebarSearchBox: View {
    var placeholder = "Search..."
    var shortcut = "⌘K"
    var rail = false
    var face: ControlFace = .rest
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: ChromeRole.searchGap) {
                FrameGlyph(.magnifyingGlass, side: ChromeRole.searchIcon)
                if !rail {
                    Text(placeholder).typeRole(.pageText).lineLimit(1)
                    Spacer(minLength: 0)
                    KeyHint(shortcut)
                }
            }
        }
        .buttonStyle(SidebarSearchStyle(rail: rail, face: face))
        .accessibilityLabel("Search")
        .help(rail ? "Search" : "")
    }
}

private struct SidebarSearchStyle: ButtonStyle {
    let rail: Bool
    let face: ControlFace

    func makeBody(configuration: Configuration) -> some View {
        SearchBoxBody(label: configuration.label, rail: rail, forced: face, pressed: configuration.isPressed,
                      height: ChromeRole.sidebarSearchHeight, leading: ChromeRole.sidebarSearchLeading,
                      trailing: ChromeRole.sidebarSearchTrailing)
            .pointerCursor()
    }
}

/// A search box's look, shared by the sidebar search and the header search: the surface, a 1 pt line, a 10 radius, `ink3`
/// text; hover lifts the line to the hover line. `rail` makes it a centred icon square-ish box.
struct SearchBoxBody<Label: View>: View {
    let label: Label
    var rail = false
    var forced: ControlFace = .rest
    var pressed = false
    let height: CGFloat
    let leading: CGFloat
    let trailing: CGFloat
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ChromeRole.fieldCorner, style: .continuous)
        let lit = forced != .rest || hovering || pressed
        label
            .foregroundStyle(ColorRole.ink3)
            .padding(.leading, rail ? 0 : leading)
            .padding(.trailing, rail ? 0 : trailing)
            .frame(maxWidth: .infinity, alignment: rail ? .center : .leading)
            .frame(height: height)
            .background(shape.fill(ColorRole.groupSurface))
            .overlay(shape.strokeBorder(lit ? ColorRole.hoverBorder : ColorRole.hairline, lineWidth: StrokeRole.hairline))
            .contentShape(shape)
            .onHover { hovering = $0 }
    }
}

/// What a nav item shows at its right end.
enum SidebarNavTrailing: Equatable, Sendable {
    /// Nothing (Settings).
    case none
    /// A count or a short value ("14", "780 MB", "77% left").
    case count(String)
    /// A value followed by the amber dot: a session waits for the owner ("1 waiting", Activity).
    case waiting(String)
    /// The 5 pt pending dot in place of the count while a read runs (`.pending-read`).
    case pending
}

/// A sidebar nav item (`nav a`): 36 high, a 10 radius, the 17 pt page icon in `ink3`, the label 14 in `ink2`, the value 13
/// in `ink3` at the right. Active: the raised fill, label 500 in `ink`, icon `ink`, value `ink2`. Hover: the hover fill,
/// label `ink`, icon `ink2`. On the rail only the icon, centred, with the waiting dot on it; the label is the help text.
struct SidebarNavItem: View {
    let icon: FrameIcon
    let label: String
    var trailing: SidebarNavTrailing = .none
    var isActive = false
    var rail = false
    var face: ControlFace = .rest
    let action: () -> Void

    var body: some View {
        Button(action: action) { EmptyView() }
            .buttonStyle(SidebarNavItemStyle(item: self))
            .help(label)
            .accessibilityLabel(label)
            .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    /// The label, icon and value colours of a state (pure, for the tests).
    static func inks(isActive: Bool, lit: Bool) -> (label: ColorRoleValue, icon: ColorRoleValue, value: ColorRoleValue) {
        if isActive { return (ColorRoleValues.ink, ColorRoleValues.ink, ColorRoleValues.ink2) }
        if lit { return (ColorRoleValues.ink, ColorRoleValues.ink2, ColorRoleValues.ink3) }
        return (ColorRoleValues.ink2, ColorRoleValues.ink3, ColorRoleValues.ink3)
    }

    /// The item's fill: raised when active, the hover fill when hovered or focused, none at rest.
    static func fill(isActive: Bool, lit: Bool) -> ColorRoleValue? {
        isActive ? ColorRoleValues.raisedSurface : lit ? ColorRoleValues.hoverFill : nil
    }
}

private struct SidebarNavItemStyle: ButtonStyle {
    let item: SidebarNavItem

    func makeBody(configuration: Configuration) -> some View {
        SidebarNavItemBody(item: item, pressed: configuration.isPressed)
            .pointerCursor()
    }
}

private struct SidebarNavItemBody: View {
    let item: SidebarNavItem
    let pressed: Bool
    @State private var hovering = false

    var body: some View {
        let lit = item.face != .rest || hovering || pressed
        let inks = SidebarNavItem.inks(isActive: item.isActive, lit: lit)
        let shape = RoundedRectangle(cornerRadius: ChromeRole.navItemCorner, style: .continuous)
        HStack(spacing: ChromeRole.navItemGap) {
            FrameGlyph(item.icon, side: ChromeRole.navIcon, ink: inks.icon.color)
            if !item.rail {
                Text(item.label)
                    .typeRole(item.isActive ? .buttonLabel : .pageText)
                    .foregroundStyle(inks.label.color)
                    .lineLimit(1)
                Spacer(minLength: 0)
                trailing(inks.value.color)
            }
        }
        .padding(.horizontal, item.rail ? 0 : ChromeRole.navItemInset)
        .frame(maxWidth: .infinity, alignment: item.rail ? .center : .leading)
        .frame(height: ChromeRole.navItemHeight)
        .overlay(alignment: .topTrailing) {
            if item.rail, case .waiting = item.trailing {
                stateDot.padding(.top, ChromeRole.railDotTop).padding(.trailing, ChromeRole.railDotTrailing)
            }
        }
        .background(shape.fill(SidebarNavItem.fill(isActive: item.isActive, lit: lit)?.color ?? .clear))
        .contentShape(shape)
        .onHover { hovering = $0 }
    }

    private var stateDot: some View {
        Circle().fill(ColorRole.stateAttention).frame(width: ChromeRole.stateDot, height: ChromeRole.stateDot)
    }

    @ViewBuilder
    private func trailing(_ ink: Color) -> some View {
        switch item.trailing {
        case .none:
            EmptyView()
        case .count(let value):
            FigureText(value, role: .bodyText).foregroundStyle(ink).lineLimit(1)
        case .waiting(let value):
            HStack(spacing: ChromeRole.navItemGap - ChromeRole.stateDotPull) {
                FigureText(value, role: .bodyText).foregroundStyle(ink).lineLimit(1)
                stateDot
            }
        case .pending:
            Circle()
                .fill(ColorRole.ink3)
                .frame(width: ChromeRole.pendingDot, height: ChromeRole.pendingDot)
                .opacity(ChromeRole.pendingDotOpacity)
                .accessibilityLabel("Reading")
        }
    }
}

/// A nav group label (`.nav-label`): 12 in `ink3`, padding 16 12 6. On the rail a hairline, 12 above and below, 8 in.
struct SidebarGroupLabel: View {
    let title: String
    var rail = false

    var body: some View {
        if rail {
            Rectangle()
                .fill(ColorRole.hairline)
                .frame(height: StrokeRole.hairline)
                .padding(.horizontal, ChromeRole.railRuleInset)
                .padding(.vertical, ChromeRole.railRuleVertical)
                .accessibilityHidden(true)
        } else {
            Text(title)
                .typeRole(.quiet)
                .foregroundStyle(ColorRole.ink3)
                .lineLimit(1)
                .frame(height: TypeRole.quiet.lineHeight)
                .padding(.top, ChromeRole.groupLabelTop)
                .padding(.horizontal, ChromeRole.groupLabelLeading)
                .padding(.bottom, ChromeRole.groupLabelBottom)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/// The sidebar status row (`.side-status`): 40 high under a hairline, the clock icon, "Usage · last 24 days" 13 in `ink3`
/// and the green live dot. On the rail the clock alone.
struct SidebarStatusRow: View {
    var text = "Usage · last 24 days"
    var isLive = true
    var rail = false

    var body: some View {
        HStack(spacing: ChromeRole.statusRowGap) {
            FrameGlyph(.clock, side: SizeRole.icon16)
            if !rail {
                Text(text).typeRole(.bodyText).lineLimit(1)
                Spacer(minLength: 0)
                if isLive {
                    Circle().fill(ColorRole.stateOk).frame(width: ChromeRole.stateDot, height: ChromeRole.stateDot)
                        .accessibilityLabel("Live")
                }
            }
        }
        .foregroundStyle(ColorRole.ink3)
        .padding(.horizontal, rail ? 0 : ChromeRole.statusRowInset)
        .frame(maxWidth: .infinity, alignment: rail ? .center : .leading)
        .frame(height: ChromeRole.statusRowHeight)
        .overlay(alignment: .top) { Rectangle().fill(ColorRole.hairline).frame(height: StrokeRole.hairline) }
    }
}

/// The workspace card (`.ws`): a card on the surface (1 pt line, 14 radius), padding 8 with 12 on the left, the agent strip
/// (a slot, so the card knows no agent), under it "N pinned · N tracked · N found" 12 in `ink3`, and chevrons-up-down at the
/// right. A press opens the workspace picker. Hidden on the rail and below 700 high (the caller leaves it out).
struct WorkspaceCard<Strip: View>: View {
    let summary: String
    var face: ControlFace = .rest
    let action: () -> Void
    @ViewBuilder let strip: () -> Strip

    init(pinned: Int, tracked: Int, found: Int, face: ControlFace = .rest, action: @escaping () -> Void,
         @ViewBuilder strip: @escaping () -> Strip) {
        self.summary = Self.summary(pinned: pinned, tracked: tracked, found: found)
        self.face = face
        self.action = action
        self.strip = strip
    }

    /// "5 pinned · 6 tracked · 7 found".
    static func summary(pinned: Int, tracked: Int, found: Int) -> String {
        "\(pinned) pinned · \(tracked) tracked · \(found) found"
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: ChromeRole.workspaceGap) {
                VStack(alignment: .leading, spacing: ChromeRole.workspaceLineGap) {
                    strip()
                    FigureText(summary, role: .quiet).foregroundStyle(ColorRole.ink3).lineLimit(1)
                        .frame(height: ChromeRole.workspaceSummaryLine)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                FrameGlyph(.chevronsUpDown, side: ChromeRole.workspaceChevron, ink: ColorRole.ink3)
            }
        }
        .buttonStyle(WorkspaceCardStyle(face: face))
        .accessibilityLabel("Workspace, \(summary)")
    }
}

private struct WorkspaceCardStyle: ButtonStyle {
    let face: ControlFace

    func makeBody(configuration: Configuration) -> some View {
        WorkspaceCardBody(label: configuration.label, forced: face, pressed: configuration.isPressed)
            .pointerCursor()
    }
}

private struct WorkspaceCardBody<Label: View>: View {
    let label: Label
    let forced: ControlFace
    let pressed: Bool
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ChromeRole.workspaceCorner, style: .continuous)
        let lit = forced != .rest || hovering || pressed
        label
            .padding(ChromeRole.workspacePadding + StrokeRole.hairline)
            .padding(.leading, ChromeRole.workspaceLeading - ChromeRole.workspacePadding)
            .background(shape.fill(lit ? ColorRole.raisedSurface : ColorRole.groupSurface))
            .overlay(shape.strokeBorder(lit ? ColorRole.hoverBorder : ColorRole.hairline, lineWidth: StrokeRole.hairline))
            .contentShape(shape)
            .onHover { hovering = $0 }
    }
}
