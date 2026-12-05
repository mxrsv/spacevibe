import AppKit
import Foundation
import Testing
@testable import SpaceVibe

/// The design-system tokens (DS-R1 to DS-R9) hold the spec's values under names that never reuse a v5 token name with
/// another value (AR6). Contrast lives in `RoleContrastTests`.
@Suite("Design-system tokens: values and names")
struct RoleTokenTests {
    private typealias V = ColorRoleValues

    /// DS-R1's opaque roles by spec name, with the owner's 2026-11-21 contrast changes (`ink3` and `warn-bar` in light): dark, light, and the Increase Contrast pair where the spec gives one.
    /// Dark is the approved dark mock's (PT-R1, `system.md` section 1), which replaces RD9's Graphite and RD11's blue; light
    /// keeps DS-R1's (PT4: light is not drawn).
    private static let specOpaque: [String: (dark: UInt32, light: UInt32, increased: (UInt32, UInt32)?)] = [
        "canvas": (0x1B191A, 0xF4F4F5, nil), "group": (0x211F21, 0xFFFFFF, nil), "side": (0x1B191A, 0xE9E9EB, nil),
        "ink": (0xF4F2F3, 0x14171D, (0xFFFFFF, 0x14171D)), "ink2": (0xB6B3B5, 0x434955, nil), "ink3": (0x959294, 0x5C6270, (0xBCC1CA, 0x4E5462)),
        "faint": (0x2A282A, 0xC9CFDA, (0x6B717D, 0x8A909C)),
        "ok": (0x49DE80, 0x17784C, nil), "warn": (0xF2A94B, 0x8A6200, nil), "crit": (0xF5646A, 0xC42F1D, nil),
        "warn-bar": (0xF2A94B, 0xA37100, nil), "crit-bar": (0xF5646A, 0xD9402F, nil), "crit-ink": (0xFF8A7D, 0x9E1D0F, nil),
        "primary": (0x7256F6, 0x0B6FE4, nil), "on-primary": (0xFFFFFF, 0xFFFFFF, nil), "link": (0xAC9CFF, 0x0A64D0, nil),
        "clay": (0xE08463, 0xAD4A28, nil), "logo-codex": (0xE9E9ED, 0x2A2B30, nil),
        "c-skills": (0xA38BF5, 0x6A4FD8, nil), "c-subs": (0x7BDEE0, 0x178082, nil), "c-hooks": (0xCF84E0, 0x9A3FB0, nil),
        "c-rules": (0x9AA3B5, 0x586273, nil),
        "s-work": (0xE1B236, 0x9C7802, nil), "s-wait": (0xEB871B, 0xAF6005, nil), "s-done": (0x6FBE94, 0x27885D, nil),
    ]

    /// DS-R1's translucent roles, with the owner's 2026-11-21 Increase Contrast control fills: white (dark; black for `scrim`) and black (light) at these percentages, and the Increase
    /// Contrast pair. A nil dark share: the role's dark value is the dark mock's opaque one (`mockDarkOpaque`, PT-R1).
    private static let specTranslucent: [String: (dark: Double?, light: Double, increased: (Double, Double)?)] = [
        "hair": (nil, 9, nil), "alt": (3, 2, nil), "hover": (nil, 5, nil), "sel": (nil, 7, nil),
        "ctl": (nil, 5, (33.3, 42.0)), "ctl-h": (nil, 9, (38.0, 44.7)), "ctl-a": (nil, 13, (35.7, 47.5)), "scrim": (50, 30, nil),
    ]

    /// The dark mock's values (PT-R1, `system.md` section 1): the roles that were translucent in dark, and every role added
    /// for a mock token or fixed colour (light equals dark there, PT4).
    private static let mockDarkOpaque: [String: UInt32] = [
        "hair": 0x2F2C2E, "hover": 0x272527, "sel": 0x2A282A, "ctl": 0x211F21, "ctl-h": 0x2A282A, "ctl-a": 0x312F31,
        "knob off": 0xD0CDCF,
        "raised": 0x2A282A, "accent-hi": 0xAC9CFF, "line-2": 0x3B383A, "hover-line": 0x4A4749, "press": 0x312F31,
        "meter": 0x8A878A, "meter-hi": 0xB6B3B5, "rank 1 ink": 0xE6D584, "rank 1 fill": 0x2A1E02, "rank 2 ink": 0xC5C9D1,
        "rank 2 fill": 0x1D2027, "rank 3 ink": 0xC58853, "rank 3 fill": 0x261403, "selected row tile": 0x3A383A,
        "installed agent tile": 0x3D3A3C, "worth ring": 0x8672F0, "worth fill": 0x2B2543, "add dash": 0x6A58C9,
        "plain add dash": 0x6B686A, "checkbox border": 0x7A777A, "switch off track": 0x6E6B6D, "amber badge": 0x3E3122,
        "violet badge": 0x312D3E, "green badge": 0x27392E, "red badge": 0x3A2124, "note": 0x33291D, "active job tile": 0x25222C,
        "brand from": 0x8B6CFF, "brand to": 0x6247EA, "light close": 0xFF5F57, "light minimize": 0xFEBC2E, "light zoom": 0x28C840,
    ]

    private static func role(_ specName: String) -> ColorRoleValue? {
        V.all.first { $0.specName == specName }?.value
    }

    @Test("every opaque role holds DS-R1's values, Increase Contrast included")
    func opaqueValues() throws {
        for (name, spec) in Self.specOpaque.sorted(by: { $0.key < $1.key }) {
            let value = try #require(Self.role(name), "no role for \(name)")
            #expect(value.dark == .init(hex: spec.dark) && value.light == .init(hex: spec.light), "\(name)")
            let increased = spec.increased ?? (spec.dark, spec.light)
            #expect(value.darkIncreased == .init(hex: increased.0) && value.lightIncreased == .init(hex: increased.1), "\(name) IC")
        }
    }

    @Test("every translucent role is white or black at DS-R1's share, to the nearest 8-bit step")
    func translucentValues() throws {
        for (name, spec) in Self.specTranslucent.sorted(by: { $0.key < $1.key }) {
            let value = try #require(Self.role(name), "no role for \(name)")
            #expect(value.light.hex == 0x000000 && abs(value.light.alpha * 100 - spec.light) < 0.6, "\(name)")
            if let dark = spec.dark {
                #expect(value.dark.hex == (name == "scrim" ? 0x000000 : 0xFFFFFF) && abs(value.dark.alpha * 100 - dark) < 0.6, "\(name)")
            }
            if let increased = spec.increased {
                #expect(abs(value.darkIncreased.alpha * 100 - increased.0) < 0.6, "\(name) IC dark")
                #expect(abs(value.lightIncreased.alpha * 100 - increased.1) < 0.6, "\(name) IC light")
            }
        }
        // The Increase Contrast hairline is `faint`'s opaque grey.
        #expect(V.hairline.darkIncreased == V.faint.darkIncreased && V.hairline.lightIncreased == V.faint.lightIncreased)
    }

    @Test("the dark mock's colours (PT-R1): opaque, at the mock's hex; a role new with the mock is the same in light")
    func mockDarkValues() throws {
        let added: Set<String> = Set(Self.mockDarkOpaque.keys).subtracting(["hair", "hover", "sel", "ctl", "ctl-h", "ctl-a", "knob off"])
        for (name, hex) in Self.mockDarkOpaque.sorted(by: { $0.key < $1.key }) {
            let value = try #require(Self.role(name), "no role for \(name)")
            #expect(value.dark == .init(hex: hex), "\(name)")
            if added.contains(name) { #expect(value.light == value.dark && !value.changesWithIncreasedContrast, "\(name)") }
        }
        // The sheet scrim: `rgba(27,25,26,.62)`.
        #expect(V.sheetScrimFill.dark == .init(hex: 0x1B191A, alpha: 0.62))
    }

    @Test("the data steps are ink mixed into the group surface (RD-R8), with DS-R1's Increase Contrast greys")
    func dataSteps() {
        let shares: [(ColorRoleValue, Double, Double)] = [
            (V.data1, 0.08, 0.08), (V.data2, 0.16, 0.16), (V.data3, 0.28, 0.28), (V.data4, 0.38, 0.44), (V.dataBar, 0.55, 0.55),
        ]
        for (value, dark, light) in shares {
            #expect(value.dark.hex == ColorRoleValue.mixHex(V.ink.dark.hex, dark, V.groupSurface.dark.hex))
            #expect(value.light.hex == ColorRoleValue.mixHex(V.ink.light.hex, light, V.groupSurface.light.hex))
        }
        // The darkest dark step on the dark mock's ink and surface: `color-mix(in srgb, #F4F2F3 38%, #211F21)`.
        #expect(V.data4.dark.hex == 0x716F71)
        #expect(shares.map { $0.0.darkIncreased.hex } == [0x6B717D, 0x858B96, 0xA3A8B1, 0xC4C8CE, 0xE3E5E8])
        #expect(shares.map { $0.0.lightIncreased.hex } == [0x8A909C, 0x6E7480, 0x545A66, 0x3B404B, 0x22262E])
    }

    @Test("the primary's hover and pressed steps: the mock's in dark (mock S87), 8% and 16% black in light (RD-R9)")
    func primarySteps() {
        #expect(V.primaryActionHover.dark.hex == 0x6A4EF3 && V.primaryActionHover.light.hex == 0x0A66D2)
        #expect(V.primaryActionPressed.dark.hex == 0x5A3DE0 && V.primaryActionPressed.light.hex == 0x095DC0)
    }

    @Test("Increase Contrast changes exactly the rows DS-R1 marks")
    func increasedContrastRows() {
        let changed = Set(V.all.filter { $0.value.changesWithIncreasedContrast }.map(\.specName))
        // `ink` (and `ink on data-1`, which is `ink`) join in dark (white): the dark mock's `--text` misses 4.5:1 on the
        // Increase Contrast control fills.
        #expect(changed == ["ink", "ink3", "faint", "data-1", "data-2", "data-3", "data-4", "data-bar", "hair", "ctl", "ctl-h", "ctl-a",
                            "ink on data-1", "ink on data-2", "ink on data-3", "ink on data-4", "ink2 on data-1", "ink2 on data-2", "name on data-3",
                            "name on data-4", "zero count", "ink2 on ctl", "ink3 on ctl", "logo disc on data-1", "logo disc on data-2",
                            "off tile edge", "ctl edge (IC hair)", "chosen segment"])
    }

    @Test("the session inks are v5's, unchanged (SessionStateGlyph)")
    func sessionInks() {
        let pairs: [(ColorRoleValue, ColorValue)] = [
            (V.sessionWork, PaletteValue.sessionWorking), (V.sessionWait, PaletteValue.sessionWaiting),
            (V.sessionDone, PaletteValue.sessionDone),
        ]
        for (new, old) in pairs { #expect(new.dark.hex == old.dark && new.light.hex == old.light) }
    }

    @Test("the appearance resolves to the right variant, with Increase Contrast from the name or the setting")
    func variantResolution() {
        #expect(ColorRoleVariant(appearanceName: .darkAqua, systemIncreasesContrast: false) == .dark)
        #expect(ColorRoleVariant(appearanceName: .aqua, systemIncreasesContrast: false) == .light)
        #expect(ColorRoleVariant(appearanceName: .accessibilityHighContrastDarkAqua, systemIncreasesContrast: false) == .darkIncreased)
        #expect(ColorRoleVariant(appearanceName: .accessibilityHighContrastAqua, systemIncreasesContrast: false) == .lightIncreased)
        #expect(ColorRoleVariant(appearanceName: .darkAqua, systemIncreasesContrast: true) == .darkIncreased)
        #expect(ColorRoleVariant(appearanceName: .aqua, systemIncreasesContrast: true) == .lightIncreased)
        #expect(ColorRoleVariant(appearanceName: nil, systemIncreasesContrast: false) == .light)
    }

    @Test("type roles: the mock's seven Inter sizes and line heights, 400 and 500 only, tabular figures, system mono (PT-R1)")
    func typeRoles() {
        let roles = TypeRole.all
        #expect(TypeRole.Scale.sizes == [68, 25, 17, 15, 14, 13, 12])
        #expect(Set(roles.map(\.role.size)) == Set(TypeRole.Scale.sizes + [TypeRole.Scale.heroCompactSize]))
        let boxes = Dictionary(uniqueKeysWithValues: roles.map { ($0.specName, ($0.role.size, $0.role.lineHeight)) })
        #expect(boxes["hero"]! == (68, 68) && boxes["hero below 700"]! == (44, 44) && boxes["title"]! == (25, 30))
        #expect(boxes["panel figure"]! == (17, 22.1) && boxes["lead"]! == (15, 19.5) && boxes["page body"]! == (14, 19.6))
        #expect(boxes["body"]! == (13, 18.2) && boxes["quiet"]! == (12, 16.8) && boxes["caption"]! == (12, 16.8) && boxes["mono"]! == (12, 16.8))
        #expect(boxes["hero unit"]! == (15, 19.5) && TypeRole.heroUnit.weight == .regular && TypeRole.heroUnit.face == .text)
        #expect(roles.filter { $0.role.weight == .medium }.map(\.name)
            == ["hero", "heroCompact", "windowFigure", "pageTitle", "panelFigure", "leadText", "bodyMedium", "quietMedium", "sidebarLabel"])
        #expect(roles.filter { $0.role.face == .figures }.map(\.name) == ["hero", "heroCompact", "windowFigure", "panelFigure"])
        #expect(roles.filter { $0.role.face == .mono }.map(\.name) == ["mono"])
        // Tracking: the hero -.03em and the page title -.015em, as `base.css`; nothing else.
        #expect(roles.filter { $0.role.trackingEm != 0 }.map(\.name) == ["hero", "heroCompact", "pageTitle"])
        #expect(TypeRole.hero.trackingEm == -0.03 && TypeRole.pageTitle.trackingEm == -0.015)
        for (name, _, role) in roles {
            #expect(role.figures.weight == role.weight, "\(name)")
            #expect(role.figures.face == (role.face == .mono ? .mono : .figures), "\(name)")
            #expect(role.lineSpacing >= 0 && role.naturalLineHeight > role.size, "\(name)")
        }
        // Inter is the face of every role but mono; its figure face carries tabular figures.
        #expect(TypeRole.bodyText.nsFont.familyName?.hasPrefix("Inter") == true)
        #expect(TypeRole.hero.nsFont.familyName?.hasPrefix("Inter") == true)
        #expect(TypeRole.bodyText.nsFont.fontDescriptor.symbolicTraits.contains(.monoSpace) == false)
        #expect(TypeRole.mono.nsFont.fontDescriptor.symbolicTraits.contains(.monoSpace))
    }

    @Test("space, radius, sizes, meters, focus and opacity hold DS-R3 to DS-R7 and RD-R6, RD29")
    func layoutValues() {
        #expect(SpaceRole.steps == [2, 4, 6, 8, 12, 16, 20, 24, 32])
        #expect(SpaceRole.toolbarClearance(.glass) == 68 && SpaceRole.toolbarClearance(.solid) == 64)
        #expect(SpaceRole.titleBarClearance == 36 && SpaceRole.emptyStateTop == 72)
        #expect(InspectorWidth.standard.points == 308 && InspectorWidth.wide.points == 336)
        // The mock's `iw`: 336 where the inspector holds the CLI tile grid, 308 on every other page, at any width from 1100.
        #expect(FramePage.allCases.filter { $0.inspectorWidth == .wide } == [.inbox, .skills, .subagents])
        #expect(SpaceRole.inspectorOverlayBelowWindowWidth == 1100)
        #expect(RadiusRole.steps == [.radius(4), .radius(6), .radius(8), .radius(10), .radius(14), .capsule])
        #expect(RadiusRole.circle == .capsule)
        #expect(RadiusRole.sidebarCorner(.glass) == .radius(18) && RadiusRole.sidebarCorner(.solid) == .radius(0))
        #expect(SpaceRole.sidebarInset(.glass) == 8 && SpaceRole.sidebarInset(.solid) == 0)
        #expect(RadiusRole.groupCorner(.glass) == .radius(14) && RadiusRole.groupCorner(.solid) == .radius(10))
        #expect(RadiusRole.controlCorner(.glass) == .capsule && RadiusRole.controlCorner(.solid) == .radius(6))
        #expect(RadiusRole.popoverCorner(.glass) == .radius(14) && RadiusRole.popoverCorner(.solid) == .radius(10))
        #expect([SizeRole.controlRegular, SizeRole.controlSmall, SizeRole.controlMini, SizeRole.hitCell] == [32, 26, 20, 28])
        #expect(SizeRole.minimumHitTarget == 24 && SizeRole.tableRow == 48 && SizeRole.tableRowWrapped == 60 && SizeRole.listRow == 40)
        // The mock's control heights (mock D47).
        #expect(SizeRole.heights == [16, 20, 24, 32, 36, 40, 56])
        #expect([SizeRole.checkboxSide, SizeRole.agentTileSide, SizeRole.badgeHeight, SizeRole.pillHeight, SizeRole.smallButtonHeight,
                 SizeRole.navItemHeight, SizeRole.listRow, SizeRole.limitsRowHeight] == [16, 20, 24, 32, 32, 36, 40, 56])
        // A segmented control is a regular or small control; its segments sit 2 inside (DS-R5).
        #expect([SizeRole.segmentRegular, SizeRole.segmentSmall] == [28, 22] && SizeRole.segmentedInset == 2)
        #expect([SizeRole.meterRow, SizeRole.meterHero, SizeRole.meterProgress, SizeRole.paceTickWidth] == [4, 6, 3, 2])
        #expect(SizeRole.focusBar == 3)
        #expect(SizeRole.icons == [12, 14, 16, 20, 40] && SizeRole.logo16 == 16 && SizeRole.logo20 == 20)
        // RB-F3: the new frame's icon sizes are DS-R6's only; the badge glyph and the table head follow the scale.
        #expect(Set(SizeRole.Icon.allCases.map(\.points)) == Set(SizeRole.icons))
        #expect(SizeRole.icons.contains(BlockRole.toggleBadgeGlyph))
        #expect(TableColumnWidth.headerHeight == 28 && StrokeRole.hairline == 1)
        #expect(ShadowRole.floatRadius == 17 && ShadowRole.floatY == 6)
        #expect(OpacityRole.disabled == 0.55 && OpacityRole.dim == 0.55 && OpacityRole.ghost == 0.35)
        #expect(MotionRole.lift(reduceMotion: true) == 0 && MotionRole.lift(reduceMotion: false) == 1)
        #expect(MotionRole.scale(pressed: true, reduceMotion: true) == 1 && MotionRole.scale(pressed: true, reduceMotion: false) == 0.98)
    }

    @Test("RD51: a figure rounds its digits and their signs only; its letters keep the role's SF Pro")
    func figureDigitsOnly() {
        let runs = FigureText.attributed("4.8M left, 12%", role: .bodyText).runs.map { run in
            (String(FigureText.attributed("4.8M left, 12%", role: .bodyText)[run.range].characters), run.font)
        }
        #expect(runs.map(\.0) == ["4.8", "M left", ",", " ", "12%"])
        for (text, font) in runs {
            let digits = text.allSatisfy { FigureText.roundedCharacters.contains($0) }
            #expect((font != nil) == digits, "\(text)")
            if digits { #expect(font == TypeRole.bodyText.digitFont) }
        }
        // A word in a figure is all SF Pro; a path in mono keeps SF Mono throughout.
        #expect(FigureText.attributed("Clear", role: .hero).runs.allSatisfy { $0.font == nil })
        #expect(FigureText.attributed("v1.2.3", role: .mono).runs.allSatisfy { $0.font == nil })
        #expect(FigureText.roundedCharacters == Set("0123456789%.,+\u{2212}"))
    }

    @Test("typeRole gives single-line text its line box: at least the line height, the hero and a Window's figure exactly")
    func lineBoxes() {
        #expect(TypeRole.hero.isSingleLine && TypeRole.windowFigure.isSingleLine)
        #expect(TypeRole.all.filter { $0.role.isSingleLine }.map(\.name) == ["hero", "heroCompact", "windowFigure"])
        // The faces draw a line shorter than the box except the hero's (68 pt Inter draws taller than its 68 box).
        #expect(TypeRole.bodyText.naturalLineHeight < TypeRole.bodyText.lineHeight)
        #expect(TypeRole.hero.naturalLineHeight > TypeRole.hero.lineHeight)
    }

    // MARK: AR6 names

    private static var sources: URL { StyleBoundaryTests.appSources }

    /// The token names a file declares: every `static let`, `static var` and `static func`, comments skipped.
    private static func staticNames(in files: [String]) throws -> Set<String> {
        let expression = try NSRegularExpression(pattern: #"static (?:let|var|func) ([A-Za-z0-9_]+)"#)
        var names: Set<String> = []
        for file in files {
            let source = try String(contentsOf: sources.appendingPathComponent(file), encoding: .utf8)
            for line in source.split(separator: "\n") where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                let text = String(line)
                for match in expression.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                    names.insert((text as NSString).substring(with: match.range(at: 1)))
                }
            }
        }
        return names
    }

    /// v5's token files, and `TextTone`'s cases (a view writes `tone: .primary`, so those are token names too).
    static let v5TokenFiles = [
        "Tokens/Palette.swift", "Tokens/Metrics.swift", "Tokens/SpaceVibeType.swift", "Tokens/TypeScale.swift",
        "Tokens/InterFont.swift",
    ]
    static let v5TextTones = ["primary", "secondary", "tertiary", "accent", "onAccent", "inverse", "danger", "warn", "success", "claude", "codex"]
    static let newTokenFiles = ["Tokens/ColorRole.swift", "Tokens/TypeRole.swift", "Tokens/LayoutRole.swift"]

    @Test("no new token reuses a v5 token name with another value (AR6)")
    func namesDoNotReuseV5Names() throws {
        let v5 = try Self.staticNames(in: Self.v5TokenFiles).union(Self.v5TextTones)
        let new = try Self.staticNames(in: Self.newTokenFiles)
        #expect(v5.contains("bgPanel") && new.contains("groupSurface"), "read no names from the token sources")
        // Shared with the same value: the session ink of a done session (checked in `sessionInks`).
        let sameValue: Set<String> = ["sessionDone"]
        let reused = new.intersection(v5).subtracting(sameValue).sorted()
        #expect(reused.isEmpty, "new token names that are v5 names: \(reused). Rename the new one (AR6).")
        #expect(Set(TextTone.allCasesForNameCheck.map { "\($0)" }) == Set(Self.v5TextTones), "TextTone gained a case: add it here")
    }
}

private extension TextTone {
    /// Every case, for the name check; a new case fails to compile here until it is listed.
    static var allCasesForNameCheck: [TextTone] {
        let all: [TextTone] = [.primary, .secondary, .tertiary, .accent, .onAccent, .inverse, .danger, .warn, .success, .claude, .codex]
        for tone in all {
            switch tone {
            case .primary, .secondary, .tertiary, .accent, .onAccent, .inverse, .danger, .warn, .success, .claude, .codex: break
            }
        }
        return all
    }
}
