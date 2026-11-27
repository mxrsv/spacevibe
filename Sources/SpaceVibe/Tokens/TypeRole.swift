import AppKit
import SwiftUI

/// A text role of the design-system spec (DS-R2): one size, its line height, one weight and one face. New-frame views take
/// a role with `.typeRole(_:)` and never build a font, set a weight or change letter-spacing themselves (AR6; v5 roles stay in
/// `SpaceVibeType`).
///
/// - Faces: Inter for text and for figures (ND23; one registration, `InterFont`, the same file and face lookup as v5), the
///   system monospace for paths, commands, rule text and Hook labels (NDS11). A figure (the hero, a Window's figure, counts in
///   tables and tiles, sizes, sidebar values; `figures` gives any role its figure twin) is Inter with tabular digits (`tnum`), so
///   a column of numbers lines up. Prose is not tabular: `tnum` also gives the hyphen a digit's width. Only the digits and their
///   signs (`FigureText.tabularCharacters`) take the tabular face: a letter in a figure ("Clear", "M", "left") keeps the
///   role's own font. So a figure is drawn with `FigureText`, which sets the tabular face on those runs; `.typeRole(_:)` alone
///   sets the role's face. Inter registers the first time any role asks for a font (`InterFont.font`), so no view of the frame
///   can draw before it, in a window, in the shot mode or in a test.
/// - Line box: `.typeRole(_:)` gives single-line text its role's line height, as the mock's CSS `line-height` does, so a
///   body line over a quiet line stacks 18 + 2 + 16.
/// - Weights: 400, and 500 only through the roles that carry it (`hero`, `windowFigure`, `pageTitle`, `bodyMedium`,
///   `quietMedium`); 600 exists only as `sidebarLabel` (RD23). No accessor turns another role to 500, so a screen cannot.
/// - Sizes are fixed points: the v5 Font size setting (`TypeScale`) does not move them.
/// - Names (AR6): the spec's `figure`, `title`, `body` and `caption` are v5 `SpaceVibeType` names with other values, so here
///   they are `windowFigure`, `pageTitle`, `bodyText` and `axisCaption`; `all` gives each role's spec name.
struct TypeRole: Hashable, Sendable {
    enum Face: Hashable, Sendable {
        /// Inter; Inter with tabular digits; the system monospace.
        case text, figures, mono
    }

    enum Weight: Hashable, Sendable {
        /// 400, 500, and 600 for sidebar labels only.
        case regular, medium, sidebarLabel

        var font: Font.Weight {
            switch self {
            case .regular: .regular
            case .medium: .medium
            case .sidebarLabel: .semibold
            }
        }

        var nsFont: NSFont.Weight {
            switch self {
            case .regular: .regular
            case .medium: .medium
            case .sidebarLabel: .semibold
            }
        }

        /// The Inter instance: 400, 500, 600.
        var inter: InterFont.Weight {
            switch self {
            case .regular: .regular
            case .medium: .medium
            case .sidebarLabel: .semibold
            }
        }
    }

    let size: CGFloat
    /// The line box, like CSS `line-height`.
    let lineHeight: CGFloat
    let weight: Weight
    let face: Face

    private init(size: CGFloat, lineHeight: CGFloat, weight: Weight, face: Face) {
        self.size = size
        self.lineHeight = lineHeight
        self.weight = weight
        self.face = face
    }

    /// The page's one answer.
    static let hero = TypeRole(size: 40, lineHeight: 44, weight: .medium, face: .figures)
    /// A Window's share left.
    static let windowFigure = TypeRole(size: 22, lineHeight: 26, weight: .medium, face: .figures)
    /// The page title, an empty state's title.
    static let pageTitle = TypeRole(size: 15, lineHeight: 20, weight: .medium, face: .text)
    /// The unit beside the hero's figure ("MB", "% left"): `pageTitle`'s size at 400, in Inter (the mock's `.hero .fg small`,
    /// `400 15px/20px`), so the unit reads quieter than the figure.
    static let heroUnit = TypeRole(size: 15, lineHeight: 20, weight: .regular, face: .text)
    /// Rows, buttons, names.
    static let bodyText = TypeRole(size: 13, lineHeight: 18, weight: .regular, face: .text)
    /// `bodyText` at 500 (DS-R2 "body 400, 500"): a row's name, a button's label, a group head.
    static let bodyMedium = TypeRole(size: 13, lineHeight: 18, weight: .medium, face: .text)
    /// Sub-lines, notes, sidebar values.
    static let quiet = TypeRole(size: 12, lineHeight: 16, weight: .regular, face: .text)
    /// `quiet` at 500, only where the mock sets 12 at 500 (owner 2026-11-21): a small button's label (`.rb`), a sidebar
    /// group head (`.sbg h6`), an inspector section head (`.in .sec>h5`), and the count beside a thin bar in a table cell
    /// (`.rc b`, the Hooks Runs cell; `.rch b`, the Sessions cell of Skills and Subagents, is the same block), which takes
    /// `.figures`. A zero count there stays `quiet` (`.rc b.z`).
    static let quietMedium = TypeRole(size: 12, lineHeight: 16, weight: .medium, face: .text)
    /// Chart axes, legends and tile captions only.
    static let axisCaption = TypeRole(size: 11, lineHeight: 14, weight: .regular, face: .text)
    /// Paths, commands, rule text, Hook labels.
    static let mono = TypeRole(size: 12, lineHeight: 16, weight: .regular, face: .mono)
    /// A sidebar page label: `bodyText` at 600, the one place that weight is used (RD23).
    static let sidebarLabel = TypeRole(size: 13, lineHeight: 18, weight: .sidebarLabel, face: .text)

    /// Every role: its name here, the spec's name, the role. In the spec's order; the specimen draws them, the tests walk them.
    static let all: [(name: String, specName: String, role: TypeRole)] = [
        ("hero", "hero", hero), ("heroUnit", "hero unit", heroUnit), ("windowFigure", "figure", windowFigure),
        ("pageTitle", "title", pageTitle),
        ("bodyText", "body", bodyText), ("bodyMedium", "body 500", bodyMedium), ("quiet", "quiet", quiet),
        ("quietMedium", "quiet 500", quietMedium), ("axisCaption", "caption", axisCaption),
        ("mono", "mono", mono), ("sidebarLabel", "body 600", sidebarLabel),
    ]

    /// The same role with tabular Inter digits, for a figure set in a text role (a count in a row, a size, a sidebar value).
    /// A mono role stays mono: paths and commands keep the system monospace.
    var figures: TypeRole {
        face == .mono ? self : TypeRole(size: size, lineHeight: lineHeight, weight: weight, face: .figures)
    }

    /// Inter at the role's size and weight, with or without tabular digits. Only for a role that is not mono.
    private func inter(tabular: Bool) -> CTFont {
        InterFont.font(weight.inter, size: size, tabular: tabular)
    }

    /// The face letters take: Inter (a figure role's letters too) or the system monospace.
    var font: Font {
        if face == .mono { return .system(size: size, weight: weight.font, design: .monospaced).monospacedDigit() }
        return Font(inter(tabular: face == .figures))
    }

    /// The face a figure's digits take: Inter with tabular digits at the role's size and weight.
    var digitFont: Font {
        if face == .mono { return .system(size: size, weight: weight.font, design: .monospaced).monospacedDigit() }
        return Font(inter(tabular: true))
    }

    /// The AppKit font with the same face, for measuring (a figure role measures with tabular Inter, its digits' face).
    var nsFont: NSFont {
        if face == .mono { return NSFont.monospacedSystemFont(ofSize: size, weight: weight.nsFont) }
        // A CTFont is toll-free bridged to NSFont.
        return inter(tabular: face == .figures) as NSFont
    }

    /// Ascent, descent and leading of the face at this size.
    var naturalLineHeight: CGFloat {
        let font = nsFont
        return font.ascender - font.descender + font.leading
    }

    /// What SwiftUI adds between lines so that every line takes `lineHeight`.
    var lineSpacing: CGFloat { max(0, lineHeight - naturalLineHeight) }

    /// Half the line box's leading, above the first line and below the last, so one line of text fills `lineHeight` as the
    /// mock's CSS draws it.
    var halfLeading: CGFloat { max(0, (lineHeight - naturalLineHeight) / 2) }

    /// The hero and a Window's figure never wrap, and their face is taller than their line box (40 / 44 draws 48): they take
    /// exactly `lineHeight`. Every other role takes at least `lineHeight`, so a single line fills its box and a wrapped one
    /// keeps its own height.
    var isSingleLine: Bool { self == .hero || self == .windowFigure }
}

extension View {
    /// The role's font, line spacing and line box: a single line of text is `lineHeight` high (the mock's CSS `line-height`),
    /// centred like CSS half-leading. On a container the box is a minimum, so a row of one line takes it once and a nested
    /// role never adds to it. The colour comes from a `ColorRole`; letter-spacing is never changed (RD-R5).
    func typeRole(_ role: TypeRole) -> some View {
        font(role.font)
            .lineSpacing(role.lineSpacing)
            .frame(minHeight: role.isSingleLine ? nil : role.lineHeight)
            .frame(height: role.isSingleLine ? role.lineHeight : nil)
    }
}

/// A figure (RD6, RD51): its digits and their signs in Inter with tabular digits, every other character in the role's own
/// font, at one role's size, weight and line box. "4.8M": `4.8` tabular, `M` the role's font; "Clear": all the role's font.
/// Built from an `AttributedString` whose digit runs carry the tabular font, so the rest takes the role's own font from
/// `.typeRole(_:)`. A mono role keeps the system monospace throughout.
struct FigureText: View {
    /// The characters the mock's `SVDigits` face covered (`unicode-range: U+0030-0039, U+0025, U+002E, U+002C, U+002B,
    /// U+2212`): the digits, `%`, `.`, `,`, `+` and the minus sign. They take the tabular face.
    static let tabularCharacters: Set<Character> = Set("0123456789%.,+\u{2212}")

    let value: String
    let role: TypeRole

    init(_ value: String, role: TypeRole) {
        self.value = value
        self.role = role
    }

    var body: some View {
        Text(Self.attributed(value, role: role)).typeRole(role)
    }

    /// The string with the tabular font on each run of `tabularCharacters`. Pure, so the tests read the runs.
    static func attributed(_ value: String, role: TypeRole) -> AttributedString {
        var result = AttributedString()
        var run = ""
        var runIsDigits = false
        func flush() {
            guard !run.isEmpty else { return }
            var piece = AttributedString(run)
            if runIsDigits && role.face != .mono { piece.font = role.digitFont }
            result.append(piece)
            run = ""
        }
        for character in value {
            let isDigit = tabularCharacters.contains(character)
            if isDigit != runIsDigits { flush() }
            runIsDigits = isDigit
            run.append(character)
        }
        flush()
        return result
    }
}

extension Text {
    /// The `Text`-returning form, for concatenation.
    func typeRole(_ role: TypeRole) -> Text { font(role.font) }
}
