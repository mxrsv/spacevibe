import AppKit
import SwiftUI

/// Headless screenshots (`SPACEVIBE_SHOT_DIR=<dir>`). Renders views with `ImageRenderer`: no window is created, no
/// focus is taken and no Screen Recording permission is needed. Then the process exits.
///
/// `SPACEVIBE_SHOT_SCREEN` selects shell, a page key (inbox, clean, skills, subagents, hooks, rules, limits, activity, agents,
/// settings), overlays (`OverlayShots`), states (`StatesShots`), gallery or glance. Each page key also draws its compact
/// window shots (`-compact-960-`, Inbox's `-compact-1100-`; `system.md` section 6). The keys that draw the window draw the frame (`framePages`), `shell` adds the specimens, and
/// `gallery` draws only those (`frameGalleryParts`). `activity` draws that page's states from synthetic data (`ActivityShots`,
/// one with `SPACEVIBE_SHOT_STATE`); `settings` the Settings page's and the Journal window's (`SettingsFrameShots`, one
/// with `SPACEVIBE_SHOT_STATE`).
/// Real-screen runs require SPACEVIBE_TEST=1 and a synthetic home. Settings uses demo data. Glance draws in-memory reports
/// only, and still runs under the test guard: in the app the widget is fed by the core.
@MainActor
enum ShotRenderer {
    /// The mock's window (PT-A1): every frame shot is drawn at this size unless its state names another width.
    nonisolated static let size = CGSize(width: 1440, height: 900)
    /// The smallest window the app supports (`system.md` section 6): the icon rail, the short-window rules and the panel sheet.
    nonisolated static let compactSize = CGSize(width: 960, height: 600)
    /// The width the panel docks from, at the mock's `compact-inbox` height.
    nonisolated static let dockingSize = CGSize(width: 1100, height: 700)
    /// The app draws dark only (PT4), so the shots do too.
    nonisolated static let appearances: [AppearanceChoice] = [.dark]
    static let scale: CGFloat = 2

    static func run(into directory: URL) {
        NSApplication.shared.setActivationPolicy(.prohibited)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let environment = ProcessInfo.processInfo.environment
            let screen = environment[CoreEnvironment.variable("SHOT_SCREEN")] ?? "shell"
            if screen == FramePage.settings.rawValue {
                // PT-R7: the Settings page in each mock state, and the Journal window (`SettingsFrameShots`).
                try requireSyntheticHome(environment)
                try SettingsFrameShots.run(into: directory, state: environment[CoreEnvironment.variable("SHOT_STATE")])
                exit(0)
            }
            if screen == frameGalleryScreen {
                try writeFrameGalleries(into: directory)
                exit(0)
            }
            // PT-R2 part A: the dark mock's chrome and buttons in every state (`MockPartsASpecimen`).
            if screen == "parts-a" {
                try write(MockPartsASpecimen().spaceVibeRoot(appearance: AppearanceStore(forced: .dark), toasts: ToastCenter(announce: false)),
                          name: "parts-a", choice: .dark, to: directory, fullHeight: true)
                exit(0)
            }
            // Layer 2 part B of the dark-mock port (PT-R2): `parts-b-dark.png`.
            if screen == "parts-b" {
                try write(MockPartsBSpecimen().spaceVibeRoot(appearance: AppearanceStore(forced: .dark), toasts: ToastCenter(announce: false)),
                          name: "parts-b", choice: .dark, to: directory, fullHeight: true)
                exit(0)
            }
            // Hooks draws each of its page states from in-memory data (RB-R3, `HooksFrameShots`).
            if screen == FramePage.hooks.rawValue {
                try requireSyntheticHome(environment)
                try HooksFrameShots.run(into: directory)
                exit(0)
            }
            // Rules draws each of its page states from in-memory data (RB-R4, `RulesFrameShots`).
            if screen == FramePage.rules.rawValue {
                try requireSyntheticHome(environment)
                try RulesFrameShots.run(into: directory)
                exit(0)
            }
            // Skills and Subagents draw each of their page states from in-memory data (RB-R2, `EquipFrameShots`).
            if let kind = [EquipKind.skills, .subagents].first(where: { $0.page.rawValue == screen }) {
                try requireSyntheticHome(environment)
                try EquipFrameShots.run(kind, into: directory)
                exit(0)
            }
            // Activity draws each of its page states from in-memory data (PT-R4, `ActivityShots`).
            if screen == FramePage.activity.rawValue {
                try requireSyntheticHome(environment)
                try ActivityShots.run(into: directory, state: environment[CoreEnvironment.variable("SHOT_STATE")])
                exit(0)
            }
            // Clean draws each of its page states from in-memory data (RB-R5, `CleanShots`).
            if screen == FramePage.clean.rawValue {
                try requireSyntheticHome(environment)
                try CleanShots.run(into: directory)
                exit(0)
            }
            // Agents draws each of its page states from in-memory data (PT-R4, `AgentsShots`).
            if screen == FramePage.agents.rawValue {
                try requireSyntheticHome(environment)
                try AgentsShots.run(into: directory)
                exit(0)
            }
            // Inbox draws each of its page states from in-memory data (RB-R1, `InboxShots`).
            if screen == FramePage.inbox.rawValue {
                try requireSyntheticHome(environment)
                try InboxShots.run(into: directory)
                exit(0)
            }
            // The shared states sheet (`StatesShots`): Skills scanning, failed, stale, and the controls in every state.
            if screen == StatesShots.screen {
                try requireSyntheticHome(environment)
                try StatesShots.run(into: directory)
                exit(0)
            }
            // The overlays over the pages the mock draws them over (PT-R4, `OverlayShots`).
            if screen == OverlayShots.screen {
                try requireSyntheticHome(environment)
                try OverlayShots.run(into: directory)
                exit(0)
            }
            if screen == MockPartsCSpecimen.shotScreen {
                try write(MockPartsCSpecimen.shot(), name: screen, choice: .dark, to: directory, fullHeight: true)
                exit(0)
            }
            if let pages = framePages(forScreen: screen) {
                try requireSyntheticHome(environment)
                try writeFrame(on: pages, into: directory)
                // Limits draws its page in every mock state from synthetic readings (PT-R4, `LimitsFrameShots`); its default
                // state replaces the live frame's `frame-limits-1440-*`, which ImageRenderer draws before any read.
                if screen == FramePage.limits.rawValue { try LimitsFrameShots.run(into: directory) }
                // The `shell` run adds the design system and the blocks.
                if screen == "shell" { try writeFrameGalleries(into: directory) }
                exit(0)
            }
            guard screen == "glance" else {
                throw ShotHarness.Failure("unknown SPACEVIBE_SHOT_SCREEN \(screen) (shell, a page key, overlays, states, gallery or glance)")
            }
            try requireSyntheticHome(environment)
            try GlanceShots.run(into: directory, tokens: .redesign)
        } catch {
            FileHandle.standardError.write(Data("shot mode failed: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
        exit(0)
    }

    /// The pages a shot key draws in the frame: `shell` every page, a page's own key (`FramePage.rawValue`, so
    /// `inbox`, `clean` and `settings` too) that page. Nil for a key that does not draw the window (`glance`: the widget keeps its run) or an unknown key, which `run` refuses.
    nonisolated static func framePages(forScreen screen: String) -> [FramePage]? {
        if screen == "shell" { return FramePage.allCases }
        return FramePage(rawValue: screen).map { [$0] }
    }

    /// Both looks are drawn (DS-R8): Glass is the system material, which this renderer may not draw.
    nonisolated static let frameLooks: [MaterialLook] = [.glass, .solid]

    /// `frame-<page>-1440-<look>-dark.png` for each page, in both looks.
    private static func writeFrame(on pages: [FramePage], into directory: URL) throws {
        for choice in ShotRenderer.appearances {
            for look in frameLooks {
                for page in pages {
                    let view = ShotHarness.frame(on: page, look: look, choice: choice, env: AppEnvironment.shared)
                    try write(view, name: "frame-\(page.rawValue)-\(Int(size.width))-\(look)", choice: choice, to: directory)
                }
            }
        }
    }

    /// `gallery` draws only the specimens (`frameGalleryParts`); `shell` draws them after the
    /// pages.
    nonisolated static let frameGalleryScreen = "gallery"

    /// The redesign's gallery parts and their shot names: the Tokens + base specimen (RB-S1, beside `mock.html?page=tokens`)
    /// and the blocks in every state (RB-S4), split to stay under the image height limit.
    nonisolated static let frameGalleryParts: [(part: ComponentGalleryContent.Part, name: String)] = [
        (.designSystem, "design-system"), (.frameBlocks, "frame-blocks"), (.frameOverlays, "frame-overlays"),
    ]

    /// `<part>-<look>-dark.png` for each redesign part, in both looks (DS-R8), dark only (PT4), and again with the
    /// Increase Contrast values as `<part>-<look>-ic-dark.png` (DS-R1). Specimens hold synthetic data only, so no
    /// synthetic home is needed.
    private static func writeFrameGalleries(into directory: URL) throws {
        defer { ColorRoleValue.shotIncreasesContrast = false }
        for increased in [false, true] {
            ColorRoleValue.shotIncreasesContrast = increased
            for choice in ShotRenderer.appearances {
                for look in frameLooks {
                    for item in frameGalleryParts {
                        try write(gallery(choice, part: item.part).frameLookRoot(forced: look),
                                  name: "\(item.name)-\(look)\(increased ? "-ic" : "")", choice: choice, to: directory, fullHeight: true)
                    }
                }
            }
        }
    }

    /// The real screens read config folders, so they run only where the core refuses a root under the real home.
    private static func requireSyntheticHome(_ environment: [String: String]) throws {
        guard environment[CoreEnvironment.variable("TEST")] == "1" else {
            throw ShotHarness.Failure("real-screen shots need SPACEVIBE_TEST=1 and a synthetic home")
        }
    }

    private static func gallery(_ choice: AppearanceChoice, part: ComponentGalleryContent.Part) -> some View {
        ComponentGalleryContent(part: part)
            .padding(.bottom, SpaceRole.step24)
            .frame(width: size.width, alignment: .topLeading)
            .background(ColorRole.canvasSurface)
            .spaceVibeRoot(appearance: AppearanceStore(forced: choice), toasts: ToastCenter(announce: false))
    }

    static func write<V: View>(_ view: V, name: String, choice: AppearanceChoice, to directory: URL, fullHeight: Bool = false) throws {
        let renderer = ImageRenderer(content: view
            .environment(\.colorScheme, choice.colorScheme)
            .environment(\.isShotRendering, true))
        renderer.scale = scale
        if fullHeight { renderer.proposedSize = ProposedViewSize(width: size.width, height: nil) }
        // A taller image renders blank without an error (the 16384 px texture limit), so it is refused here: split the content.
        guard let image = renderer.cgImage, image.height <= maxImageHeight,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw ShotError.renderFailed(name)
        }
        let url = directory.appendingPathComponent("\(name)-\(choice.rawValue).png")
        try png.write(to: url)
        print(url.path)
    }

    /// A view that floats over other apps (the glance widget) at its own size, on the app's ground with room around it, so its
    /// edge reads in both appearances.
    static func writeFloating<V: View>(_ view: V, name: String, choice: AppearanceChoice, to directory: URL) throws {
        try write(view.padding(SpaceRole.step24).background(ColorRole.canvasSurface), name: name, choice: choice, to: directory)
    }

    private static let maxImageHeight = 16384

    private enum ShotError: LocalizedError {
        case renderFailed(String)
        var errorDescription: String? {
            if case .renderFailed(let name) = self { return "could not render \(name) (a shot taller than 16384 px renders blank: split it)" }
            return nil
        }
    }
}
