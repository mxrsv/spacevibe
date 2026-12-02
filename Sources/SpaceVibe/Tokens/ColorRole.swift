import AppKit
import SwiftUI

/// Which of a colour role's four values is showing: the theme, and whether macOS Increase Contrast is on.
enum ColorRoleVariant: CaseIterable, Sendable {
    case dark, light, darkIncreased, lightIncreased

    var isDark: Bool { self == .dark || self == .darkIncreased }
    var isIncreased: Bool { self == .darkIncreased || self == .lightIncreased }

    init(dark: Bool, increased: Bool) {
        switch (dark, increased) {
        case (true, false): self = .dark
        case (false, false): self = .light
        case (true, true): self = .darkIncreased
        case (false, true): self = .lightIncreased
        }
    }

    /// The four appearance names AppKit resolves a dynamic colour against. With Increase Contrast on, macOS hands views the
    /// high-contrast twin of the theme.
    static let appearanceNames: [NSAppearance.Name] = [
        .darkAqua, .aqua, .accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua,
    ]

    /// The variant for the appearance a view is drawn in. `systemIncreasesContrast` also counts, because the shell fixes the
    /// theme by setting `NSApp.appearance` to plain `darkAqua` or `aqua` (`AppearanceStore`); reading the setting itself keeps
    /// Increase Contrast working under a fixed theme as well as under System.
    init(appearanceName: NSAppearance.Name?, systemIncreasesContrast: Bool) {
        let dark = appearanceName == .darkAqua || appearanceName == .accessibilityHighContrastDarkAqua
        let highContrastName = appearanceName == .accessibilityHighContrastDarkAqua || appearanceName == .accessibilityHighContrastAqua
        self.init(dark: dark, increased: highContrastName || systemIncreasesContrast)
    }
}

/// One colour role's value in each variant: sRGB `0xRRGGBB` and an alpha. `ColorRole` builds every colour from one of
/// these, and `RoleContrastTests` reads the same values, so a test checks the token and not a copy.
struct ColorRoleValue: Sendable, Equatable {
    struct Swatch: Sendable, Equatable {
        let hex: UInt32
        var alpha: Double = 1
    }

    let dark: Swatch
    let light: Swatch
    let darkIncreased: Swatch
    let lightIncreased: Swatch

    init(dark: Swatch, light: Swatch, darkIncreased: Swatch? = nil, lightIncreased: Swatch? = nil) {
        self.dark = dark
        self.light = light
        self.darkIncreased = darkIncreased ?? dark
        self.lightIncreased = lightIncreased ?? light
    }

    /// An opaque role; `increased` gives its Increase Contrast values (dark, light), otherwise it keeps its own.
    init(dark: UInt32, light: UInt32, increased: (dark: UInt32, light: UInt32)? = nil) {
        self.init(dark: Swatch(hex: dark), light: Swatch(hex: light),
                  darkIncreased: increased.map { Swatch(hex: $0.dark) }, lightIncreased: increased.map { Swatch(hex: $0.light) })
    }

    /// A translucent fill: white at `dark / 255` in dark, black at `light / 255` in light (the mock writes these as
    /// `#ffffff14`, `#00000017`). `increased` gives the Increase Contrast alphas the same way.
    static func translucent(dark: UInt8, light: UInt8, increased: (dark: UInt8, light: UInt8)? = nil) -> ColorRoleValue {
        func white(_ byte: UInt8) -> Swatch { Swatch(hex: 0xFFFFFF, alpha: Double(byte) / 255) }
        func black(_ byte: UInt8) -> Swatch { Swatch(hex: 0x000000, alpha: Double(byte) / 255) }
        return ColorRoleValue(dark: white(dark), light: black(light),
                              darkIncreased: increased.map { white($0.dark) }, lightIncreased: increased.map { black($0.light) })
    }

    /// `top` mixed into `bottom` at `share` (dark, light), like CSS `color-mix(in srgb, top share, bottom)`, rounded to 8 bits.
    /// Both must be opaque. `increased` replaces the result under Increase Contrast.
    static func mix(_ top: ColorRoleValue, share: (dark: Double, light: Double), into bottom: ColorRoleValue,
                    increased: (dark: UInt32, light: UInt32)? = nil) -> ColorRoleValue {
        ColorRoleValue(dark: mixHex(top.dark.hex, share.dark, bottom.dark.hex),
                       light: mixHex(top.light.hex, share.light, bottom.light.hex), increased: increased)
    }

    /// The same mix in every variant (the primary's hover and pressed steps).
    static func mix(_ top: UInt32, share: Double, into bottom: UInt32) -> ColorRoleValue {
        let hex = mixHex(top, share, bottom)
        return ColorRoleValue(dark: hex, light: hex)
    }

    static func mixHex(_ top: UInt32, _ share: Double, _ bottom: UInt32) -> UInt32 {
        func channel(_ shift: UInt32) -> UInt32 {
            let t = Double((top >> shift) & 0xFF), b = Double((bottom >> shift) & 0xFF)
            return UInt32((t * share + b * (1 - share)).rounded()) << shift
        }
        return channel(16) | channel(8) | channel(0)
    }

    func swatch(_ variant: ColorRoleVariant) -> Swatch {
        switch variant {
        case .dark: dark
        case .light: light
        case .darkIncreased: darkIncreased
        case .lightIncreased: lightIncreased
        }
    }

    /// True when Increase Contrast changes this role in either theme.
    var changesWithIncreasedContrast: Bool { darkIncreased != dark || lightIncreased != light }

    /// The colour views use: it follows the appearance the view is drawn in, Increase Contrast included.
    var color: Color {
        let value = self
        return Color(nsColor: NSColor(name: nil) { appearance in
            let name = appearance.bestMatch(from: ColorRoleVariant.appearanceNames)
            let variant = ColorRoleVariant(appearanceName: name, systemIncreasesContrast: Self.increasesContrast)
            return value.swatch(variant).nsColor
        })
    }

    /// Set only by the headless shots (`ShotRenderer`), to draw the Increase Contrast values: SwiftUI resolves a dynamic
    /// colour from the colour scheme alone, so the high-contrast appearance names never reach it in `ImageRenderer`.
    nonisolated(unsafe) static var shotIncreasesContrast = false

    /// Whether Increase Contrast values show: the system setting, or a shot that draws them.
    static var increasesContrast: Bool {
        shotIncreasesContrast || NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    }

    /// One variant, whatever the appearance: for the specimen, which shows every variant side by side.
    func color(_ variant: ColorRoleVariant) -> Color { Color(nsColor: swatch(variant).nsColor) }
}

extension ColorRoleValue.Swatch {
    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

/// The values behind `ColorRole`, one per role of the design-system spec (DS-R1,
/// `docs/specs/2026-11-21-spacevibe-design-system.md`), read from the reference mock's `src/style.css`.
///
/// Names (AR6): a role keeps its spec name unless that name is already a v5 token name with another value (`Palette`,
/// `TextTone`, `Rhythm`, `Metrics`); then it carries a longer name, and `specName` in `all` gives the spec's. So `ok` is
/// `stateOk`, `warn` `stateAttention`, `crit` `stateCritical`, `group` `groupSurface`, `side` `sidebarSurface`, `primary`
/// `primaryAction`, `hair` `hairline`, `hover` `hoverFill`, `sel` `selectionFill`, `scrim` `scrimFill`, and the category tones
/// (whose hues swap against v5's `catSkill`…`catRule`) are `toneSkills`…`toneRules`. `RoleTokenTests` checks the rule.
enum ColorRoleValues {
    // Surfaces (dark: the warm greys of the 2026-11-27 reference mock, `mocks/redesign-2026-11-27/src/base.css`; its sidebar has the
    // window's colour and a hairline separates them)
    /// The window.
    static let canvasSurface = ColorRoleValue(dark: 0x1B191A, light: 0xF4F4F5)
    /// Cards, the inspector, menus in Solid.
    static let groupSurface = ColorRoleValue(dark: 0x211F21, light: 0xFFFFFF)
    /// The Solid sidebar.
    static let sidebarSurface = ColorRoleValue(dark: 0x1B191A, light: 0xE9E9EB)
    /// A step above `groupSurface` (the mock's `--raised`): the chosen filter pill, a rank tile from 4, the selected ranked
    /// row. Opaque, so a label on it is judged against one ground; Increase Contrast keeps it (its own label inks lift).
    static let raisedSurface = ColorRoleValue(dark: 0x2A282A, light: 0xEDEEF0)

    // Text
    /// Dark was the mock's `#F4F2F3` first; `#F7F5F6` is the least lightness step (OKLCH, hue and chroma kept) at which the ink
    /// reads 4.5:1 on the hottest heat step (`data4`, itself a mix of the ink). Under Increase Contrast it is `#FEFCFD`, the least
    /// step at which it reads 4.5:1 on a control fill, a small segment under a hover or chosen fill, and the first heat step.
    static let ink = ColorRoleValue(dark: 0xF7F5F6, light: 0x14171D, increased: (0xFEFCFD, 0x14171D))
    static let ink2 = ColorRoleValue(dark: 0xB6B3B5, light: 0x434955)
    /// Light `#616775` until 2026-11-21: it read 4.18:1 as a hovered Solid sidebar item's value; OKLCH lightness lowered,
    /// hue and chroma kept, to the first value that reads 4.5:1 there.
    /// Dark was the mock's `#959294` first; `#9E9B9D` is the least lightness step (OKLCH, hue and chroma kept) at which it reads
    /// 4.5:1 on a selected row and on the first heat step.
    static let ink3 = ColorRoleValue(dark: 0x9E9B9D, light: 0x5C6270, increased: (0xBCC1CA, 0x4E5462))
    /// An empty track.
    static let faint = ColorRoleValue(dark: 0x3B383A, light: 0xC9CFDA, increased: (0x6B717D, 0x8A909C))

    // State only: text and glyphs, then the fills (meters, marks) that reach 3:1. `attentionBar` in light is the 3:1 amber
    // for small marks (RD-R16).
    static let stateOk = ColorRoleValue(dark: 0x49DE80, light: 0x17784C)
    static let stateAttention = ColorRoleValue(dark: 0xF2A94B, light: 0x8A6200)
    static let stateCritical = ColorRoleValue(dark: 0xF5646A, light: 0xC42F1D)
    /// Light `#B07E00` until 2026-11-21: it read 2.97:1 as the sidebar Inbox dot on the Solid sidebar; OKLCH lightness
    /// lowered, hue and chroma kept, until it reads 3:1 on the sidebar at rest, hovered and selected.
    static let attentionBar = ColorRoleValue(dark: 0xF2A94B, light: 0xA37100)
    static let criticalBar = ColorRoleValue(dark: 0xF5646A, light: 0xD9402F)
    /// Text on the destructive tint (`stateCritical` at `destructiveTintShare` over its ground).
    static let criticalInk = ColorRoleValue(dark: 0xFF8A7D, light: 0x9E1D0F)

    // The primary action (RD11, RD-R9): the one primary action of a surface, checkbox and switch on; flat, the same in both
    // themes (`#7256F6`, the 2026-11-27 mock's accent).
    static let primaryAction = ColorRoleValue(dark: 0x7256F6, light: 0x7256F6)
    /// One step darker, half way to pressed: the primary with 8% black. Until 2026-11-21 it was 14% white, which put the
    /// white label at 3.80:1; no lighter step reads 4.5:1 and still differs from rest (3% white: 4.56:1 but 1.05:1 from rest).
    static let primaryActionHover = ColorRoleValue.mix(0x000000, share: 0.08, into: 0x7256F6)
    /// One step darker: the primary with 16% black.
    static let primaryActionPressed = ColorRoleValue.mix(0x000000, share: 0.16, into: 0x7256F6)
    static let onPrimaryAction = ColorRoleValue(dark: 0xFFFFFF, light: 0xFFFFFF)
    static let link = ColorRoleValue(dark: 0xAC9CFF, light: 0x0A64D0)

    // The medals of ranks 1, 2 and 3 (the mock's `.r1`, `.r2`, `.r3`, D8): the fill and the ink on it. The same in both themes:
    // a medal is a gold, a silver and a bronze whatever the window looks like.
    static let rankGold = ColorRoleValue(dark: 0xE9B949, light: 0xE9B949)
    static let rankGoldInk = ColorRoleValue(dark: 0x2A1E02, light: 0x2A1E02)
    static let rankSilver = ColorRoleValue(dark: 0xC5C9D1, light: 0xC5C9D1)
    static let rankSilverInk = ColorRoleValue(dark: 0x1D2027, light: 0x1D2027)
    static let rankBronze = ColorRoleValue(dark: 0xC58853, light: 0xC58853)
    static let rankBronzeInk = ColorRoleValue(dark: 0x261403, light: 0x261403)

    // The fill of a usage meter (SP-R18, NDS8: green is for usage meters): bright on the first three ranks, dim after.
    static let usageBar = ColorRoleValue(dark: 0x49DE80, light: 0x17784C)
    static let usageBarDim = ColorRoleValue(dark: 0x378855, light: 0x2E8A5E)

    // The two CLI logos only
    static let logoClaude = ColorRoleValue(dark: 0xE08463, light: 0xAD4A28)
    static let logoCodex = ColorRoleValue(dark: 0xE9E9ED, light: 0x2A2B30)

    // One identity tone per category, icons only (RD12).
    static let toneSkills = ColorRoleValue(dark: 0xA38BF5, light: 0x6A4FD8)
    static let toneSubagents = ColorRoleValue(dark: 0x7BDEE0, light: 0x178082)
    static let toneHooks = ColorRoleValue(dark: 0xCF84E0, light: 0x9A3FB0)
    static let toneRules = ColorRoleValue(dark: 0x9AA3B5, light: 0x586273)

    // Session glyph inks (`SessionStateGlyph`, unchanged: the same values as v5's `sessionWorking`…`sessionDone`).
    static let sessionWork = ColorRoleValue(dark: 0xE1B236, light: 0x9C7802)
    static let sessionWait = ColorRoleValue(dark: 0xEB871B, light: 0xAF6005)
    static let sessionDone = ColorRoleValue(dark: 0x6FBE94, light: 0x27885D)

    // Data, never a state (RD-R8): `ink` mixed into `groupSurface`, dark 8/16/28/38/55%, light 8/16/28/44/55%. Increase
    // Contrast replaces each step with a grey that reaches 3:1 on `groupSurface`.
    static let data1 = ColorRoleValue.mix(ink, share: (0.08, 0.08), into: groupSurface, increased: (0x6B717D, 0x8A909C))
    static let data2 = ColorRoleValue.mix(ink, share: (0.16, 0.16), into: groupSurface, increased: (0x858B96, 0x6E7480))
    static let data3 = ColorRoleValue.mix(ink, share: (0.28, 0.28), into: groupSurface, increased: (0xA3A8B1, 0x545A66))
    static let data4 = ColorRoleValue.mix(ink, share: (0.38, 0.44), into: groupSurface, increased: (0xC4C8CE, 0x3B404B))
    static let dataBar = ColorRoleValue.mix(ink, share: (0.55, 0.55), into: groupSurface, increased: (0xE3E5E8, 0x22262E))

    // Text on a heat step (a CLI tile, RD-R12), so it reads 4.5:1 on every step in every variant. `dataInkN` for a count and
    // a name on the two strongest steps, `dataSecondaryInkN` for a name, `dataZeroInk` for a zero count (always on step 1).
    // Normal: `ink`, the mock's `ink2` on steps 1 and 2 (`ink` on 3 and 4), `ink3`. Under Increase Contrast the steps are
    // bright greys in dark and dark greys in light, so every tile text takes one ink per step: `ink` on step 1, the group
    // surface's colour on steps 2 to 4.
    private static func onHeat(_ normal: ColorRoleValue, increased: ColorRoleValue) -> ColorRoleValue {
        ColorRoleValue(dark: normal.dark, light: normal.light, darkIncreased: increased.darkIncreased, lightIncreased: increased.lightIncreased)
    }

    private static let heatInverse = ColorRoleValue(dark: groupSurface.dark, light: groupSurface.light,
                                                    darkIncreased: groupSurface.dark, lightIncreased: groupSurface.light)
    static let dataInk1 = ink
    static let dataInk2 = onHeat(ink, increased: heatInverse)
    static let dataInk3 = onHeat(ink, increased: heatInverse)
    static let dataInk4 = onHeat(ink, increased: heatInverse)
    static let dataSecondaryInk1 = onHeat(ink2, increased: ink)
    static let dataSecondaryInk2 = onHeat(ink2, increased: heatInverse)
    static let dataSecondaryInk3 = dataInk3
    static let dataSecondaryInk4 = dataInk4
    static let dataZeroInk = onHeat(ink3, increased: ink)

    // RD48: a CLI logo keeps 3:1 on its tile. Where the heat step under it would not give that (the two hottest steps, and
    // every step under Increase Contrast, whose greys sit near the logos' tones), the logo sits on a small disc of the group
    // surface, like the success check; elsewhere the disc is clear.
    private static let clearSwatch = ColorRoleValue.Swatch(hex: 0x000000, alpha: 0)
    private static let logoDiscWhereNeeded = ColorRoleValue(dark: groupSurface.dark, light: groupSurface.light)
    private static let logoDiscUnderIncreasedContrast = ColorRoleValue(dark: clearSwatch, light: clearSwatch,
                                                                       darkIncreased: groupSurface.dark, lightIncreased: groupSurface.light)
    static let tileLogoDisc1 = logoDiscUnderIncreasedContrast
    static let tileLogoDisc2 = logoDiscUnderIncreasedContrast
    static let tileLogoDisc3 = logoDiscWhereNeeded
    static let tileLogoDisc4 = logoDiscWhereNeeded
    /// The dashed edge of an Off tile (the mock's `ink3` at 55% over the group surface, as one opaque grey), `faint`'s 3:1
    /// grey under Increase Contrast.
    static let offTileEdge = ColorRoleValue.mix(ink3, share: (0.55, 0.55), into: groupSurface,
                                                increased: (faint.darkIncreased.hex, faint.lightIncreased.hex))

    // Lines and fills over a surface. Under Increase Contrast the hairline is `faint`'s opaque grey.
    static let hairline: ColorRoleValue = {
        let line = ColorRoleValue.translucent(dark: 0x14, light: 0x17)
        return ColorRoleValue(dark: line.dark, light: line.light, darkIncreased: faint.darkIncreased, lightIncreased: faint.lightIncreased)
    }()
    /// Zebra rows.
    static let zebraFill = ColorRoleValue.translucent(dark: 0x07, light: 0x06)
    static let hoverFill = ColorRoleValue.translucent(dark: 0x0F, light: 0x0D)
    /// The selected row, segment and sidebar item (neutral, never the primary).
    static let selectionFill = ColorRoleValue.translucent(dark: 0x17, light: 0x12)
    /// Control fills. Under Increase Contrast every fill reaches 3:1 on `groupSurface` and keeps `ink` at 4.5:1, which leaves
    /// a narrow band (dark white 0x54 to 0x61, light black 0x6A to 0x7A); pressed sits between rest and hover in dark and past
    /// hover in light, darker than hover in both. They also take a `hairline` edge. Labels on them use `controlSecondaryInk`
    /// and `controlQuietInk`, never `ink2` or `ink3`.
    static let controlFill = ColorRoleValue.translucent(dark: 0x17, light: 0x0D, increased: (0x55, 0x6B))
    static let controlHoverFill = ColorRoleValue.translucent(dark: 0x26, light: 0x17, increased: (0x61, 0x72))
    static let controlPressedFill = ColorRoleValue.translucent(dark: 0x33, light: 0x22, increased: (0x5B, 0x79))
    /// A secondary label and a placeholder on a control fill: `ink2` and `ink3`, and `ink` under Increase Contrast, where the
    /// fills are too strong for the quieter inks.
    /// Dark is its own value since the 2026-11-27 palette: `ink2`'s `#B6B3B5` reads 4.12:1 on a pressed small button, and
    /// `#BFBCBE` is the least lightness step (OKLCH, hue and chroma kept) that reads 4.5:1 on every control ground.
    static let controlSecondaryInk = ColorRoleValue(dark: .init(hex: 0xBFBCBE), light: ink2.light,
                                                    darkIncreased: ink.darkIncreased, lightIncreased: ink.lightIncreased)
    ///
    /// Light is `#5B616F`, one step darker than `ink3`'s `#5C6270` (RB-F3, DS2's least value change, hue kept): an unchosen
    /// segment's count on a hovered toolbar segment read 4.45:1 with `ink3`.
    /// Dark is its own value since the 2026-11-27 palette: `ink3`'s `#9E9B9D` reads 3.6:1 on a hovered toolbar control, and
    /// `#ADAAAC` is the least lightness step from the mock's `#959294` (OKLCH, hue and chroma kept) that reads 4.5:1 there and
    /// 3:1 as a mark on a pressed one.
    static let controlQuietInk = ColorRoleValue(dark: .init(hex: 0xADAAAC), light: .init(hex: 0x5B616F),
                                                darkIncreased: ink.darkIncreased, lightIncreased: ink.lightIncreased)
    /// The chosen segment of a segmented control: `selectionFill`, except dark under Increase Contrast, where `sel` over the
    /// strong control fill put `ink` at 4.32:1 on a chosen small segment; white at 7 % there (DS2's least value change, RB-F3)
    /// reads 4.51:1. Rows and the sidebar keep `selectionFill`.
    static let chosenSegmentFill = ColorRoleValue(dark: selectionFill.dark, light: selectionFill.light,
                                                  darkIncreased: .init(hex: 0xFFFFFF, alpha: Double(0x12) / 255),
                                                  lightIncreased: selectionFill.lightIncreased)
    /// The edge every control fill takes under Increase Contrast (DS-R1 "plus a `hair` outline"; the mock's
    /// `[data-contrast=more] .ctl, .rb, .seg, .age, .dial`), clear otherwise. Solid controls that always draw a hairline keep
    /// `hairline`, which is the same grey under Increase Contrast.
    static let controlEdge = ColorRoleValue(dark: clearSwatch, light: clearSwatch,
                                            darkIncreased: hairline.darkIncreased, lightIncreased: hairline.lightIncreased)
    /// The pending ring's track on the primary (the mock's `.spin` on `.pri`): white at 42 %.
    static let onPrimaryTrack = ColorRoleValue(dark: .init(hex: 0xFFFFFF, alpha: Double(0x6B) / 255),
                                               light: .init(hex: 0xFFFFFF, alpha: Double(0x6B) / 255))
    /// Behind sheets and alerts.
    static let scrimFill = ColorRoleValue(dark: .init(hex: 0x000000, alpha: Double(0x80) / 255),
                                          light: .init(hex: 0x000000, alpha: Double(0x4D) / 255))
    /// The one `float` shadow of in-content popovers in Solid (DS-R8; `ShadowRole` holds its geometry).
    static let floatShadow = ColorRoleValue(dark: .init(hex: 0x000000, alpha: Double(0xAA) / 255),
                                            light: .init(hex: 0x000000, alpha: Double(0xAA) / 255))
    /// The switch knob (the mock's `.swt::after`): white on the primary; off, `ink` in dark and white in light (design-system
    /// "Inferred": the light Off knob is white like every light control).
    static let switchKnobOn = onPrimaryAction
    static let switchKnobOff = ColorRoleValue(dark: ink.dark, light: .init(hex: 0xFFFFFF))
    /// Under the white Off knob in light only (`.swt:not(.on)::after` `0 1px 2px #0003`), so the knob still shows on the
    /// `faint` track, at the disabled opacity too; clear in dark.
    static let switchKnobOffShadow = ColorRoleValue(dark: clearSwatch, light: .init(hex: 0x000000, alpha: Double(0x33) / 255))

    /// The share of `stateCritical` in the destructive tint at rest, hovered and pressed, and in its 1 pt edge (the mock's
    /// `.dst` and `.rb.d`).
    static let destructiveTintShare = 0.15
    static let destructiveTintHoverShare = 0.26
    static let destructiveTintPressedShare = 0.34
    static let destructiveTintEdgeShare = 0.38

    /// The share of `sidebarSurface` laid over the sidebar's Glass, so labels stay readable on a bright or coloured desktop
    /// (the owner picked 0.6 by eye over 0, 0.35, 0.6 and 0.85 on 2026-11-23).
    static let sidebarGlassTintShare = 0.6

    /// Every role: its name here, the spec's name, its value. In the spec's order; the specimen draws them, the tests walk them.
    static let all: [(name: String, specName: String, value: ColorRoleValue)] = [
        ("canvasSurface", "canvas", canvasSurface), ("groupSurface", "group", groupSurface),
        ("sidebarSurface", "side", sidebarSurface), ("raisedSurface", "raised", raisedSurface), ("ink", "ink", ink), ("ink2", "ink2", ink2), ("ink3", "ink3", ink3),
        ("faint", "faint", faint), ("stateOk", "ok", stateOk), ("stateAttention", "warn", stateAttention),
        ("stateCritical", "crit", stateCritical), ("attentionBar", "warn-bar", attentionBar),
        ("criticalBar", "crit-bar", criticalBar), ("criticalInk", "crit-ink", criticalInk),
        ("primaryAction", "primary", primaryAction), ("primaryActionHover", "primary-h", primaryActionHover),
        ("primaryActionPressed", "primary-p", primaryActionPressed), ("onPrimaryAction", "on-primary", onPrimaryAction),
        ("link", "link", link), ("rankGold", "rank 1", rankGold), ("rankGoldInk", "ink on rank 1", rankGoldInk),
        ("rankSilver", "rank 2", rankSilver), ("rankSilverInk", "ink on rank 2", rankSilverInk), ("rankBronze", "rank 3", rankBronze),
        ("rankBronzeInk", "ink on rank 3", rankBronzeInk), ("usageBar", "usage bar", usageBar), ("usageBarDim", "usage bar dim", usageBarDim),
        ("logoClaude", "clay", logoClaude), ("logoCodex", "logo-codex", logoCodex),
        ("toneSkills", "c-skills", toneSkills), ("toneSubagents", "c-subs", toneSubagents),
        ("toneHooks", "c-hooks", toneHooks), ("toneRules", "c-rules", toneRules),
        ("sessionWork", "s-work", sessionWork), ("sessionWait", "s-wait", sessionWait), ("sessionDone", "s-done", sessionDone),
        ("data1", "data-1", data1), ("data2", "data-2", data2), ("data3", "data-3", data3), ("data4", "data-4", data4),
        ("dataBar", "data-bar", dataBar), ("dataInk1", "ink on data-1", dataInk1), ("dataInk2", "ink on data-2", dataInk2),
        ("dataInk3", "ink on data-3", dataInk3), ("dataInk4", "ink on data-4", dataInk4),
        ("dataSecondaryInk1", "ink2 on data-1", dataSecondaryInk1), ("dataSecondaryInk2", "ink2 on data-2", dataSecondaryInk2),
        ("dataSecondaryInk3", "name on data-3", dataSecondaryInk3), ("dataSecondaryInk4", "name on data-4", dataSecondaryInk4),
        ("dataZeroInk", "zero count", dataZeroInk), ("tileLogoDisc1", "logo disc on data-1", tileLogoDisc1),
        ("tileLogoDisc2", "logo disc on data-2", tileLogoDisc2), ("tileLogoDisc3", "logo disc on data-3", tileLogoDisc3),
        ("tileLogoDisc4", "logo disc on data-4", tileLogoDisc4), ("offTileEdge", "off tile edge", offTileEdge),
        ("hairline", "hair", hairline), ("zebraFill", "alt", zebraFill),
        ("hoverFill", "hover", hoverFill), ("selectionFill", "sel", selectionFill), ("controlFill", "ctl", controlFill),
        ("controlHoverFill", "ctl-h", controlHoverFill), ("controlPressedFill", "ctl-a", controlPressedFill),
        ("controlSecondaryInk", "ink2 on ctl", controlSecondaryInk), ("controlQuietInk", "ink3 on ctl", controlQuietInk),
        ("controlEdge", "ctl edge (IC hair)", controlEdge), ("chosenSegmentFill", "chosen segment", chosenSegmentFill), ("onPrimaryTrack", "spin track on primary", onPrimaryTrack),
        ("scrimFill", "scrim", scrimFill), ("floatShadow", "sh-float", floatShadow), ("switchKnobOn", "knob on", switchKnobOn),
        ("switchKnobOff", "knob off", switchKnobOff), ("switchKnobOffShadow", "knob off shadow", switchKnobOffShadow),
    ]
}

/// The colours new-frame views use (AR6: beside v5's `Palette`, never mixed with it). Each one follows the window's
/// appearance and Increase Contrast, so a view never branches on theme or contrast. Values live in `ColorRoleValues`.
enum ColorRole {
    static let canvasSurface = ColorRoleValues.canvasSurface.color
    static let groupSurface = ColorRoleValues.groupSurface.color
    static let sidebarSurface = ColorRoleValues.sidebarSurface.color
    static let raisedSurface = ColorRoleValues.raisedSurface.color
    static let ink = ColorRoleValues.ink.color
    static let ink2 = ColorRoleValues.ink2.color
    static let ink3 = ColorRoleValues.ink3.color
    static let faint = ColorRoleValues.faint.color
    static let stateOk = ColorRoleValues.stateOk.color
    static let stateAttention = ColorRoleValues.stateAttention.color
    static let stateCritical = ColorRoleValues.stateCritical.color
    static let attentionBar = ColorRoleValues.attentionBar.color
    static let criticalBar = ColorRoleValues.criticalBar.color
    static let criticalInk = ColorRoleValues.criticalInk.color
    static let primaryAction = ColorRoleValues.primaryAction.color
    static let primaryActionHover = ColorRoleValues.primaryActionHover.color
    static let primaryActionPressed = ColorRoleValues.primaryActionPressed.color
    static let onPrimaryAction = ColorRoleValues.onPrimaryAction.color
    static let link = ColorRoleValues.link.color
    static let rankGold = ColorRoleValues.rankGold.color
    static let rankGoldInk = ColorRoleValues.rankGoldInk.color
    static let rankSilver = ColorRoleValues.rankSilver.color
    static let rankSilverInk = ColorRoleValues.rankSilverInk.color
    static let rankBronze = ColorRoleValues.rankBronze.color
    static let rankBronzeInk = ColorRoleValues.rankBronzeInk.color
    static let usageBar = ColorRoleValues.usageBar.color
    static let usageBarDim = ColorRoleValues.usageBarDim.color
    static let logoClaude = ColorRoleValues.logoClaude.color
    static let logoCodex = ColorRoleValues.logoCodex.color
    static let toneSkills = ColorRoleValues.toneSkills.color
    static let toneSubagents = ColorRoleValues.toneSubagents.color
    static let toneHooks = ColorRoleValues.toneHooks.color
    static let toneRules = ColorRoleValues.toneRules.color
    static let sessionWork = ColorRoleValues.sessionWork.color
    static let sessionWait = ColorRoleValues.sessionWait.color
    static let sessionDone = ColorRoleValues.sessionDone.color
    static let data1 = ColorRoleValues.data1.color
    static let data2 = ColorRoleValues.data2.color
    static let data3 = ColorRoleValues.data3.color
    static let data4 = ColorRoleValues.data4.color
    static let dataBar = ColorRoleValues.dataBar.color
    static let dataInk1 = ColorRoleValues.dataInk1.color
    static let dataInk2 = ColorRoleValues.dataInk2.color
    static let dataInk3 = ColorRoleValues.dataInk3.color
    static let dataInk4 = ColorRoleValues.dataInk4.color
    static let dataSecondaryInk1 = ColorRoleValues.dataSecondaryInk1.color
    static let dataSecondaryInk2 = ColorRoleValues.dataSecondaryInk2.color
    static let dataSecondaryInk3 = ColorRoleValues.dataSecondaryInk3.color
    static let dataSecondaryInk4 = ColorRoleValues.dataSecondaryInk4.color
    static let dataZeroInk = ColorRoleValues.dataZeroInk.color
    static let tileLogoDisc1 = ColorRoleValues.tileLogoDisc1.color
    static let tileLogoDisc2 = ColorRoleValues.tileLogoDisc2.color
    static let tileLogoDisc3 = ColorRoleValues.tileLogoDisc3.color
    static let tileLogoDisc4 = ColorRoleValues.tileLogoDisc4.color
    static let offTileEdge = ColorRoleValues.offTileEdge.color
    static let hairline = ColorRoleValues.hairline.color
    static let zebraFill = ColorRoleValues.zebraFill.color
    static let hoverFill = ColorRoleValues.hoverFill.color
    static let selectionFill = ColorRoleValues.selectionFill.color
    static let controlFill = ColorRoleValues.controlFill.color
    static let controlHoverFill = ColorRoleValues.controlHoverFill.color
    static let controlPressedFill = ColorRoleValues.controlPressedFill.color
    static let controlSecondaryInk = ColorRoleValues.controlSecondaryInk.color
    static let controlQuietInk = ColorRoleValues.controlQuietInk.color
    static let controlEdge = ColorRoleValues.controlEdge.color
    static let chosenSegmentFill = ColorRoleValues.chosenSegmentFill.color
    static let onPrimaryTrack = ColorRoleValues.onPrimaryTrack.color
    static let scrimFill = ColorRoleValues.scrimFill.color
    static let floatShadow = ColorRoleValues.floatShadow.color
    static let switchKnobOn = ColorRoleValues.switchKnobOn.color
    static let switchKnobOff = ColorRoleValues.switchKnobOff.color
    static let switchKnobOffShadow = ColorRoleValues.switchKnobOffShadow.color
    /// The destructive button's ground and edge: `stateCritical` at its share, over whatever surface the button sits on.
    static let sidebarGlassTint = sidebarSurface.opacity(ColorRoleValues.sidebarGlassTintShare)
    static let destructiveTint = stateCritical.opacity(ColorRoleValues.destructiveTintShare)
    static let destructiveTintHover = stateCritical.opacity(ColorRoleValues.destructiveTintHoverShare)
    static let destructiveTintPressed = stateCritical.opacity(ColorRoleValues.destructiveTintPressedShare)
    static let destructiveTintEdge = stateCritical.opacity(ColorRoleValues.destructiveTintEdgeShare)
}
