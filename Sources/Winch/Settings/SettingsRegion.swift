import SwiftUI

/// The Settings page of the dark mock (PT7, PT-R7; `src/pages/settings.mjs`, mock D48, D49): a page of the frame with the
/// sidebar, the header with its search, and no hero row; the list of panes on the left and the selected pane's rows in the
/// right panel. The selected pane is the route's selection (`SettingsPane.rawValue`), so ⌘, and the workspace card open a
/// pane like any row. Every part draws the same views as the shots (`SettingsFrameShots`).
enum SettingsRegion {
    /// The panel reads the snapshot's age and the login item's status again this often.
    static let redrawInterval: TimeInterval = 60

    @MainActor
    static func content(_ model: FrameModel) -> FramePageContent {
        FramePageContent(searchItems: "settings",
                         body: AnyView(SettingsLiveList(model: model)),
                         inspector: AnyView(SettingsLivePanel(model: model)),
                         ownsPanel: true)
    }
}

/// The live list: the route's selection, the arrow keys and the first-row rule (RD44: General when nothing is selected).
private struct SettingsLiveList: View {
    let model: FrameModel
    @Environment(FrameChrome.self) private var chrome
    @Environment(UpdateController.self) private var updates

    var body: some View {
        let shown = SettingsPane.matching(model.search.query).map(\.rawValue)
        SettingsListCard(selection: SettingsPane.selected(model.router.route.selection),
                         update: SettingsUpdateRow.of(updates.status, lastCheck: updates.lastCheck, version: updates.version,
                                                      isRunning: updates.isRunning, now: Date()),
                         search: model.search, select: select)
            .frameListKeys(rows: shown, router: model.router, chrome: chrome)
            .frameFirstRowSelection(page: .settings, rows: shown, router: model.router)
    }

    private func select(_ pane: SettingsPane) {
        chrome.pointerSelected()
        model.router.select(pane.rawValue)
        chrome.openInspector()
    }
}

/// The live panel: the selected pane over the app's preferences, the store's facts and the frame's toasts, redrawn on a
/// minute timeline.
private struct SettingsLivePanel: View {
    let model: FrameModel
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        TimelineView(.periodic(from: .now, by: SettingsRegion.redrawInterval)) { timeline in
            SettingsPanel(pane: SettingsPane.selected(model.router.route.selection), context: context(now: timeline.date))
        }
    }

    private func context(now: Date) -> SettingsPaneContext {
        SettingsPaneContext(
            facts: SettingsFacts(store: model.store), now: now, cli: model.store.cliPreferences ?? .shared, glance: .shared,
            countdown: .shared, loginItem: .shared, dataFolder: SettingsDataWording.dataFolder(),
            toast: { message, tone in toasts.show(message, tone: tone) },
            showJournal: { openWindow(id: JournalWindow.windowID) })
    }
}
