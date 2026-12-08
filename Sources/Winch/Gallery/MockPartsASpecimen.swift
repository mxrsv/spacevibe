import SwiftUI

/// Part A of the dark-mock port's components (PT-R2): the frame's chrome and every button, in every state, on the window
/// ground. The top block lays the sidebar and the page header out as `out/skills-c.png` of the mock set draws them, so the
/// shot can be held against it; the blocks below follow `out/states-controls.png` and the compact rules (S92 to S97).
/// Shot key `parts-a` (`parts-a-dark.png`). Synthetic data only.
struct MockPartsASpecimen: View {
    @State private var search = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            frame
            Rectangle().fill(ColorRole.hairline).frame(height: 1)
            VStack(alignment: .leading, spacing: 32) {
                buttons
                HStack(alignment: .top, spacing: 32) {
                    navStates
                    sidebarParts
                }
                headers
            }
            .padding(32)
        }
        .frame(width: 1440, alignment: .topLeading)
        .background(ColorRole.canvasSurface)
    }

    // MARK: The window at 1440 x 900, as skills-c.png

    private var frame: some View {
        HStack(spacing: 0) {
            sidebar(active: "Skills", pending: false)
                .frame(width: FrameRole.mockSidebarWidth)
                .overlay(alignment: .trailing) { Rectangle().fill(ColorRole.hairline).frame(width: 1) }
            VStack(alignment: .leading, spacing: 0) {
                skillsHeader(short: false, compact: false)
                Spacer()
            }
            .padding(.horizontal, FrameRole.mainSidePadding)
        }
        .frame(width: 1440, height: 900)
    }

    private func skillsHeader(short: Bool, compact: Bool) -> some View {
        PageTitleBar(icon: .skills, title: "Skills",
                     subtitle: "Every skill you have, which agents carry it, and how many sessions used it in 24 days", short: short) {
            HeaderSearchBox(placeholder: "Search skills", text: $search, compact: compact)
            CommandButton("select", icon: .listChecks, size: .header) {}
        }
    }

    /// The sidebar as the mock draws it; `rail` gives the 76 pt icon rail.
    private func sidebar(active: String, pending: Bool, rail: Bool = false, short: Bool = false) -> some View {
        func item(_ icon: FrameIcon, _ label: String, _ value: String) -> some View {
            SidebarNavItem(icon: icon, label: label, trailing: pending ? .pending : (value.isEmpty ? .none : .count(value)),
                           isActive: active == label, rail: rail) {}
        }
        return VStack(spacing: 0) {
            SidebarTrafficLightRow(drawsLights: true)
            SidebarBrandRow(rail: rail)
            if !short { SidebarSearchBox(rail: rail) {}.padding(.top, 8).padding(.bottom, 12) }
            VStack(spacing: 2) {
                item(.inbox, "Inbox", "12")
                SidebarGroupLabel(title: "Equipment", rail: rail)
                item(.skills, "Skills", "14")
                item(.subagents, "Subagents", "6")
                item(.hooks, "Hooks", "9")
                item(.rules, "Rules", "21")
                SidebarGroupLabel(title: "Upkeep", rail: rail)
                item(.clean, "Clean", "780 MB")
                item(.limits, "Limits", "77% left")
                SidebarNavItem(icon: .activity, label: "Activity", trailing: .waiting("1 waiting"), rail: rail) {}
                SidebarGroupLabel(title: "Setup", rail: rail)
                item(.terminalWindow, "Agents", "6 tracked")
            }
            Spacer(minLength: 0)
            SidebarNavItem(icon: .gear, label: "Settings", trailing: pending ? .pending : .none, rail: rail) {}
            SidebarStatusRow(rail: rail)
            if !rail && !short {
                WorkspaceCard(pinned: 5, tracked: 6, found: 7, action: {}, strip: { agentStrip })
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
    }

    /// A stand-in for the agent strip slot (part B draws the real agent tiles): five 20 pt tiles, 3 apart.
    private var agentStrip: some View {
        HStack(spacing: 3) {
            ForEach(["C", "X", "A", "U", "O"], id: \.self) { letter in
                Text(letter)
                    .typeRole(.quietMedium)
                    .foregroundStyle(ColorRole.ink)
                    .frame(width: 20, height: 20)
                    .background(RoundedRectangle(cornerRadius: 6).fill(ColorRole.installedAgentTileFill))
            }
        }
    }

    // MARK: Buttons, every tone and state (states-controls.png)

    private static let faces: [(String, ControlFace, disabled: Bool, loading: Bool)] = [
        ("Rest", .rest, false, false), ("Hover", .hover, false, false), ("Pressed", .pressed, false, false),
        ("Disabled", .rest, true, false), ("Loading", .rest, false, true),
    ]

    private var buttons: some View {
        card("Buttons", note: "Header 40, small 32, icon 32 x 32, the Add 24; hover = focus") {
            VStack(alignment: .leading, spacing: 12) {
                stateHeader
                buttonRow("Header primary") { f in CommandButton("open SKILL.md", icon: .fileText, size: .header, tone: .primary, isLoading: f.loading, face: f.face) {} }
                buttonRow("Header") { f in CommandButton("select", icon: .listChecks, size: .header, isLoading: f.loading, face: f.face) {} }
                buttonRow("Small primary") { f in CommandButton("save", size: .small, tone: .primary, isLoading: f.loading, face: f.face) {} }
                buttonRow("Small") { f in CommandButton("keep", size: .small, isLoading: f.loading, face: f.face) {} }
                buttonRow("Small, caret") { f in CommandButton("add to", icon: .plus, showsCaret: true, isLoading: f.loading, face: f.face) {} }
                buttonRow("Icon") { f in CommandButton("remove", icon: .trash, size: .icon, isLoading: f.loading, face: f.face) {} }
                buttonRow("Stop") { f in CommandButton("stop…", icon: .square, tone: .stop, isLoading: f.loading, face: f.face) {} }
                labeled("The Add") {
                    HStack(spacing: 24) {
                        MiniAddButton {}
                        MiniAddButton(face: .hover) {}
                        MiniAddButton(plain: true) {}
                        MiniAddButton(plain: true, face: .hover) {}
                        MiniAddButton {}.disabled(true)
                    }
                }
            }
        }
    }

    private var stateHeader: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: 160)
            ForEach(Self.faces, id: \.0) { face in
                Text(face.0).typeRole(.quiet).foregroundStyle(ColorRole.ink3).frame(width: 200, alignment: .leading)
            }
        }
    }

    private func buttonRow<B: View>(_ label: String, @ViewBuilder _ make: @escaping ((face: ControlFace, loading: Bool)) -> B) -> some View {
        labeled(label) {
            HStack(spacing: 0) {
                ForEach(Self.faces, id: \.0) { face in
                    make((face.1, face.loading))
                        .disabled(face.disabled)
                        .frame(width: 200, alignment: .leading)
                }
            }
        }
    }

    // MARK: Nav items in every state

    private var navStates: some View {
        card("Sidebar items", note: "Rest, hover, active, waiting, pending, rail") {
            VStack(alignment: .leading, spacing: 8) {
                labeled("Rest") { SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14")) {}.frame(width: 216) }
                labeled("Hover") { SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14"), face: .hover) {}.frame(width: 216) }
                labeled("Active") { SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14"), isActive: true) {}.frame(width: 216) }
                labeled("Active, hover") {
                    SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14"), isActive: true, face: .hover) {}.frame(width: 216)
                }
                labeled("Waiting") { SidebarNavItem(icon: .activity, label: "Activity", trailing: .waiting("1 waiting")) {}.frame(width: 216) }
                labeled("Pending") { SidebarNavItem(icon: .hooks, label: "Hooks", trailing: .pending) {}.frame(width: 216) }
                labeled("No value") { SidebarNavItem(icon: .gear, label: "Settings") {}.frame(width: 216) }
                labeled("Long label") {
                    SidebarNavItem(icon: .terminalWindow, label: "Agents with a very long label", trailing: .count("6 tracked")) {}.frame(width: 216)
                }
                labeled("Rail") {
                    HStack(spacing: 8) {
                        SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14"), rail: true) {}.frame(width: 52)
                        SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14"), rail: true, face: .hover) {}.frame(width: 52)
                        SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14"), isActive: true, rail: true) {}.frame(width: 52)
                        SidebarNavItem(icon: .activity, label: "Activity", trailing: .waiting("1 waiting"), rail: true) {}.frame(width: 52)
                    }
                }
                labeled("Search") {
                    VStack(alignment: .leading, spacing: 8) {
                        SidebarSearchBox {}.frame(width: 216)
                        SidebarSearchBox(face: .hover) {}.frame(width: 216)
                    }
                }
                labeled("Workspace") {
                    VStack(alignment: .leading, spacing: 8) {
                        WorkspaceCard(pinned: 5, tracked: 6, found: 7, action: {}, strip: { agentStrip }).frame(width: 216)
                        WorkspaceCard(pinned: 5, tracked: 6, found: 7, face: .hover, action: {}, strip: { agentStrip }).frame(width: 216)
                    }
                }
            }
        }
        .frame(width: 520)
    }

    // MARK: The sidebar while reading, as the icon rail, and short

    private var sidebarParts: some View {
        card("Sidebar forms", note: "Reading (pending dots) · icon rail under 1360 wide · rail under 700 high") {
            HStack(alignment: .top, spacing: 24) {
                sidebar(active: "Skills", pending: true)
                    .frame(width: FrameRole.mockSidebarWidth, height: 900)
                    .background(ColorRole.canvasSurface)
                sidebar(active: "Skills", pending: false, rail: true)
                    .frame(width: FrameRole.iconRailWidth, height: 900)
                    .background(ColorRole.canvasSurface)
                sidebar(active: "Skills", pending: false, rail: true, short: true)
                    .frame(width: FrameRole.iconRailWidth, height: 600)
                    .background(ColorRole.canvasSurface)
            }
        }
    }

    // MARK: Page header: full, compact (search folds), short (no subtitle), long subtitle cut

    private var headers: some View {
        card("Page header", note: "1440 · under 1360 wide (search icon) · under 700 high (no subtitle) · long subtitle") {
            VStack(alignment: .leading, spacing: 16) {
                skillsHeader(short: false, compact: false).frame(width: 1136)
                skillsHeader(short: false, compact: true).frame(width: 812)
                skillsHeader(short: true, compact: true).frame(width: 812)
                PageTitleBar(icon: .hooks, title: "Hooks",
                             subtitle: "Every hook each agent runs, when it runs, how often it failed in 24 days, and which ones nobody has fired since they were added to the config",
                             short: false) {
                    HeaderSearchBox(placeholder: "Search hooks", text: .constant(""), compact: true)
                    CommandButton("refresh", icon: .arrowClockwise, size: .header, isLoading: true) {}
                }
                .frame(width: 812)
            }
        }
    }

    // MARK: Layout helpers

    private func card<Content: View>(_ title: String, note: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(title).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                Spacer()
                Text(note).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
            }
            content()
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 14).fill(ColorRole.groupSurface))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(ColorRole.hairline, lineWidth: 1))
    }

    private func labeled<Content: View>(_ label: String, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 0) {
            Text(label).typeRole(.quiet).foregroundStyle(ColorRole.ink2).frame(width: 160, alignment: .leading)
            content()
        }
    }
}
