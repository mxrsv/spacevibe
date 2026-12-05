import SwiftUI

// The Activity parts of the dark mock that the shared set lacked (`src/pages/activity.mjs`; PT-R2): the two-line row of a
// session or a failed command, its state mark, and its pending form. Each reads tokens only; the page hands in the words.

/// The mark in a two-line row's 16 pt glyph column (`.gl`): a Lucide glyph in a state ink, the idle state's quiet dot, or
/// nothing (an ended session); the column stays either way, so the titles share one left edge.
enum RowStateMark: Hashable, Sendable {
    case glyph(FrameIcon, RowStateInk)
    case dot
    case none
}

/// The ink of a row's mark and state word (mock: green running, amber waiting, `ink2` a plain word, `ink3` a quiet one, red
/// a failed command's exit; D43 colour is state only).
enum RowStateInk: Hashable, Sendable {
    case ok, attention, critical, plain, quiet

    var color: Color {
        switch self {
        case .ok: ColorRole.stateOk
        case .attention: ColorRole.stateAttention
        case .critical: ColorRole.stateCritical
        case .plain: ColorRole.ink2
        case .quiet: ColorRole.ink3
        }
    }
}

/// The second line of a two-line row (`.sub`): a lead in `ink2` (the project), then after " · " an optional monospace
/// code part in `ink2` (the tool) and the rest in `ink3` (the tool's target, a reason). One line, cut with an ellipsis.
struct RowSubLine: Hashable, Sendable {
    var lead: String?
    var code: String?
    var text: String?

    /// The line as plain words, for the tooltip and VoiceOver.
    var plain: String {
        let rest = [code, text].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        return [lead, rest.isEmpty ? nil : rest].compactMap { $0 }.joined(separator: " · ")
    }
}

/// A two-line row's columns (`.ac .all li.s`, grid `16px 1fr auto`): the mark spanning both lines; line 1 the title (13,
/// 500 on the selected row; monospace 12 for a command; `ink3` for a quiet row) and at the right a 12 `ink3` tabular figure
/// (the age, "9 times"); line 2 the sub-line and at the right the state word (12/500 in its ink). Put it inside a
/// `ListRowSurface(height: .twoLine)`.
struct TwoLineRowColumns: View {
    let mark: RowStateMark
    var markHelp = ""
    let title: String
    var isMono = false
    /// An ended session: the title and the word in `ink3` at 400.
    var isQuiet = false
    let figure: String
    let sub: RowSubLine
    let word: String
    var wordInk: RowStateInk = .plain
    /// The word at 400 instead of 500 (idle, unmeasurable, ended).
    var isWordRegular = false

    @Environment(\.listRowLight) private var light

    var body: some View {
        HStack(spacing: SpaceRole.step12) {
            RowStateMarkView(mark: mark)
                .help(markHelp)
            VStack(alignment: .leading, spacing: FigureListRole.twoLineGap) {
                HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step12) {
                    Text(title)
                        .typeRole(isMono ? .mono : (light.isSelected && !isQuiet ? .bodyMedium : .bodyText))
                        .foregroundStyle(isQuiet ? ColorRole.ink3 : ColorRole.ink)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                    FigureText(figure, role: .quiet)
                        .foregroundStyle(ColorRole.ink3)
                        .lineLimit(1)
                        .fixedSize()
                }
                HStack(alignment: .firstTextBaseline, spacing: SpaceRole.step12) {
                    subText
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                    Text(word)
                        .typeRole(isWordRegular || isQuiet ? .quiet : .quietMedium)
                        .foregroundStyle(isQuiet ? ColorRole.ink3 : wordInk.color)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
    }

    private var subText: Text {
        var parts: [Text] = []
        if let lead = sub.lead { parts.append(Text(lead).typeRole(.quiet).foregroundStyle(ColorRole.ink2)) }
        var rest: Text?
        if let code = sub.code, !code.isEmpty {
            rest = Text(code).typeRole(.mono).foregroundStyle(ColorRole.ink2)
        }
        if let text = sub.text, !text.isEmpty {
            let words = Text(text).typeRole(.quiet).foregroundStyle(ColorRole.ink3)
            rest = rest.map { $0 + Text(" ").typeRole(.quiet) + words } ?? words
        }
        if let rest { parts.append(rest) }
        guard var line = parts.first else { return Text("") }
        for part in parts.dropFirst() {
            line = line + Text(" · ").typeRole(.quiet).foregroundStyle(ColorRole.ink3) + part
        }
        return line
    }
}

/// The mark of a two-line row in its 16 pt column.
struct RowStateMarkView: View {
    let mark: RowStateMark

    var body: some View {
        Group {
            switch mark {
            case .glyph(let icon, let ink):
                FrameGlyph(icon, side: SizeRole.icon16, ink: ink.color)
            case .dot:
                Circle().fill(ColorRole.ink3).opacity(FigureListRole.idleDotOpacity)
                    .frame(width: FigureListRole.idleDot, height: FigureListRole.idleDot)
            case .none:
                Color.clear
            }
        }
        .frame(width: FigureListRole.twoLineGlyphColumn, height: FigureListRole.twoLineGlyphColumn)
        .accessibilityHidden(true)
    }
}

/// A two-line row while the first read runs (`skRow`): a round glyph block, a title block over a sub-line block whose widths
/// cycle with `index`, an age block over a state block at the right.
struct TwoLineSkeletonColumns: View {
    let index: Int

    var body: some View {
        let titles = PendingRole.skeletonTwoLineTitleWidths, subs = PendingRole.skeletonTwoLineSubWidths
        let line = CornerRole.radius(PendingRole.skeletonLineCorner)
        HStack(spacing: SpaceRole.step12) {
            SkeletonBlock(width: FigureListRole.twoLineGlyphColumn, height: FigureListRole.twoLineGlyphColumn, corner: .radius(RadiusRole.step8))
            VStack(alignment: .leading, spacing: FigureListRole.twoLineGap + SpaceRole.step4) {
                HStack {
                    SkeletonBlock(width: titles[index % titles.count], height: PendingRole.skeletonLineHeight, corner: line)
                    Spacer(minLength: 0)
                    SkeletonBlock(width: PendingRole.skeletonAgeWidth, height: PendingRole.skeletonSmallHeight, corner: line)
                }
                HStack {
                    SkeletonBlock(width: subs[index % subs.count], height: PendingRole.skeletonSmallHeight, corner: line)
                    Spacer(minLength: 0)
                    SkeletonBlock(width: PendingRole.skeletonWordWidth, height: PendingRole.skeletonSmallHeight, corner: line)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading")
    }
}
