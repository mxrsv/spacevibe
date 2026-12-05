import SwiftUI

extension FramePageContent {
    /// The Clean region (RB-R5): `FrameRegions` hands it the frame's model; a shot passes `fixed` inputs and a prepared page
    /// state. No panel (RD-R14 retires the static Clean inspector); the header holds the one `Remove …`, the filter row Scan
    /// Again.
    @MainActor
    static func clean(model: FrameModel, fixed: CleanInputs? = nil, state: CleanPageState? = nil) -> FramePageContent {
        let state = state ?? CleanPageState.of(model)
        let inputs = fixed ?? .live(model.store)
        let page = CleanPage(inputs, ticked: state.ticked, move: inputs.move ?? state.run.snapshot,
                             isWriting: model.writes.isPending(FrameWrite.cleanControl))
        let actions = CleanActions(model: model, state: state, page: page, world: inputs.world)
        return FramePageContent(
            filters: AnyView(CleanFilterRow(page: page, isMeasuring: inputs.isMeasuring, actions: actions)),
            headerButton: page.primary == .hidden ? nil : AnyView(CleanRemoveButton(page: page, actions: actions)),
            body: AnyView(CleanList(page: page, state: state, actions: actions, measuresOnOpen: fixed == nil)),
            dialog: state.confirming.flatMap { $0.routeRevision == model.router.revision ? $0 : nil }.map { confirmation in
                FrameDialog(id: "clean.confirm", cancel: actions.cancelConfirmation) {
                    CleanConfirmationDialog(confirmation: confirmation, actions: actions)
                }
            })
    }
}

/// The removal that names its readers first (RD-R11; the mock's `rmConfirm`, only at 3+ CLIs where a file is shared), as the
/// page's dialog over the whole window (RD-R16). Confirming runs the whole selection, logs and caches included.
struct CleanConfirmationDialog: View {
    let confirmation: CleanConfirmation
    let actions: CleanActions

    var body: some View {
        RemoveConfirmation(items: confirmation.items, isWorking: actions.isConfirming, cancel: actions.cancelConfirmation,
                           remove: { actions.confirm() })
    }
}

/// The filter row: the mock draws none on Clean, but Scan Again needs a home now the toolbar is gone, so it sits at the row's
/// right edge as a small button.
struct CleanFilterRow: View {
    let page: CleanPage
    let isMeasuring: Bool
    let actions: CleanActions

    var body: some View {
        Spacer(minLength: 0)
        CleanScanAgainButton(page: page, isMeasuring: isMeasuring, actions: actions)
    }
}

/// Scan Again (the mock's `rescan`): `clean.scan` on demand, disabled while it measures or a move runs, with no spinner of
/// its own: the hero's `…`, the band's "Measuring…" and the header's `Measuring…` already show the scan.
struct CleanScanAgainButton: View {
    let page: CleanPage
    let isMeasuring: Bool
    let actions: CleanActions
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        CommandButton("Scan Again", icon: .arrowClockwise) { actions.using(toasts).scanAgain() }
            .disabled(!page.canScanAgain || isMeasuring)
    }
}

/// The header's `Remove …` (RD-R2): the trash glyph and the selected bytes or count, never primary (RD-R9); `Select` disabled
/// at zero (mock S47); `Measuring…` and `Moving 58%` disabled with their spinner.
struct CleanRemoveButton: View {
    let page: CleanPage
    let actions: CleanActions
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        let title = page.primary.title
        CommandButton(title, icon: page.primary.isLoading ? nil : page.primary.isEnabled ? .trash : .listChecks, size: .header,
                      isLoading: page.primary.isLoading) {
            actions.using(toasts).remove()
        }
        .disabled(!page.primary.isEnabled)
        .help(page.primary.isEnabled || page.primary.isLoading ? title : FrameHeaderButton.selectHelp)
    }
}
