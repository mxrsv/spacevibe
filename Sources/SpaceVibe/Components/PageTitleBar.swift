import SwiftUI

/// The page's icon beside its title (`.kind-ic`, mock O7, D13): the page's Lucide icon at 18 in `ink` on a 32 pt raised tile
/// with an 8 radius. Icons stay neutral on every page (D39 4).
struct PageIconTile: View {
    let icon: FrameIcon

    var body: some View {
        FrameGlyph(icon, side: ChromeRole.pageIcon, ink: ColorRole.ink)
            .frame(width: ChromeRole.pageIconTileSide, height: ChromeRole.pageIconTileSide)
            .background(RoundedRectangle(cornerRadius: ChromeRole.pageIconTileCorner, style: .continuous).fill(ColorRole.raisedSurface))
            .accessibilityHidden(true)
    }
}

/// The header search (`.field`): 260 by 40 on the surface with a 1 pt line and a 10 radius, the search icon and the
/// placeholder "Search <page>" in `ink3`. `compact` (a window under `FrameRole.compactBelowWidth`, S94) folds it to a 40 pt
/// icon button that calls `onExpand`.
///
/// Keys: `focusRequest` changing moves the focus into the field (⌘F), and `focusOnAppear` does when the field replaces the
/// folded button; Esc clears the text, and on an empty field gives the focus up and calls `onLeave` (the frame hands it to
/// the page's list).
struct HeaderSearchBox: View {
    let placeholder: String
    @Binding var text: String
    var compact = false
    var face: ControlFace = .rest
    var focusRequest = 0
    var focusOnAppear = false
    var onExpand: () -> Void = {}
    var onLeave: () -> Void = {}
    /// A headless shot cannot draw an AppKit text field, so it draws the placeholder alone.
    @Environment(\.isShotRendering) private var isShot
    @FocusState private var focused: Bool

    var body: some View {
        if compact {
            Button(action: onExpand) {
                FrameGlyph(.magnifyingGlass, side: ChromeRole.searchIcon)
            }
            .buttonStyle(HeaderSearchIconStyle(face: face))
            .help(placeholder)
            .accessibilityLabel(placeholder)
            .frame(width: ChromeRole.headerSearchHeight)
        } else {
            SearchBoxBody(label: field, forced: face, height: ChromeRole.headerSearchHeight,
                          leading: ChromeRole.headerSearchInset, trailing: ChromeRole.headerSearchInset)
                .frame(width: ChromeRole.headerSearchWidth)
                .onChange(of: focusRequest) { focused = true }
                .onAppear { if focusOnAppear { focused = true } }
        }
    }

    private var field: some View {
        HStack(spacing: ChromeRole.searchGap) {
            FrameGlyph(.magnifyingGlass, side: ChromeRole.searchIcon)
            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text(placeholder).typeRole(.pageText).foregroundStyle(ColorRole.ink3).lineLimit(1)
                        .accessibilityHidden(true)
                }
                if !isShot {
                    TextField(placeholder, text: $text)
                        .textFieldStyle(.plain)
                        .typeRole(.pageText)
                        .foregroundStyle(ColorRole.ink)
                        .labelsHidden()
                        .focused($focused)
                        .focusEffectDisabled()
                        .onExitCommand { escape() }
                }
            }
        }
    }

    private func escape() {
        guard text.isEmpty else {
            text = ""
            return
        }
        focused = false
        onLeave()
    }
}

private struct HeaderSearchIconStyle: ButtonStyle {
    let face: ControlFace

    func makeBody(configuration: Configuration) -> some View {
        SearchBoxBody(label: configuration.label, rail: true, forced: face, pressed: configuration.isPressed,
                      height: ChromeRole.headerSearchHeight, leading: 0, trailing: 0)
            .pointerCursor()
    }
}

/// The page header (`.head`): 72 high with 16 above. Left: the page icon tile and the title 25/500 on a 32 line, the subtitle
/// 14 in `ink2` 4 below on a 20 line (one line, cut with an ellipsis). Right, 4 lower: `tools`, the header search and one
/// header button 8 apart. `short` (a window under `FrameRole.compactBelowHeight`, S97) hides the subtitle and makes the
/// header 56 high with 12 above.
struct PageTitleBar<Tools: View>: View {
    let icon: FrameIcon
    let title: String
    let subtitle: String
    var short = false
    @ViewBuilder let tools: () -> Tools

    init(icon: FrameIcon, title: String, subtitle: String, short: Bool = false, @ViewBuilder tools: @escaping () -> Tools) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.short = short
        self.tools = tools
    }

    /// The header's height and top padding at a window height.
    static func metrics(short: Bool) -> (height: CGFloat, top: CGFloat) {
        short ? (ChromeRole.headerHeightShort, ChromeRole.headerTopShort) : (ChromeRole.headerHeight, ChromeRole.headerTop)
    }

    var body: some View {
        let metrics = Self.metrics(short: short)
        HStack(alignment: .top, spacing: ChromeRole.headerGap) {
            VStack(alignment: .leading, spacing: ChromeRole.subtitleTop) {
                HStack(spacing: ChromeRole.titleGap) {
                    PageIconTile(icon: icon)
                    Text(title)
                        .typeRole(.pageTitle)
                        .foregroundStyle(ColorRole.ink)
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(height: ChromeRole.titleLineHeight)
                if !short {
                    Text(subtitle)
                        .typeRole(.pageText)
                        .foregroundStyle(ColorRole.ink2)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(height: ChromeRole.subtitleLineHeight)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: ChromeRole.headerToolsGap) { tools() }
                .padding(.top, ChromeRole.headerToolsTop)
                .fixedSize()
        }
        .padding(.top, metrics.top)
        .frame(height: metrics.height, alignment: .top)
    }
}
