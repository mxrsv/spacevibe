import AppKit
import SwiftUI

/// A text role (DS-R2, values from the approved dark mock, PT-R1): one size, its line height, one weight, one face and its
/// tracking. New-frame views take a role with `.typeRole(_:)` and never build a font, set a weight or change letter-spacing
/// themselves (AR6; v5 roles stay in `SpaceVibeType`).
///
/// - Faces: Inter for all text (mock D23; replaces RD6's SF Pro), Inter with tabular figures for the digits of figures
///   (replaces RD6's SF Pro Rounded; `figures` gives any role its figure twin), the system monospace for paths, commands,
///   rule text and Hook labels. Only the digits and their signs (`FigureText.roundedCharacters`) take the figure face, so a
///   figure is drawn with `FigureText`; `.typeRole(_:)` alone sets plain Inter, whose prose keeps proportional digits (Inter's
///   `tnum` also widens the hyphen, `InterFont`).
/// - Sizes: the mock's seven, each with the line height of its `--lh-*` in `base.css`: hero 68/1 (44 below 700 high), title
///   25/1.2, figure 17/1.3, lead 15/1.3, body 14/1.4, small 13/1.4, caption 12/1.4. Every older role is remapped to the
///   nearest of the seven, so screens did not change.
/// - Line box: `.typeRole(_:)` gives single-line text its role's line height, as the mock's CSS `line-height` does.
/// - Weights: 400 and 500 only (mock D23). No accessor turns another role to 500, so a screen cannot.
/// - Tracking: only the hero (-.03em) and the page title (-.015em), as `base.css` has them; `.typeRole(_:)` applies it.
/// - Sizes are fixed points: the v5 Font size setting (`TypeScale`) does not move them.
/// - Names (AR6): the spec's `figure`, `title`, `body` and `caption` are v5 `SpaceVibeType` names with other values, so here
///   they are `windowFigure`, `pageTitle`, `bodyText` and `axisCaption`; `all` gives each role's spec name.
struct TypeRole: Hashable, Sendable {
    enum Face: Hashable, Sendable {
        case text, figures, mono
    }

    enum Weight: Hashable, Sendable {
        /// 400 and 500, nothing else (mock D23).
        case regular, medium

        var font: Font.Weight { self == .medium ? .medium : .regular }
        var nsFont: NSFont.Weight { self == .medium ? .medium : .regular }
        var inter: InterFont.Weight { self == .medium ? .medium : .regular }
    }

    let size: CGFloat
    /// The line box, like CSS `line-height`.
    let lineHeight: CGFloat
    let weight: Weight
    let face: Face
    /// Letter-spacing in em, like CSS `letter-spacing`.
    let trackingEm: CGFloat

    private init(size: CGFloat, lineHeight: CGFloat, weight: Weight, face: Face, trackingEm: CGFloat = 0) {
        self.size = size
        self.lineHeight = lineHeight
        self.weight = weight
        self.face = face
        self.trackingEm = trackingEm
    }

    /// The mock's seven sizes and their line heights (`--fs-*`, `--lh-*`).
    enum Scale {
        static let heroSize: CGFloat = 68
        static let heroCompactSize: CGFloat = 44
        static let titleSize: CGFloat = 25
        static let figureSize: CGFloat = 17
        static let leadSize: CGFloat = 15
        static let bodySize: CGFloat = 14
        static let smallSize: CGFloat = 13
        static let captionSize: CGFloat = 12
        static let sizes: [CGFloat] = [heroSize, titleSize, figureSize, leadSize, bodySize, smallSize, captionSize]
    }

    /// The page's one answer (`--fs-hero`, 68/1, -.03em).
    static let hero = TypeRole(size: Scale.heroSize, lineHeight: Scale.heroSize, weight: .medium, face: .figures, trackingEm: -0.03)
    /// The hero in a window under 700 high (`--fs-hero` override, mock S97; `FrameRole.compactBelowHeight`).
    static let heroCompact = TypeRole(size: Scale.heroCompactSize, lineHeight: Scale.heroCompactSize, weight: .medium, face: .figures,
                                      trackingEm: -0.03)
    /// A Window's share left: the title size, 25/1.2.
    static let windowFigure = TypeRole(size: Scale.titleSize, lineHeight: 30, weight: .medium, face: .figures)
    /// The page title, a state card's title (`--fs-title`, 25/1.2, -.015em).
    static let pageTitle = TypeRole(size: Scale.titleSize, lineHeight: 30, weight: .medium, face: .text, trackingEm: -0.015)
    /// Small tile figures, the panel's figures and the panel title (`--fs-figure`, 17/1.3).
    static let panelFigure = TypeRole(size: Scale.figureSize, lineHeight: 22.1, weight: .medium, face: .figures)
    /// The unit beside the hero's figure ("MB", "% left"), at 400: the lead size.
    static let heroUnit = TypeRole(size: Scale.leadSize, lineHeight: 19.5, weight: .regular, face: .text)
    /// The brand name, a list group head, the hook count (`--fs-lead`, 15/1.3, 500).
    static let leadText = TypeRole(size: Scale.leadSize, lineHeight: 19.5, weight: .medium, face: .text)
    /// Page text, the subtitle, the header button, the hero label (`--fs-body`, 14/1.4).
    static let pageText = TypeRole(size: Scale.bodySize, lineHeight: 19.6, weight: .regular, face: .text)
    /// List rows, pills, labels, notes, prose (`--fs-small`, 13/1.4).
    static let bodyText = TypeRole(size: Scale.smallSize, lineHeight: 18.2, weight: .regular, face: .text)
    /// `bodyText` at 500: a row's name, a small button's label, a card head.
    static let bodyMedium = TypeRole(size: Scale.smallSize, lineHeight: 18.2, weight: .medium, face: .text)
    /// Units, captions, stat labels, a tile's sub-line (`--fs-caption`, 12/1.4).
    static let quiet = TypeRole(size: Scale.captionSize, lineHeight: 16.8, weight: .regular, face: .text)
    /// `quiet` at 500: a badge, the rank tile's number.
    static let quietMedium = TypeRole(size: Scale.captionSize, lineHeight: 16.8, weight: .medium, face: .text)
    /// Chart axes, legends and tile captions: the caption size.
    static let axisCaption = TypeRole(size: Scale.captionSize, lineHeight: 16.8, weight: .regular, face: .text)
    /// Paths, commands, rule text, Hook labels: the system monospace at the caption size.
    static let mono = TypeRole(size: Scale.captionSize, lineHeight: 16.8, weight: .regular, face: .mono)
    /// A sidebar page label: the mock's nav item, body size at 500 (was 600, RD23; mock D23 has 400 and 500 only).
    static let sidebarLabel = TypeRole(size: Scale.bodySize, lineHeight: 19.6, weight: .medium, face: .text)

    /// Every role: its name here, the spec's name, the role. The specimen draws them, the tests walk them.
    static let all: [(name: String, specName: String, role: TypeRole)] = [
        ("hero", "hero", hero), ("heroCompact", "hero below 700", heroCompact), ("windowFigure", "figure", windowFigure),
        ("pageTitle", "title", pageTitle), ("panelFigure", "panel figure", panelFigure), ("heroUnit", "hero unit", heroUnit),
        ("leadText", "lead", leadText), ("pageText", "page body", pageText),
        ("bodyText", "body", bodyText), ("bodyMedium", "body 500", bodyMedium), ("quiet", "quiet", quiet),
        ("quietMedium", "quiet 500", quietMedium), ("axisCaption", "caption", axisCaption),
        ("mono", "mono", mono), ("sidebarLabel", "nav", sidebarLabel),
    ]

    /// The same role with the figure face (Inter, tabular figures), for a figure set in a text role. A mono role stays mono.
    var figures: TypeRole {
        face == .mono ? self : TypeRole(size: size, lineHeight: lineHeight, weight: weight, face: .figures, trackingEm: trackingEm)
    }

    /// The letter-spacing in points.
    var tracking: CGFloat { size * trackingEm }

    /// The face letters take: Inter (a figure's letters too, RD51), or the system monospace.
    var font: Font {
        face == .mono ? .system(size: size, weight: weight.font, design: .monospaced) : Font(ctFont(tabular: false))
    }

    /// The face a figure's digits take: Inter with tabular figures at the role's size and weight.
    var digitFont: Font { Font(ctFont(tabular: true)) }

    private func ctFont(tabular: Bool) -> CTFont { InterFont.font(weight.inter, size: size, tabular: tabular) }

    /// The AppKit font with the same face, for measuring (a figure role measures with its digits' tabular face).
    var nsFont: NSFont {
        switch face {
        case .text: return ctFont(tabular: false) as NSFont
        case .figures: return ctFont(tabular: true) as NSFont
        case .mono: return NSFont.monospacedSystemFont(ofSize: size, weight: weight.nsFont)
        }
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

    /// The hero and a Window's figure never wrap, and their face is taller than their line box (68 / 68 draws about 82):
    /// they take exactly `lineHeight`. Every other role takes at least `lineHeight`, so a single line fills its box and a
    /// wrapped one keeps its own height.
    var isSingleLine: Bool { self == .hero || self == .heroCompact || self == .windowFigure }
}

extension View {
    /// The role's font, line spacing and line box: a single line of text is `lineHeight` high (the mock's CSS `line-height`),
    /// centred like CSS half-leading. On a container the box is a minimum, so a row of one line takes it once and a nested
    /// role never adds to it. The colour comes from a `ColorRole`; the role's own tracking is the only letter-spacing.
    func typeRole(_ role: TypeRole) -> some View {
        font(role.font)
            .tracking(role.tracking)
            .lineSpacing(role.lineSpacing)
            .frame(minHeight: role.isSingleLine ? nil : role.lineHeight)
            .frame(height: role.isSingleLine ? role.lineHeight : nil)
    }
}

/// A figure (RD51, PT-R1): its digits and their signs in Inter with tabular figures, every other character in plain Inter, at
/// one role's size, weight and line box. "4.8M": `4.8` tabular, `M` plain; "Clear": all plain. Built from an
/// `AttributedString` whose digit runs carry the figure font, so the rest takes the role's own font from `.typeRole(_:)`. A
/// mono role keeps the monospace throughout.
struct FigureText: View {
    /// The characters the mock's `SVDigits` face covers (`unicode-range: U+0030-0039, U+0025, U+002E, U+002C, U+002B,
    /// U+2212`): the digits, `%`, `.`, `,`, `+` and the minus sign.
    static let roundedCharacters: Set<Character> = Set("0123456789%.,+\u{2212}")

    let value: String
    let role: TypeRole

    init(_ value: String, role: TypeRole) {
        self.value = value
        self.role = role
    }

    var body: some View {
        Text(Self.attributed(value, role: role)).typeRole(role)
    }

    /// The string with the figure font on each run of `roundedCharacters`. Pure, so the tests read the runs.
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
            let isDigit = roundedCharacters.contains(character)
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
    func typeRole(_ role: TypeRole) -> Text { font(role.font).tracking(role.tracking) }
}

// The right panel's and the state cards' text that the roles above do not hold (PT-R2, part C).
extension TypeRole {
    /// A panel title that is a command or a pattern: the system monospace at 14, 500, on the panel title's line.
    static let panelTitleMono = TypeRole(size: Scale.bodySize, lineHeight: 22.1, weight: .medium, face: .mono)
    /// Panel prose and a confirmation's consequence (`.prose`, `p.ov-why`): small 13 on a 1.55 line.
    static let panelProse = TypeRole(size: Scale.smallSize, lineHeight: 20.15, weight: .regular, face: .text)
    /// A path inside a sentence of small text (`.sf-card code`): the system monospace at 13.
    static let smallMono = TypeRole(size: Scale.smallSize, lineHeight: 18.2, weight: .regular, face: .mono)
}
