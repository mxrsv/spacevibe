import AppKit
import Foundation
import Observation

/// The Hooks page's own state while the frame shows it (AR3): the view state (pill, agent pick, select mode and ticks), the
/// open `All agents` menu and whether the panel's × closed the selection. The hero row, the filter row, the list card and the
/// panel are separate views the frame places, so they share this one object; there is one per `FrameModel`
/// (`FrameModel.pageState`), made the first time the page draws.
@MainActor
@Observable
final class HooksPageState {
    var view = HooksViewState()
    var isCLIMenuOpen = false
    /// The panel's × was pressed: nothing is selected until a row is picked, and the panel shows the task lists (mock
    /// `hooks-idle`).
    var isPanelClosed = false

    @ObservationIgnored private weak var model: FrameModel?

    init(model: FrameModel? = nil) {
        self.model = model
    }

    /// The page state of this frame's model.
    static func of(_ model: FrameModel) -> HooksPageState {
        model.pageState(HooksPageState.self) { HooksPageState(model: model) }
    }

    var router: FrameRouter? { model?.router }
    var search: FrameSearch? { model?.search }
    var store: FrameStore? { model?.store }

    /// The list as the store and this state stand.
    func list(now: Date = Date()) -> HooksListModel {
        guard let model else {
            return HooksListModel(world: FrameWorld(snapshot: FrameSnapshot(), now: now), loading: [], failed: [], failure: nil, view: view)
        }
        return HooksListModel.from(model.store, view: view, query: model.search.query, now: now)
    }

    // MARK: View state

    func filter(_ next: HooksFilter) { view = view.filtering(next) }

    func filter(cli: String?) {
        view = view.filtering(cli: cli)
        isCLIMenuOpen = false
    }

    func toggle(_ id: String) { view = view.toggling(id) }

    /// The header's Select / Done.
    func setSelecting(_ on: Bool) { view = view.selecting(on) }

    /// A row picked: its panel.
    func select(_ id: String?) {
        if id != nil { isPanelClosed = false }
        router?.select(id)
    }

    /// The panel's ×: nothing selected, the task lists show.
    func closePanel() {
        isPanelClosed = true
        router?.select(nil)
    }

    // MARK: Writes

    func isPending(_ control: String) -> Bool { model?.writes.isPending(control) ?? false }

    /// `Remove Hook` (the panel, a dead task row): at once, with Undo (Hooks never ask, every removal has Undo).
    func remove(_ row: HooksListRow) {
        guard let model, let write = HooksRemoval.write([row], registry: model.store.snapshot.registry) else { return }
        run(write, removing: [row.id])
    }

    /// `Remove All Dead` (the idle panel): every dead Hook the page may write, as one write and one Undo.
    func removeAllDead(_ rows: [HooksListRow]) {
        guard let model, let write = HooksRemoval.write(rows, registry: model.store.snapshot.registry, control: HooksRemoval.deadControl)
        else { return }
        run(write, removing: Set(rows.map(\.id)))
    }

    /// `Remove N Hooks` (the select-mode review): the ticked rows shown, as one write and one Undo; select mode ends once
    /// the core accepted it.
    func removeTicked(_ rows: [HooksListRow]) {
        guard let model, let write = HooksRemoval.write(rows, registry: model.store.snapshot.registry, control: HooksRemoval.selectedControl)
        else { return }
        run(write, removing: Set(rows.map(\.id))) { [weak self] in self?.setSelecting(false) }
    }

    /// Keep on a dead or never ran Hook (RD26): the same `findings.keep` Inbox's Keep writes, journaled, with Undo. The row
    /// stays as it is; Inbox no longer counts it.
    func keep(_ row: HooksListRow) {
        guard let model else { return }
        Task { await model.writes.perform(.keep(findingID: row.id, label: "Kept \(row.label). Inbox no longer counts it.")) }
    }

    /// Stop Keeping on a kept one.
    func unkeep(_ row: HooksListRow) {
        guard let model else { return }
        Task { await model.writes.perform(.unkeep(findingID: row.id, label: "\(row.label) counts in Inbox again.")) }
    }

    /// `Copy Command`: the whole command to the clipboard. Not a write, so no Undo; a command whose credentials the core
    /// masked says so (S-R3).
    func copyCommand(_ row: HooksListRow, toasts: ToastCenter) {
        copyToPasteboard(row.command)
        toasts.show(Self.copiedMessage(for: row.command))
    }

    static func copiedMessage(for command: String) -> String { ToastText.copiedCommand(command, plain: copiedToast) }

    /// Puts text on the pasteboard; a test replaces it so it never touches the real one.
    @ObservationIgnored var copyToPasteboard: (String) -> Void = { text in
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    static let copiedToast = "Copied to the clipboard"

    /// `Reveal in Finder`: the settings file the Hook lives in, selected in Finder. Nothing is opened or run (S-R4).
    func reveal(_ row: HooksListRow) {
        guard let file = row.row.hooks.first?.file else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: (file as NSString).expandingTildeInPath)])
    }

    private func run(_ write: FrameWrite, removing ids: Set<String>, accepted: (@MainActor () -> Void)? = nil) {
        guard let model else { return }
        Task { @MainActor in
            guard await model.writes.perform(write) else { return }
            // The rows are gone: their ticks and the selection on them go too.
            view = HooksViewState(filter: view.filter, cli: view.cli, isSelecting: view.isSelecting, ticked: view.ticked.subtracting(ids))
            if let selected = model.router.route.selection, ids.contains(selected) { model.router.select(nil) }
            accepted?()
        }
    }
}
