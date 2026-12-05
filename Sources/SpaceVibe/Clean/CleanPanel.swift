import SwiftUI

/// Clean's right panel (`detail()`, `review`, `reviewMix`, `railPending` in `src/pages/clean.mjs`): in select mode the review
/// (S101, S102); with a row selected its detail (C6 to C10); while the sizes are measured skeleton task rows. Failed, empty
/// or nothing selected: no panel, the list keeps its column (mock C12).
struct CleanPanel: View {
    let page: CleanPage
    let selection: String?
    let world: FrameWorld
    let now: Date
    let actions: CleanActions

    @Environment(\.isPanelSheet) private var isSheet
    @Environment(ToastCenter.self) private var toasts

    var body: some View {
        let actions = actions.using(toasts)
        switch page.phase {
        case .failed:
            Color.clear
        case .measuring:
            RightPanel(scrolls: true, isSheet: isSheet) {
                VStack(alignment: .leading, spacing: 0) {
                    PanelListHead(title: "Measuring")
                    PanelTaskList { ForEach(0..<3, id: \.self) { PanelSkeletonTaskRow(index: $0) } }
                }
            }
        case .ready, .moving:
            if page.isEmpty {
                Color.clear
            } else if page.isSelecting {
                CleanReviewPanel(page: page, review: CleanReview(page: page, world: world), actions: actions)
            } else if let row = page.row(selection) {
                CleanDetailPanel(page: page, row: row, world: world, now: now, actions: actions)
            } else {
                Color.clear
            }
        }
    }
}

// MARK: One row selected

private struct CleanDetailPanel: View {
    let page: CleanPage
    let row: CleanRowModel
    let world: FrameWorld
    let now: Date
    let actions: CleanActions

    @Environment(\.isPanelSheet) private var isSheet
    @Environment(FrameChrome.self) private var chrome

    var body: some View {
        let primary = CleanPanelFacts.primaryTitle(row, world: world)
        if primary != nil {
            RightPanel(scrolls: true, isSheet: isSheet) { sections } actions: { actionGroup(primary) }
        } else {
            // A read-only row has no action group (mock C8).
            RightPanel(scrolls: true, isSheet: isSheet) { sections }
        }
    }

    @ViewBuilder
    private var sections: some View {
        PanelTitleSection(icon: row.kind.icon, title: row.title, isCode: row.isMono,
                          subLine: CleanPanelFacts.subLine(row, world: world, now: now), close: close)
        if let prose = CleanPanelFacts.prose(row, world: world) { PanelProse(prose) }
        VStack(alignment: .leading, spacing: 0) {
            PanelStatsRow(stats: CleanPanelFacts.stats(row, world: world, now: now))
            if let head = CleanPanelFacts.placesHead(row) {
                let places = CleanPanelFacts.places(row, world: world)
                if !places.isEmpty {
                    PanelAgentHead(leading: head.0, trailing: head.1)
                    ForEach(places, id: \.cli) { place in
                        PanelAgentRow(name: place.name, source: .file(place.path)) {
                            AgentLogoTile(place.name, glyph: EquipFrame.glyph(CLIIdentity(id: place.cli, name: place.name)), presence: .installed)
                        }
                    }
                }
            }
            let buckets = CleanPanelFacts.buckets(row, world: world)
            if !buckets.isEmpty {
                PanelAgentHead(leading: "Older than", trailing: "Files · size")
                ForEach(buckets, id: \.days) { bucket in
                    PanelBucketRow(age: "\(bucket.days) days", files: bucket.files, share: bucket.share, size: bucket.size,
                                   isCurrent: bucket.isCurrent)
                }
            }
        }
        if let note = CleanPanelFacts.note(row, world: world) { PanelNote(text: note) }
    }

    private func close() {
        actions.closePanel()
        chrome.closeOverlays()
    }

    /// The filled button (S101) and, beside a lock held by sessions, "In Use by 1 Session" (C6); while this page's write
    /// runs, its progress and Cancel; Reveal in Finder at the right.
    @ViewBuilder
    private func actionGroup(_ primary: String?) -> some View {
        let running = page.phase == .moving
        PanelActionGroup {
            if running {
                CommandButton(CleanMoveBand.buttonTitle(actions.state.run.progress), icon: .trash, tone: .primary, isLoading: true) {}
                    .disabled(true)
                if page.moveBand?.canCancel == true {
                    CommandButton("Cancel") { actions.cancelMove() }
                        .disabled(page.moveBand?.isCancelling == true)
                }
            } else if let primary {
                CommandButton(primary, icon: .trash, tone: .primary, isLoading: actions.isWriting) { actions.clean(row: row) }
                    .disabled(!row.isOpen || actions.isWriting)
                    .help(row.isOpen ? primary : row.markerHelp.isEmpty ? "This item cannot move now" : row.markerHelp)
                if let inUse = CleanPanelFacts.inUseTitle(row) {
                    CommandButton(inUse, icon: .activity) { actions.openActivity(row) }
                }
            }
        } trailing: {
            if let path = CleanPanelFacts.revealPath(row, world: world) {
                CommandButton("Reveal in Finder", icon: .folderSimple, size: .icon) { actions.reveal(path) }
            }
        }
    }
}

// MARK: Select mode: the review

private struct CleanReviewPanel: View {
    let page: CleanPage
    let review: CleanReview
    let actions: CleanActions

    @Environment(\.isPanelSheet) private var isSheet

    var body: some View {
        RightPanel(scrolls: true, isSheet: isSheet) {
            PanelTitleSection(icon: nil, title: review.title, subLine: page.moveBand?.text ?? review.subLine)
            switch review.form {
            case .none:
                EmptyView()
            case .trash:
                VStack(alignment: .leading, spacing: 0) {
                    PanelStatsRow(stats: [stat("Moves to the Trash", review.trashBytes), stat("Stays", review.staysBytes)])
                    list(review.trash)
                }
            case .equipment:
                list(review.equipment)
            case .mixed:
                VStack(alignment: .leading, spacing: 0) {
                    PanelListHead(title: "To the macOS Trash", count: CleanReview.headCount(review.trash.count, bytes: review.trashBytes))
                    list(review.trash)
                }
                VStack(alignment: .leading, spacing: 0) {
                    PanelListHead(title: "Removed from the agents",
                                  count: CleanReview.headCount(review.equipment.count, bytes: review.equipmentBytes))
                    list(review.equipment)
                }
            }
            if let note = review.note { PanelNote(text: note) }
        } actions: {
            PanelActionGroup {
                if let band = page.moveBand {
                    CommandButton(CleanMoveBand.buttonTitle(actions.state.run.progress), icon: .trash, tone: .primary, isLoading: true) {}
                        .disabled(true)
                    CommandButton("Cancel") { actions.cancelReview() }
                        .disabled(!band.canCancel || band.isCancelling)
                } else {
                    CommandButton(review.buttonTitle, icon: .trash, tone: .primary, isLoading: actions.isWriting) { actions.remove() }
                        .disabled(review.form == .none || actions.isWriting)
                    CommandButton("Cancel") { actions.cancelReview() }
                        .disabled(actions.isWriting)
                }
            }
        }
    }

    private func stat(_ label: String, _ bytes: Int64) -> PanelStat {
        let parts = NumberWording.megabyteParts(bytes)
        return PanelStat(label: label, figure: parts.figure, unit: parts.unit)
    }

    private func list(_ items: [CleanReview.Item]) -> some View {
        PanelTaskList {
            ForEach(items) { item in
                PanelTaskRow(name: item.name) {
                    HStack(spacing: SpaceRole.step8) {
                        AgentLogoStrip(entries: item.agents.map {
                            AgentLogoStrip.Entry(name: $0.name, glyph: EquipFrame.glyph(CLIIdentity(id: $0.id, name: $0.name)), presence: .installed)
                        })
                        Text(item.line)
                    }
                } trailing: {
                    FigureText(item.size, role: .bodyText).foregroundStyle(ColorRole.ink2).lineLimit(1)
                    CommandButton("Take out of the selection", icon: .x, size: .icon) { actions.state.toggle(item.id) }
                        .disabled(page.phase == .moving)
                }
            }
        }
    }
}
