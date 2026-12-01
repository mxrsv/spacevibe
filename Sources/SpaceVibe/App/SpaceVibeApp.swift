import SwiftUI

/// The app: the frame (`AppFrame`), its commands (`FrameCommands`), the separate Settings window (RD4, AR8) and the Journal
/// window it opens (RB-R8).
struct SpaceVibeApp: App {
    /// The id of the main `Window` scene, which the app delegate reopens from the Dock.
    static let mainWindowID = "main"
    /// The scenes this app declares: the main window, the Settings window and the Journal window.
    static let sceneIDs = [mainWindowID, SettingsWindowFrame.windowID, JournalWindow.windowID]

    /// Keeps the app running after the main window closes and reopens it from the Dock (GW17).
    @NSApplicationDelegateAdaptor(SpaceVibeAppDelegate.self) private var appDelegate
    /// Applies the theme to `NSApp.appearance` and the font size to every text role.
    @State private var appearance = AppearanceStore(live: true)
    @State private var env = AppEnvironment.shared
    /// The frame's one model (store, writes, route, page states): the main window, Settings and the Journal share it.
    @State private var model: FrameModel
    private let mode = LaunchMode.current()

    init() {
        AppEnvironment.shared.updates.start(mode: mode)
        _model = State(initialValue: Self.makeModel(AppEnvironment.shared))
    }

    /// The app's frame model over `env`'s core and toasts.
    @MainActor
    static func makeModel(_ env: AppEnvironment) -> FrameModel {
        let model = FrameModel(core: env.goCore, toasts: env.toasts)
        // The router belongs to the app, not to the window: a click on the glance widget routes even with the window closed.
        GlanceController.shared.frame = model.router
        return model
    }

    var body: some Scene {
        MainWindowScene(appDelegate: appDelegate) {
            Group {
                if case .gallery = mode { ComponentGalleryWindow() } else { AppFrame(model: model) }
            }
            .spaceVibeRoot(appearance: appearance, toasts: env.toasts, env: env)
        }
        .commands {
            FrameCommands(toasts: env.toasts)
            AppInfoCommands(updates: env.updates)
        }
        Window("Settings", id: SettingsWindowFrame.windowID) {
            SettingsWindowFrame(model: model)
                .frameLookRoot()
                .spaceVibeRoot(appearance: appearance, toasts: env.toasts, env: env)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        // Opened from Settings… (⌘,) and the sidebar's foot, not listed in the Window menu.
        .commandsRemoved()
        // Settings › Data › Show Journal (RB-R8).
        Window("Journal", id: JournalWindow.windowID) {
            JournalWindow(model: model)
                .frameLookRoot()
                .spaceVibeRoot(appearance: appearance, toasts: env.toasts, env: env)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commandsRemoved()
    }
}

/// The main `Window` scene both apps share: presented at every launch, hidden title bar, draggable background.
private struct MainWindowScene<Content: View>: Scene {
    let appDelegate: SpaceVibeAppDelegate
    @ViewBuilder let content: () -> Content

    var body: some Scene {
        Window(SpaceVibeMark.productName, id: SpaceVibeApp.mainWindowID) {
            content()
                .linksMainWindow(to: appDelegate)
                .frame(minWidth: 960, minHeight: 600)
        }
        // Present the main window at every launch, also when it was closed at the last quit and nothing is restored: its
        // content sets the app delegate's `openMainWindow`, which the Dock click and the widget's fallback use (GW17).
        .defaultLaunchBehavior(.presented)
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(width: 1180, height: 760)
    }
}

/// The standard About panel, with the licences the app must show (Credits), and the update check.
private struct AppInfoCommands: Commands {
    let updates: UpdateController

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About \(SpaceVibeMark.productName)") { Credits.showAboutPanel() }
            Button("Check for Updates\u{2026}") { updates.checkForUpdates() }
        }
    }
}
