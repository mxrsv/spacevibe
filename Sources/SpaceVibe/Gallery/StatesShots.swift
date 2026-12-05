import SwiftUI

/// `SPACEVIBE_SHOT_SCREEN=states`: the shared states sheet of the dark mock (`system.md` section 3 "States sheet", mock D44,
/// S73 to S77), each named to pair with its mock shot, in both looks, dark only (PT4), at 1440 x 900:
///
/// - `frame-states-scanning`, `frame-states-failed`, `frame-states-stale` (`states-scanning`, `states-failed`,
///   `states-stale`): the Skills page while the first scan counts, after a failed read, and over a later failed read
///   (`EquipFrameShots.stateShots`);
/// - `frame-states-controls` (`states-controls`): the parts every page reuses in rest, hover, pressed, selected, keyboard
///   focus, disabled and loading (`StatesControlsSpecimen`). Synthetic data only.
@MainActor
enum StatesShots {
    static let screen = "states"

    static func run(into directory: URL) throws {
        try EquipFrameShots.runStates(into: directory)
        for choice in ShotRenderer.appearances {
            for look in ShotRenderer.frameLooks {
                let view = StatesControlsSpecimen()
                    .frameLookRoot(forced: look)
                    .spaceVibeRoot(appearance: AppearanceStore(forced: choice), toasts: ToastCenter(announce: false))
                    .frame(width: ShotRenderer.size.width, height: ShotRenderer.size.height)
                try ShotRenderer.write(view, name: "frame-states-controls-\(Int(ShotRenderer.size.width))-\(look)", choice: choice,
                                       to: directory)
            }
        }
    }
}

/// The mock's `states-controls` page: the frame's sidebar and header around four cards of specimens (list rows, filter pills,
/// buttons, sidebar items). The values the mock lists for these states live in the tokens (`ColorRole`, `OpacityRole`), so
/// its "Values added" card is not drawn.
struct StatesControlsSpecimen: View {
    private static let claude = AgentTileGlyph.mark(.claude)
    private static let codex = AgentTileGlyph.mark(.codex)

    var body: some View {
        HStack(spacing: 0) {
            FrameSidebar(current: .skills, values: Self.sidebar, footer: .none, rail: false, short: false, isCollapsed: false,
                         open: { _ in }, search: {}, toggle: {}, openAgentSettings: {})
                .frame(width: FrameRole.mockSidebarWidth)
            VStack(alignment: .leading, spacing: SpaceRole.step24) {
                PageTitleBar(icon: .skills, title: "States",
                             subtitle: "Hover, pressed, selected, disabled and loading, for the parts every page reuses. Keyboard focus looks like hover.") {
                    EmptyView()
                }
                HStack(alignment: .top, spacing: SpaceRole.step16) {
                    VStack(alignment: .leading, spacing: SpaceRole.step16) {
                        rows
                        pills
                    }
                    .frame(width: FrameRole.listColumnWidth)
                    VStack(alignment: .leading, spacing: SpaceRole.step16) {
                        buttons
                        navItems
                    }
                }
            }
            .padding(.horizontal, FrameRole.mainSidePadding(windowWidth: ShotRenderer.size.width))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(ColorRole.canvasSurface)
    }

    private static var sidebar: FrameSidebarValues {
        let values: [(FramePage, FrameSidebarValue)] = [
            (.inbox, .init(text: "12")), (.skills, .init(text: "14")), (.subagents, .init(text: "6")), (.hooks, .init(text: "9")),
            (.rules, .init(text: "21")), (.clean, .init(text: "780 MB")), (.limits, .init(text: "77% left")),
            (.activity, .init(text: "1", unit: "waiting", isWaiting: true)), (.agents, .init(text: "2", unit: "tracked")),
        ]
        return FrameSidebarValues(values: Dictionary(uniqueKeysWithValues: values))
    }

    // MARK: List rows: rest, hover, selected, keyboard focus, disabled

    private var rows: some View {
        card("List rows", note: "One row, each state") {
            labeled("Rest") { row(4, "tidy-imports", count: 27) }
            labeled("Hover") { row(5, "review-pr", count: 24).specimen(.hover) }
            labeled("Selected") { row(2, "commit-helper", count: 43, selection: .selected) }
            labeled("Keyboard focus") { row(6, "screenshot-diff", count: 11).specimen(.focus) }
            labeled("Disabled") { row(nil, "brand-voice", count: 0, marker: .lockSimple, isDisabled: true) }
        }
    }

    private func row(_ rank: Int?, _ name: String, count: Int, selection: ListRowSelection = .none, marker: FrameIcon? = nil,
                     isDisabled: Bool = false) -> some View {
        ListRowSurface(name, selection: selection, isDisabled: isDisabled, hairlineAbove: false, action: {}) {
            RankedRowColumns(rank: rank, name: name, marker: marker, markerHelp: marker == nil ? "" : "From a plugin, open only",
                             usage: UsageShare(count: count), largest: 67) {
                AgentLogoStrip(entries: [
                    .init(name: "Claude Code", glyph: Self.claude, presence: .installed),
                    .init(name: "Codex", glyph: Self.codex, presence: .installed),
                ])
            }
        }
    }

    // MARK: Filter pills: rest, hover, on

    private var pills: some View {
        card("Filter pills", note: "") {
            labeled("Rest") { FilterPill("In use", count: 9, isOn: false) {} }
            labeled("Hover") { FilterPill("In use", count: 9, isOn: false) {}.specimen(.hover) }
            labeled("On") { FilterPill("In use", count: 9, isOn: true) {} }
        }
    }

    // MARK: Small buttons: rest, hover, pressed, disabled, loading

    private static let faces: [(title: String, face: ControlFace, disabled: Bool, loading: Bool)] = [
        ("Rest", .rest, false, false), ("Hover", .hover, false, false), ("Pressed", .pressed, false, false),
        ("Disabled", .rest, true, false), ("Loading", .rest, false, true),
    ]

    private var buttons: some View {
        card("Buttons", note: "Primary, secondary, icon") {
            labeled("", width: Self.buttonLabelColumn) {
                ForEach(Self.faces, id: \.title) { face in
                    Text(face.title).typeRole(.quiet).foregroundStyle(ColorRole.ink3).frame(width: Self.faceColumn, alignment: .leading)
                }
            }
            labeled("Primary", width: Self.buttonLabelColumn) { faces { CommandButton("save", tone: .primary, isLoading: $0.loading, face: $0.face) {} } }
            labeled("Secondary", width: Self.buttonLabelColumn) { faces { CommandButton("keep", isLoading: $0.loading, face: $0.face) {} } }
            labeled("Icon", width: Self.buttonLabelColumn) { faces { CommandButton("remove", icon: .trash, size: .icon, isLoading: $0.loading, face: $0.face) {} } }
        }
    }

    /// Five faces and their labels fit the column beside the 584 list at 1440 wide.
    private static let faceColumn: CGFloat = 80
    private static let buttonLabelColumn: CGFloat = 96

    private func faces<B: View>(@ViewBuilder _ make: @escaping ((face: ControlFace, loading: Bool)) -> B) -> some View {
        ForEach(Self.faces, id: \.title) { face in
            make((face.face, face.loading))
                .disabled(face.disabled)
                .frame(width: Self.faceColumn, alignment: .leading)
        }
    }

    // MARK: Sidebar items: rest, hover, active

    private var navItems: some View {
        card("Sidebar items", note: "") {
            labeled("Rest") { SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14")) {}.frame(width: 200) }
            labeled("Hover") { SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14"), face: .hover) {}.frame(width: 200) }
            labeled("Active") { SidebarNavItem(icon: .skills, label: "Skills", trailing: .count("14"), isActive: true) {}.frame(width: 200) }
        }
    }

    // MARK: Layout

    private func card<Content: View>(_ title: String, note: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SpaceRole.step8) {
            HStack {
                Text(title).typeRole(.bodyMedium).foregroundStyle(ColorRole.ink)
                Spacer(minLength: 0)
                Text(note).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
            }
            .padding(.bottom, SpaceRole.step4)
            content()
        }
        .padding(.vertical, SpaceRole.step16)
        .padding(.horizontal, SpaceRole.step20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .edgedCard(fill: ColorRole.groupSurface, edge: ColorRole.hairline, radius: RadiusRole.step14)
    }

    private func labeled<Content: View>(_ label: String, width: CGFloat = 122, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 0) {
            Text(label).typeRole(.quiet).foregroundStyle(ColorRole.ink2).frame(width: width, alignment: .leading)
            content()
        }
        .frame(minHeight: SizeRole.listRow)
    }
}
