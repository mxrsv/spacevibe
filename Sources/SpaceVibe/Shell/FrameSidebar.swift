import SwiftUI

/// The frame's sidebar (`system.md` section 2 "Sidebar"; the mock's `sidebar()`): the traffic-light row, the brand row with its
/// collapse toggle, the search, the nav in its three groups, and the footer with Settings, the usage status row and the
/// workspace card. `rail` draws the 76 pt icon rail (mock S92); `short` hides the search and the workspace card (S97). Values
/// come from the store through `FrameSidebarValues` and `FrameSidebarFooter` (AR3); a value the shell has no source for is
/// left out, never made up (PT-R5).
struct FrameSidebar: View {
    let current: FramePage
    let values: FrameSidebarValues
    let footer: FrameSidebarFooter
    let rail: Bool
    let short: Bool
    /// The sidebar was collapsed by the owner (not by a narrow window): the rail's logo brings it back.
    let isCollapsed: Bool
    let open: (FramePage) -> Void
    let search: () -> Void
    let toggle: () -> Void
    let openSettings: () -> Void
    @Environment(\.isShotRendering) private var isShot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The real window draws its own buttons in this row (`frameWindowButtons`); a headless shot has no window, so it
            // draws the mock's three dots.
            SidebarTrafficLightRow(drawsLights: isShot)
            brand
            if !short {
                SidebarSearchBox(shortcut: FrameCommandMap.find.description, rail: rail, action: search)
                    .padding(.top, ChromeRole.sidebarSearchTop)
                    .padding(.bottom, ChromeRole.sidebarSearchBottom)
            }
            VStack(spacing: ChromeRole.navItemSpacing) {
                ForEach(FramePage.SidebarGroup.allCases) { group in
                    if let title = group.title { SidebarGroupLabel(title: title, rail: rail) }
                    ForEach(group.pages) { page in item(page) }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Pages")
            Spacer(minLength: 0)
            SidebarNavItem(icon: .gear, label: "Settings", rail: rail, action: openSettings)
                .help("Settings (\(FrameCommandMap.settings))")
            if let line = footer.usageLine {
                SidebarStatusRow(text: line.text, isLive: line.isLive, rail: rail)
            }
            if !rail && !short && footer.hasWorkspace {
                WorkspaceCard(pinned: footer.pinned, tracked: footer.tracked.count, found: footer.found ?? 0, action: openSettings) {
                    AgentLogoStrip(entries: footer.tracked.map { agent in
                        AgentLogoStrip.Entry(name: agent.name,
                                             glyph: CoreLimitsCLI(rawValue: agent.id).map(AgentTileGlyph.mark) ?? .letter(of: agent.name),
                                             presence: .neutral)
                    })
                }
                .help("Open Settings to choose the agents SpaceVibe tracks")
            }
        }
        .padding(.horizontal, ChromeRole.sidebarSideInset)
        .padding(.bottom, ChromeRole.sidebarBottomInset)
        .frameSidebarSurface()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sidebar")
    }

    /// The collapsed rail has no toggle of its own (the mock hides it there): its logo brings the sidebar back.
    private var brand: some View {
        SidebarBrandRow(rail: rail, railExpands: isCollapsed, onToggleSidebar: toggle)
    }

    private func item(_ page: FramePage) -> some View {
        let value = values[page]
        return SidebarNavItem(icon: page.icon, label: page.title, trailing: value.trailing, isActive: page == current, rail: rail) {
            open(page)
        }
        .accessibilityLabel(value.spokenLabel(for: page))
    }
}
