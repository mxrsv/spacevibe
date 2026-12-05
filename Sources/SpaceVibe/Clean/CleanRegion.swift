import SwiftUI

extension FramePageContent {
    /// The Clean region (PT-R4, the dark mock's `src/pages/clean.mjs`): `FrameRegions` hands it the frame's model; a shot
    /// passes `fixed` inputs and a prepared page state. The hero row, the list card and the panel are separate views the frame
    /// places (`CleanHeroRow`, `CleanListCard`, `CleanPanel`); all read one `CleanPage`. No filter row (mock C11).
    @MainActor
    static func clean(model: FrameModel, fixed: CleanInputs? = nil, state: CleanPageState? = nil) -> FramePageContent {
        let state = state ?? CleanPageState.of(model)
        let inputs = fixed ?? .live(model.store)
        let page = CleanPage(inputs, ticked: state.ticked, isSelecting: state.isSelecting, move: inputs.move ?? state.run.snapshot,
                             isWriting: model.writes.isPending(FrameWrite.cleanControl), query: model.search.query)
        let actions = CleanActions(model: model, state: state, page: page, world: inputs.world)
        let selection = fixed == nil ? model.router.route.selection : inputs.selection
        let failed = page.phase == .failed
        return FramePageContent(
            // The scan failed with nothing read before: the failed card alone (mock S74), as on Skills and Inbox.
            hero: failed ? nil : AnyView(CleanHeroRow(page: page)),
            searchItems: failed ? nil : "items",
            headerButton: AnyView(CleanSelectButton(page: page, actions: actions)),
            body: AnyView(CleanListCard(page: page, selection: selection, state: state, actions: actions, measuresOnOpen: fixed == nil)),
            inspector: AnyView(CleanPanel(page: page, selection: selection, world: inputs.world, now: inputs.now, actions: actions)),
            ownsPanel: true,
            // As `CleanPanel` decides: one row or the review, else nothing.
            panelIsIdle: !(page.phase == .ready || page.phase == .moving) || page.isEmpty
                || (!page.isSelecting && page.row(selection) == nil),
            overlayActions: nil,
            dialog: state.confirming.flatMap { $0.routeRevision == model.router.revision ? $0 : nil }.map { confirmation in
                FrameDialog(id: "clean.confirm", cancel: actions.cancelConfirmation) {
                    CleanConfirmationDialog(confirmation: confirmation, actions: actions)
                }
            })
    }
}

/// The removal that names its readers first (RD-R11; only at 3+ CLIs, where a file is shared), as the page's dialog over the
/// whole window (RD-R16). Confirming runs the whole press, logs and caches included.
struct CleanConfirmationDialog: View {
    let confirmation: CleanConfirmation
    let actions: CleanActions

    var body: some View {
        RemoveConfirmation(items: confirmation.items, isWorking: actions.isConfirming, cancel: actions.cancelConfirmation,
                           remove: { actions.confirm() })
    }
}

/// The header's button (`btn('listChecks', 'Select')` / `btn('check', 'Done')`, mock S32, S47): select mode on and off; below 1100 pt
/// with rows ticked, `Review N` (`FrameSelectButton`).
/// Disabled while the sizes are measured, when nothing is listed, and while a Clean write runs.
struct CleanSelectButton: View {
    let page: CleanPage
    let actions: CleanActions

    var body: some View {
        let selecting = page.isSelecting
        FrameSelectButton(isSelecting: selecting, ticked: page.ticked.count,
                          isDisabled: !(page.canSelect || selecting) || actions.isWriting,
                          selectHelp: "Tick items to clean several at once") { actions.toggleSelecting() }
    }
}
