import Foundation
import SwiftUI
import Testing
@testable import SpaceVibe

/// PT-R2 part A: the dark frame's buttons, sidebar parts and page header take their sizes from the tokens and their colours
/// from the mock's state rules (`system.md` sections 2, 3 and 6; `base.css`; `overlay-parts.mjs` for Stop).
@Suite("Dark mock parts A: buttons, sidebar, page header")
struct MockPartsATests {
    private typealias V = ColorRoleValues

    @Test("button labels are Title Case, as the mock's tc() writes them (D50)")
    func titleCase() {
        #expect(TitleCase.apply("select") == "Select")
        #expect(TitleCase.apply("add to") == "Add to")
        #expect(TitleCase.apply("open SKILL.md") == "Open SKILL.md")
        #expect(TitleCase.apply("reveal in finder") == "Reveal in Finder")
        #expect(TitleCase.apply("copy session id") == "Copy Session ID")
        #expect(TitleCase.apply("the end of the line") == "The End of the Line")
        #expect(TitleCase.apply("stop…") == "Stop…")
        #expect(TitleCase.apply("open in macOS") == "Open in macOS")
        #expect(TitleCase.apply("try again") == "Try Again")
        #expect(TitleCase.apply("") == "")
    }

    @Test("button sizes come from the scales: header 40, small and icon 32, radii 10 and 8, the header at least 98 wide")
    func buttonSizes() {
        #expect(CommandButtonSize.header.height == SizeRole.listRow)
        #expect(CommandButtonSize.header.height == 40)
        #expect(CommandButtonSize.small.height == SizeRole.smallButtonHeight)
        #expect(CommandButtonSize.icon.height == 32 && CommandButtonSize.icon.minWidth == 32)
        #expect(CommandButtonSize.header.corner == RadiusRole.step10)
        #expect(CommandButtonSize.small.corner == RadiusRole.step8 && CommandButtonSize.icon.corner == RadiusRole.step8)
        #expect(CommandButtonSize.header.sidePadding == SpaceRole.step16 && CommandButtonSize.small.sidePadding == SpaceRole.step12)
        #expect(CommandButtonSize.header.minWidth == 98 && CommandButtonSize.small.minWidth == nil)
        #expect(CommandButtonSize.header.label == .buttonLabel && CommandButtonSize.small.label == .bodyMedium)
        #expect(TypeRole.buttonLabel.size == 14 && TypeRole.buttonLabel.weight == .medium)
        #expect(CommandButtonSize.header.gap == SpaceRole.step8 && CommandButtonSize.small.gap == SpaceRole.step6)
    }

    @Test("button colours follow D44, S87 and S109 in each state")
    func buttonColours() {
        let secondary = ControlFace.allCases.map { CommandButtonColors.of(.secondary, $0) }
        #expect(secondary.map(\.fill) == [V.groupSurface, V.raisedSurface, V.pressedFill])
        #expect(secondary.map(\.border) == [V.controlBorder, V.hoverBorder, V.hoverBorder])
        #expect(secondary.allSatisfy { $0.label == V.ink && $0.icon == V.ink2 })

        let primary = ControlFace.allCases.map { CommandButtonColors.of(.primary, $0) }
        #expect(primary.map(\.fill) == [V.primaryAction, V.primaryActionHover, V.primaryActionPressed])
        #expect(primary.allSatisfy { $0.fill == $0.border && $0.label == V.onPrimaryAction && $0.icon == V.onPrimaryAction })
        #expect(V.primaryActionHover.dark.hex == 0x6A4EF3 && V.primaryActionPressed.dark.hex == 0x5A3DE0)

        let stop = ControlFace.allCases.map { CommandButtonColors.of(.stop, $0) }
        #expect(stop.map(\.fill.dark.hex) == [0x3A2124, 0x442629, 0x4C2A2E])
        #expect(stop.map(\.border.dark.hex) == [0x3A2124, 0x5A3034, 0x5A3034])
        #expect(stop.allSatisfy { $0.label == V.stateCritical && $0.label.dark.hex == 0xF5646A })
        #expect(OpacityRole.disabled == 0.55)
    }

    @Test("the Add is violet when worth adding and grey when plain (S21)")
    func addColours() {
        let worth = MiniAddButtonStyle.colors(plain: false)
        let plain = MiniAddButtonStyle.colors(plain: true)
        #expect(worth.edge.dark.hex == 0x6A58C9 && worth.ink == V.suggestInk)
        #expect(plain.edge.dark.hex == 0x6B686A && plain.ink == V.ink2)
        #expect(SizeRole.badgeHeight == 24)
    }

    @Test("a nav item: active raised with ink, hover the hover fill, rest no fill and quiet inks")
    func navItem() {
        #expect(SidebarNavItem.fill(isActive: true, lit: false) == V.raisedSurface)
        #expect(SidebarNavItem.fill(isActive: true, lit: true) == V.raisedSurface)
        #expect(SidebarNavItem.fill(isActive: false, lit: true) == V.hoverFill)
        #expect(SidebarNavItem.fill(isActive: false, lit: false) == nil)
        let rest = SidebarNavItem.inks(isActive: false, lit: false)
        #expect(rest.label == V.ink2 && rest.icon == V.ink3 && rest.value == V.ink3)
        let hover = SidebarNavItem.inks(isActive: false, lit: true)
        #expect(hover.label == V.ink && hover.icon == V.ink2)
        let active = SidebarNavItem.inks(isActive: true, lit: false)
        #expect(active.label == V.ink && active.icon == V.ink && active.value == V.ink2)
        #expect(ChromeRole.navItemHeight == 36 && ChromeRole.navItemCorner == 10 && ChromeRole.navIcon == 17)
    }

    @Test("the sidebar's fixed rows are 40 high and the rail is 76 wide")
    func sidebarMetrics() {
        #expect(ChromeRole.trafficLightRowHeight == 40 && ChromeRole.brandRowHeight == 40)
        #expect(ChromeRole.sidebarSearchHeight == 40 && ChromeRole.statusRowHeight == 40)
        #expect(ChromeRole.brandLogoSide == 28 && ChromeRole.brandLogoCorner == RadiusRole.step8)
        #expect(FrameRole.iconRailWidth == 76 && FrameRole.mockSidebarWidth == 240)
        #expect(WorkspaceCard<EmptyView>.summary(pinned: 5, tracked: 6, found: 7) == "5 pinned · 6 tracked · 7 found")
    }

    @Test("the page header is 72 high with 16 above, 56 and 12 below 700 high")
    func headerMetrics() {
        let full = PageTitleBar<EmptyView>.metrics(short: false)
        let short = PageTitleBar<EmptyView>.metrics(short: true)
        #expect(full.height == FrameRole.pageHeaderHeight && full.height == 72 && full.top == 16)
        #expect(short.height == 56 && short.top == 12)
        // 16 above, the 32 title line, 4, the 20 subtitle line: the 72.
        #expect(full.top + ChromeRole.titleLineHeight + ChromeRole.subtitleTop + ChromeRole.subtitleLineHeight == full.height)
        #expect(ChromeRole.headerSearchWidth == 260 && ChromeRole.headerSearchHeight == 40)
    }
}
