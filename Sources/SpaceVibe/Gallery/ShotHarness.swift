import Foundation
import SwiftUI

/// What the real-screen shot runs share: one failure type, one `check` that
/// prints `ok: ...`, one `wait` that spins the main run loop (`ImageRenderer` draws one frame and runs no `.task`, so the
/// reads and writes a shot needs only land while something spins it).
@MainActor
enum ShotHarness {
    struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ what: String) { errorDescription = what }
    }

    /// One deadline for every `wait`: CI runners are slow.
    nonisolated static let waitSeconds: TimeInterval = 60
    /// For the engine reads (the Loadout settle, the Activity read), which scan whole histories.
    nonisolated static let settleSeconds: TimeInterval = 120
    private static let spinSeconds: TimeInterval = 0.05

    static func check(_ condition: Bool, _ what: String) throws {
        guard condition else { throw Failure("check failed: \(what)") }
        print("ok: \(what)")
    }

    static func wait(_ what: String, seconds: TimeInterval = waitSeconds, until done: () -> Bool) throws {
        let deadline = Date().addingTimeInterval(seconds)
        while !done(), Date() < deadline {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(spinSeconds))
        }
        guard done() else { throw Failure("\(what) did not finish in \(Int(seconds)) s") }
    }

    /// The redesign's frame on `page` in `look` as one window of `size` (1440x900 unless named), with the services of `env` in
    /// the environment; below 1100 wide `opensPanel` shows the panel sheet, as a row click does.
    /// A page state shot passes its own `content`, the matching `sidebarValues` and the `toasts` it has shown.
    static func frame(on page: FramePage, look: MaterialLook, choice: AppearanceChoice, env: AppEnvironment,
                      content: AppFrame.PageContent? = nil, sidebarValues: FrameSidebarValues? = nil,
                      toasts: ToastCenter? = nil, size: CGSize = ShotRenderer.size, opensPanel: Bool = false) -> some View {
        AppFrame(page: page, env: env, look: look, sidebarValues: sidebarValues, windowSize: size, inspectorOpen: opensPanel,
                 content: content ?? { page, model in .region(page, model: model) })
            .spaceVibeRoot(appearance: AppearanceStore(forced: choice),
                           toasts: toasts ?? ToastCenter(announce: false), env: env)
            .frame(width: size.width, height: size.height)
    }
}
