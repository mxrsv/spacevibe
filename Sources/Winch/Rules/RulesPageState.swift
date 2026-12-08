import AppKit
import Foundation
import Observation

/// The Add Rule sheet's draft (the mock's "not shown": type Tool or Tool(pattern), pick Allow, Ask or Deny, see the line
/// it writes, then write; Undo after).
struct RulesAddDraft: Equatable, Sendable {
    /// The file the sheet was opened for: the write goes there even if the page moved.
    let file: FrameScope
    var text = ""
    var verdict = CoreVerdict.ask
    /// The core's refusal (an invalid shape, a rule already in the file), shown under the field.
    var refusal: String?
    var isChecking = false
    /// `FrameRouter.revision` when it opened: another page or an outside route since closes it, so it never comes back.
    var routeRevision = 0
}

/// The Rules page's own state while the frame shows it (AR3): the pill, the agent pick, select mode and its ticks, whether the
/// panel was closed, the capability preview and the Add Rule sheet. The hero, the list, the header button and the panel are
/// separate views the frame places, so they share this one object, one per `FrameModel` (`FrameModel.pageState`). Every write
/// goes through `FrameWrites` (AR4) to the file the panel shows, which is the route's selection (`RulesFileRow.id`).
@MainActor
@Observable
final class RulesPageState {
    var view = RulesViewState()
    var isCLIMenuOpen = false
    /// The panel's × was pressed: nothing is selected and the panel lists the wide allows (`railIdle`) until a row is picked;
    /// the first-row rule (RD44) waits meanwhile.
    var isPanelClosed = false
    private(set) var preview: RulesPreviewRequest?
    var addDraft: RulesAddDraft?
    /// Verdict changes under way, by their write control: what each is writing.
    private(set) var changing: [String: CoreVerdict] = [:]
    /// Capability changes under way, by file and capability (`capabilityKey`): the verdict each is writing, for the cell's
    /// pending step (FE-L2).
    private(set) var capabilityChanging: [String: CoreVerdict] = [:]

    @ObservationIgnored private weak var model: FrameModel?
    /// Bumped by every preview request and file switch, so a preview that answers late is dropped.
    @ObservationIgnored private var previewEpoch = 0

    init(model: FrameModel? = nil) {
        self.model = model
    }

    static func of(_ model: FrameModel) -> RulesPageState {
        model.pageState(RulesPageState.self) { RulesPageState(model: model) }
    }

    var router: FrameRouter? { model?.router }
    var store: FrameStore? { model?.store }
    var search: FrameSearch? { model?.search }

    /// The file the panel shows: the route's selection; global when a read-only agent or nothing is selected.
    var file: FrameScope { RulesFileRow.file(id: model?.router.route.selection) ?? .global }

    func list(now: Date = Date()) -> RulesListModel? {
        guard let model else { return nil }
        return RulesListModel.from(model.store, view: view, selection: model.router.route.selection, query: model.search.query, now: now)
    }

    func isPending(_ control: String) -> Bool { model?.writes.isPending(control) ?? false }

    // MARK: View state

    /// A file or a read-only agent picked in the list. Another file drops the ticks and the preview.
    func select(_ id: String?) {
        if id != nil { isPanelClosed = false }
        if id != model?.router.route.selection {
            view.ticked = []
            closePreview()
        }
        model?.router.select(id)
    }

    /// The panel's ×: nothing selected, the wide allows show (`railIdle`).
    func closePanel() {
        isPanelClosed = true
        view.isSelecting = false
        view.ticked = []
        closePreview()
        model?.router.select(nil)
    }

    func filter(_ filter: RulesFileFilter) { view.filter = filter }

    /// The agent dropdown: nil is All agents.
    func scope(_ cli: String?) {
        isCLIMenuOpen = false
        view.cli = cli
    }

    /// The header's `Select` / `Done`: the panel's rules take a checkbox; leaving drops every tick.
    func setSelecting(_ on: Bool) {
        view.isSelecting = on
        view.ticked = []
    }

    func toggle(_ id: String) {
        if view.ticked.contains(id) { view.ticked.remove(id) } else { view.ticked.insert(id) }
    }

    // MARK: Capability preview

    /// A pick in a capability's dropdown. Nothing is written: `rules.preview` says what would change, the popover shows it.
    /// A same-value pick still previews: it reads "Nothing to change" and writes nothing.
    func requestPreview(_ row: RulesCapabilityRow, to verdict: CoreVerdict) {
        guard let model, row.isEditable, pendingCapability(row.id) == nil else { return }
        if let preview, preview.capability == row.id, preview.verdict == verdict, preview.file == file {
            closePreview()
            return
        }
        let request = RulesPreviewRequest(file: file, capability: row.id, verdict: verdict)
        preview = request
        previewEpoch += 1
        let epoch = previewEpoch
        Task { @MainActor in
            let phase: RulesPreviewRequest.Phase
            do { phase = .ready(try await model.writes.preview(request.capability, to: verdict, in: request.file)) } catch {
                phase = .failed(AppEnvironment.message(error))
            }
            guard epoch == previewEpoch, preview?.file == request.file else { return }
            preview?.phase = phase
        }
    }

    func closePreview() {
        previewEpoch += 1
        preview = nil
    }

    /// `Change to …` in the popover: `rules.setCapability` on the file the preview was made for. A preview that says
    /// "Nothing to change" writes nothing.
    func confirmPreview(_ row: RulesCapabilityRow, fileName: String) {
        guard let model, let request = preview, case .ready(let answer) = request.phase else { return }
        let text = RulesPreviewText(row: row, preview: answer, fileName: fileName)
        closePreview()
        guard !text.isNothing, request.file == file else { return }
        // Pending before this returns (`FrameWrites.start`): the cell shows the step it is moving to and takes no pick until
        // the write is done.
        let write = FrameWrite.setCapability(request.capability, to: request.verdict, in: request.file, label: text.doneLabel)
        guard let task = model.writes.start(write) else { return }
        let key = Self.capabilityKey(request.capability, in: request.file)
        capabilityChanging[key] = request.verdict
        Task { @MainActor in
            _ = await task.value
            capabilityChanging[key] = nil
        }
    }

    /// The verdict a pending change of `capability` in the file shown is writing; nil when none is pending.
    func pendingCapability(_ capability: CoreCapability) -> CoreVerdict? { capabilityChanging[Self.capabilityKey(capability, in: file)] }

    private static func capabilityKey(_ capability: CoreCapability, in file: FrameScope) -> String {
        "\(file.scope.rawValue):\(file.dir ?? ""):\(capability.rawValue)"
    }

    // MARK: Rule writes

    /// A rule's verdict dropdown, and `Change to Ask` on a wide allow: `rules.changeVerdict`, one Undo. While one change of a
    /// rule is pending its dropdown shows it (`pendingVerdict`) and a second pick starts nothing: the control is claimed before
    /// this returns (`FrameWrites.start`). `from` is the verdict the file holds now (the store), never the one the pressed view
    /// drew. `in` is the rule's file (the idle panel names any file); the shown file by default.
    func change(_ rule: CoreRule, to verdict: CoreVerdict, fileName: String, in target: FrameScope? = nil) {
        guard let model else { return }
        let file = target ?? file
        let current = Self.current(rule, in: model.store.snapshot.rules[file]) ?? rule
        guard current.verdict != verdict else { return }
        let write = FrameWrite.changeVerdict(current.rule, from: current.verdict, to: verdict, in: file,
                                             label: RulesWriteWording.changed(current, to: verdict, in: fileName))
        guard let task = model.writes.start(write) else { return }
        changing[write.control] = verdict
        Task { @MainActor in
            _ = await task.value
            changing[write.control] = nil
        }
    }

    /// The verdict a pending change of `rule` is writing, for its dropdown's pending step; nil when none is pending.
    func pendingVerdict(_ rule: CoreRule, in target: FrameScope? = nil) -> CoreVerdict? {
        changing[FrameWrite.verdictControl(rule.rule, in: target ?? file)]
    }

    /// The panel's `Change N Wide Allows to Ask`: every wide allow of the file shown, as one `rules.changeVerdicts` and one Undo.
    func changeWideToAsk(_ rules: [CoreRule], fileName: String) {
        guard let model, !rules.isEmpty else { return }
        let write = FrameWrite.changeVerdicts(rules, to: .ask, in: file, label: RulesWriteWording.changedWide(rules, in: fileName))
        _ = model.writes.start(write)
    }

    static func changeWideControl(_ file: FrameScope) -> String { "verdicts:\(file.scope.rawValue):\(file.dir ?? "")" }

    /// The rule as the store holds it now: the verdict a change starts from. The same verdict and text first (the core's
    /// id), so a hand-edited file that holds one text under two verdicts changes the entry the pressed row shows; by text
    /// only when that one is gone (the file changed under the page).
    static func current(_ rule: CoreRule, in snapshot: CoreRulesSnapshot?) -> CoreRule? {
        snapshot?.rules.first { $0.id == rule.id } ?? snapshot?.rules.first { $0.rule == rule.rule }
    }

    /// A rule row's remove button: `rules.removeMany` with one id, one Undo.
    func remove(_ rule: CoreRule, fileName: String) {
        removeSelected([rule], fileName: fileName)
    }

    /// `Remove N Rules` in select mode: the ticked rules shown, all of the one file shown, as one `rules.removeMany` and one
    /// Undo. The ticks go once the core accepted it.
    func removeSelected(_ rules: [CoreRule], fileName: String) {
        guard let model, !rules.isEmpty else { return }
        // The rows of these rules, by their row ids (the ticks), not the core's rule ids.
        let ids = Set((list()?.rows ?? []).filter { row in rules.contains(row.rule) }.map(\.id))
        let write = FrameWrite.removeRules(rules, in: file, label: RulesWriteWording.removed(rules, from: fileName))
        Task { @MainActor in
            guard await model.writes.perform(write) else { return }
            view.ticked.subtract(ids)
        }
    }

    static func removeControl(_ file: FrameScope) -> String { "removeRules:\(file.scope.rawValue):\(file.dir ?? "")" }

    // MARK: Add Rule

    func openAdd() {
        addDraft = RulesAddDraft(file: file, routeRevision: model?.router.revision ?? 0)
    }

    /// The sheet as the frame shows it: none once the route moved to another page or came from outside since it opened.
    var shownAddDraft: RulesAddDraft? {
        addDraft.flatMap { $0.routeRevision == (model?.router.revision ?? 0) ? $0 : nil }
    }

    /// The page left the screen: the capability preview, the menu and a sheet the route already hid close, so none comes
    /// back on the next visit. A sheet whose check or write runs stays until it answers (`closeAdd`).
    func pageLeft() {
        closePreview()
        isCLIMenuOpen = false
        if shownAddDraft == nil { closeAdd() }
    }

    func closeAdd() {
        guard addDraft?.isChecking != true else { return }
        addDraft = nil
    }

    /// The sheet's field. Ignored while the check or the write runs: the write sends the rule and verdict it was started
    /// with, so the sheet never shows one thing while another is written (CLICK-PATH Q-003); the field and the dial are
    /// disabled then too.
    func setAddText(_ text: String) {
        guard addDraft?.isChecking == false else { return }
        addDraft?.text = text
        addDraft?.refusal = nil
    }

    /// The sheet's dial; ignored while the check or the write runs, as `setAddText`.
    func setAddVerdict(_ verdict: CoreVerdict) {
        guard addDraft?.isChecking == false else { return }
        addDraft?.verdict = verdict
    }

    /// The sheet's `Add Rule`: `rules.check` first, then `rules.add` to the file the sheet was opened for. A refusal of
    /// either stays in the sheet, next to the field, and is announced; nothing is written.
    func submitAdd(fileName: String) {
        guard let model, var draft = addDraft, !draft.isChecking else { return }
        let rule = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rule.isEmpty else { return }
        draft.isChecking = true
        draft.refusal = nil
        addDraft = draft
        Task { @MainActor in
            var refusal: String?
            do {
                let check = try await model.writes.check(rule: rule)
                if !check.valid { refusal = check.message ?? RulesWriteWording.invalidRule }
            } catch {
                refusal = AppEnvironment.message(error)
            }
            if refusal == nil {
                let write = FrameWrite.addRule(rule, verdict: draft.verdict, in: draft.file, label: RulesWriteWording.added(rule, as: draft.verdict, in: fileName))
                let accepted = await model.writes.perform(write) { refusal = $0 }
                if accepted {
                    addDraft = nil
                    return
                }
            }
            addDraft?.isChecking = false
            addDraft?.refusal = refusal
            if let refusal { Self.announce(refusal) }
        }
    }

    /// A refusal shown in the sheet instead of a toast is still read out, at high priority (RD-R16 Announcements).
    private static func announce(_ text: String) {
        guard let window = NSApp?.keyWindow ?? NSApp?.mainWindow else { return }
        NSAccessibility.post(element: window, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }
}
