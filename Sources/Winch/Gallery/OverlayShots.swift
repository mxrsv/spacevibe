import Foundation

/// `SPACEVIBE_SHOT_SCREEN=overlays`: the dark mock's overlays (PT-R4, `pages/overlays.mjs`), each over the page the mock draws
/// it over, from the same synthetic data as that page's shots (S-R2), in both looks, dark only (PT4), named after the mock
/// shot it pairs with: `frame-overlay-undo` and `-menu` over Skills (`EquipFrameShots.overlayShots`), `-toast-partial` over
/// Clean (`CleanShots.runOverlays`), `-stop` and `-context` over Activity (`ActivityShotState.stopDialog`, `.context`; the
/// Activity run draws them too).
@MainActor
enum OverlayShots {
    static let screen = "overlays"

    static func run(into directory: URL) throws {
        try EquipFrameShots.runOverlays(into: directory)
        try CleanShots.runOverlays(into: directory)
        for state in [ActivityShotState.stopDialog, .context] {
            try ActivityShots.run(into: directory, state: state.rawValue)
        }
    }
}
