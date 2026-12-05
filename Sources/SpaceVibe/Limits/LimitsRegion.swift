import AppKit
import SwiftUI

/// The Limits region of the frame (`FramePageContent.region`): the hero row, the list card and the panel of the dark mock
/// (`LimitsFrame`), drawn from the store's world. No filter row and no header button (D69: no Refresh; RD21: no Gemini
/// card). It writes nothing: Copy Install Command only copies (S-R4).
enum LimitsRegion {
    @MainActor
    static func content(_ model: FrameModel) -> FramePageContent {
        let page = page(model, now: Date())
        let failed: Bool = if case .failed = page.phase { true } else { false }
        return FramePageContent(
            // The read failed: the failed card and nothing else (mock S74).
            hero: failed ? nil : AnyView(LimitsLive(model: model) { page, _ in LimitsHeroRow(page: page) }),
            searchItems: failed ? nil : "windows",
            body: AnyView(LimitsLiveList(model: model)),
            inspector: failed ? nil : AnyView(LimitsLivePanel(model: model)),
            ownsPanel: true)
    }

    /// The page at `now` from the store.
    @MainActor
    static func page(_ model: FrameModel, now: Date) -> LimitsPage {
        LimitsPage(world: model.store.world(now: now), state: model.store.states[.limits], now: now,
                   weeklyLead: LimitsCountdownPreferences.shared.weeklyLead)
    }
}

/// Redraws `content` with the page at the clock: every minute, every second while a Window counts down
/// (`LimitsPage.redrawInterval`), and at once on a store change, which Observation reports.
struct LimitsLive<Content: View>: View {
    let model: FrameModel
    @ViewBuilder let content: (LimitsPage, Date) -> Content

    var body: some View {
        let start = Date()
        let interval = LimitsRegion.page(model, now: start).redrawInterval(now: start)
        TimelineView(.periodic(from: LimitsCountdown.wholeSecond(before: start), by: interval)) { context in
            content(LimitsRegion.page(model, now: context.date), context.date)
        }
    }
}

/// The live list: the route's selection, the arrow keys, the first-row rule with the hero's row first (RD44), and the
/// actions.
private struct LimitsLiveList: View {
    let model: FrameModel
    @Environment(FrameChrome.self) private var chrome
    @Environment(ToastCenter.self) private var toasts
    @State private var isRetrying = false

    var body: some View {
        LimitsLive(model: model) { page, now in
            let shown = page.groups(matching: model.search.query).flatMap(\.rows).map(\.id)
            LimitsListCard(page: page, now: now, selection: model.router.route.selection, search: model.search,
                           actions: LimitsActions(select: select, copyInstallCommand: copyInstallCommand, tryAgain: tryAgain,
                                                  isRetrying: isRetrying))
                .frameListKeys(rows: shown, router: model.router, chrome: chrome)
                .frameFirstRowSelection(page: .limits, rows: page.selectionOrder(shown), router: model.router)
        }
    }

    private func select(_ id: String) {
        chrome.pointerSelected()
        model.router.select(id)
        chrome.openInspector()
    }

    /// RD24: the app copies the status-line capture's install command; the owner pastes it into a terminal. Never run here
    /// (S-R4).
    private func copyInstallCommand() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(LimitsPage.installCommand(helper: CoreEnvironment.binaryURL()), forType: .string)
        toasts.show(LimitsPage.copiedMessage)
    }

    /// Reads `limits.read` again; the button shows its pending state until the read answers.
    private func tryAgain() {
        guard !isRetrying else { return }
        isRetrying = true
        Task {
            await model.store.reread([.limits])
            isRetrying = false
        }
    }
}

/// The live panel: the selected Window, × back to the Window that needs you.
private struct LimitsLivePanel: View {
    let model: FrameModel
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        LimitsLive(model: model) { page, now in
            LimitsPanel(page: page, now: now, selection: model.router.route.selection, actions: LimitsActions(close: {
                model.router.select(page.hero?.id)
                _ = chrome.closeOverlays()
            }))
        }
    }
}
