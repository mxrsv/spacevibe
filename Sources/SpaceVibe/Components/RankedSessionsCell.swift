import SwiftUI

/// The Sessions end of a ranked Skills row (SP-R4, SP-R5; the mock's `.r-bar` and `b`): a thin meter scaled to the busiest
/// skill and the count after it, right-aligned in its own column. A skill with no session keeps the column and draws "0"
/// dimmed with no meter; one whose usage cannot be known draws an en dash, never 0 (RD-R10); a count still running is a still
/// skeleton. The row's name and the count dim together (the caller passes them `ink3`), this cell dims its own figure.
struct RankedSessionsCell: View {
    enum Value: Hashable, Sendable {
        /// `share` of the busiest skill, 0 to 1; `bright` is the green of the first three ranks, dim after.
        case count(Int, share: Double, bright: Bool)
        case zero
        case unknown
        case pending
    }

    /// An en dash: the count of a skill whose usage is unknown or unmeasurable.
    static let unknownText = "\u{2013}"

    let value: Value

    init(_ value: Value) { self.value = value }

    var body: some View {
        HStack(spacing: SpaceRole.step8) {
            switch value {
            case .count(let sessions, let share, let bright):
                ShareMeter(share: share, tone: bright ? .usage : .usageDim).frame(width: TableColumnWidth.rankedMeter)
                figure(NumberWording.compactCount(sessions), role: .quietMedium, ink: ColorRole.ink)
            case .zero:
                Color.clear.frame(width: TableColumnWidth.rankedMeter)
                figure(NumberWording.count(0), role: .quiet, ink: ColorRole.ink3)
            case .unknown:
                Color.clear.frame(width: TableColumnWidth.rankedMeter)
                figure(Self.unknownText, role: .quiet, ink: ColorRole.ink3)
            case .pending:
                SkeletonLine(.long)
            }
        }
        .frame(width: TableColumnWidth.rankedMeter + SpaceRole.step8 + TableColumnWidth.rankedCount, alignment: .leading)
        .help(Self.spoken(value))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sessions")
        .accessibilityValue(Self.spoken(value))
    }

    private func figure(_ text: String, role: TypeRole, ink: Color) -> some View {
        FigureText(text, role: role)
            .foregroundStyle(ink)
            .lineLimit(1)
            .frame(width: TableColumnWidth.rankedCount, alignment: .trailing)
    }

    /// The meter's share for `total` against the busiest skill's `top`: a sliver at least, so a small count still shows.
    static func share(total: Int, top: Int) -> Double {
        max(SessionsCell.minimumShare, Double(total) / Double(max(1, top)))
    }

    /// "67 sessions", "0 sessions", "Usage unknown", "Counting".
    static func spoken(_ value: Value) -> String {
        switch value {
        case .count(let n, _, _): NumberWording.plural(n, "session")
        case .zero: NumberWording.plural(0, "session")
        case .unknown: "Usage unknown"
        case .pending: "Counting"
        }
    }
}
