import AppKit
import Foundation
import SwiftUI
import Testing
@testable import SpaceVibe

/// RB-F4 and PT-R3, page switching holds still in the dark skeleton: the sidebar, the main column's padding and the header
/// keep their place when the page changes, only the split differs by page, the first render of a new page already has that
/// page's panel, and the traffic lights sit in the sidebar's light row.
@Suite("Frame page switching")
@MainActor
struct FramePageSwitchTests {
    private static let widths: [CGFloat] = [1000, 1280, 1440, 1600]

    /// The layout of every page as the frame draws it after the page settled, in a 900 pt high window.
    private static func settled(_ page: FramePage, width: CGFloat, sidebarHidden: Bool, height: CGFloat = 900) -> FrameRegionLayout {
        let chrome = FrameChrome(page: page)
        chrome.setWindowWidth(width)
        chrome.setWindowHeight(height)
        chrome.isSidebarHidden = sidebarHidden
        chrome.pageHasInspector = page.hasInspector
        return chrome.layout(on: page, hasInspector: page.hasInspector)
    }

    @Test("the sidebar, the main column's padding and its width are the same on every page")
    func sharedChromeHoldsStill() {
        for width in Self.widths {
            for hidden in [false, true] {
                let layouts = FramePage.allCases.map { Self.settled($0, width: width, sidebarHidden: hidden) }
                #expect(Set(layouts.map(\.sidebarWidth)).count == 1, "sidebar, \(width)")
                #expect(Set(layouts.map(\.mainPadding)).count == 1, "main padding, \(width)")
                #expect(Set(layouts.map(\.mainColumnWidth)).count == 1, "main column, \(width)")
            }
        }
    }

    @Test("the skeleton's steps: 240 sidebar and 32 padding from 1360, the 76 rail and 24 below or while collapsed (S92)")
    func skeletonSteps() {
        let wide = Self.settled(.skills, width: 1440, sidebarHidden: false)
        #expect(!wide.isRail && wide.sidebarWidth == 240 && wide.mainPadding == 32)
        // The mock's inner left edge of the header: 240 + 32 = 272 at 1440.
        #expect(wide.sidebarWidth + wide.mainPadding == 272)
        #expect(wide.mainColumnWidth == CGFloat(1136), "1440 less 240 and 2 × 32")
        let narrow = Self.settled(.skills, width: 1280, sidebarHidden: false)
        #expect(narrow.isRail && narrow.sidebarWidth == 76 && narrow.mainPadding == 24)
        let collapsed = Self.settled(.skills, width: 1440, sidebarHidden: true)
        #expect(collapsed.isRail && collapsed.sidebarWidth == 76 && collapsed.mainPadding == 32)
        #expect(!wide.isShort && Self.settled(.skills, width: 1440, sidebarHidden: false, height: 600).isShort)
        #expect(Self.settled(.skills, width: 1440, sidebarHidden: false, height: 600).bottomPadding == 16 && wide.bottomPadding == 24)
    }

    @Test("the split: list 584 and the panel the rest from 1360, list 520 below, a sheet below 1100; Clean and Limits have none")
    func splitPerPage() {
        for width in Self.widths {
            for page in FramePage.allCases {
                let layout = Self.settled(page, width: width, sidebarHidden: false)
                switch (page.hasInspector, width >= FrameRole.sheetBelowWidth) {
                case (false, _):
                    #expect(layout.presentation == .hidden && layout.panelWidth == 0 && layout.listWidth == layout.mainColumnWidth, "\(page)")
                case (true, false):
                    #expect(layout.presentation == .hidden && layout.listWidth == layout.mainColumnWidth, "below 1100 the sheet starts closed, \(page)")
                case (true, true):
                    #expect(layout.presentation == .docked, "\(page)")
                    #expect(layout.listWidth == (width >= 1360 ? 584 : 520), "\(page) \(width)")
                    #expect(layout.listWidth + FrameRole.splitGap + layout.panelWidth == layout.mainColumnWidth, "\(page) \(width)")
                }
            }
        }
        // 1440: the panel is 536, as the mock measures it.
        #expect(Self.settled(.skills, width: 1440, sidebarHidden: false).panelWidth == 536)
    }

    @Test("below 1100 a row opens the panel as a sheet min(460, column) wide over the list; the list keeps the column")
    func sheetBelow1100() {
        let chrome = FrameChrome(page: .skills)
        chrome.setWindowWidth(1000)
        chrome.setWindowHeight(700)
        chrome.pageHasInspector = true
        chrome.openInspector()
        let layout = chrome.layout(on: .skills, hasInspector: true)
        #expect(layout.presentation == .sheet && layout.panelWidth == 460 && layout.listWidth == layout.mainColumnWidth)
        chrome.setWindowWidth(960)
        #expect(chrome.layout(on: .skills, hasInspector: true).panelWidth == 460, "min(460, column) at the smallest window")
        chrome.setWindowWidth(1300)
        #expect(chrome.layout(on: .skills, hasInspector: true).presentation == .docked)
        chrome.setWindowWidth(1000)
        #expect(chrome.layout(on: .skills, hasInspector: true).presentation == .hidden, "crossing 1100 closed the sheet")
    }

    // MARK: The hero (RD58)

    @Test("Clean's hero stays at the header's top at 1000 pt, where the note beside it wraps, as at 1280 and 1600 (RD58)")
    func cleanHeroHoldsAtNarrowWidth() throws {
        let page = CleanPage(CleanSynthetic.inputs(.normal, clis: 2))
        #expect(page.showsBand && page.moveBand == nil)
        let hero = try Self.drawnSize(PageHero(page.hero, label: page.heroLabel).fixedSize())
        var bandHeights: [CGFloat: CGFloat] = [:]
        for width in Self.widths {
            let layout = Self.settled(.clean, width: width, sidebarHidden: false)
            // The body's column less the header's own 8 pt each side (`CleanList`).
            let header = layout.listWidth - 2 * SpaceRole.step8
            let bandWidth = try #require(PageHeaderLayout.bandWidth(header: header, heroWidth: hero.width, spacing: SpaceRole.step24))
            let band = try Self.drawnSize(CleanBand(share: page.barShare, text: page.barText)
                .frame(width: bandWidth).fixedSize(horizontal: false, vertical: true))
            bandHeights[width] = band.height
            let placed = PageHeaderLayout.place(hero: hero, band: band, spacing: SpaceRole.step24, width: header)
            #expect(placed.hero.origin == .zero, "\(width): the hero at the header's top-left")
            #expect(placed.size.height == max(hero.height, band.height))
            if band.height <= hero.height {
                #expect(placed.band?.maxY == hero.height, "\(width): a band no taller than the hero sits on its bottom line")
            } else {
                #expect(placed.band?.minY == 0, "\(width): a taller band grows down from the hero's top")
            }
        }
        // The note wraps at 1000.
        let narrow = try #require(bandHeights[1000]), wide = try #require(bandHeights[1280])
        #expect(narrow > wide, "the note wraps at 1000: \(narrow) against \(wide), hero \(hero.height)")
        // The case itself: a band taller than the hero, which a bottom-aligned header would push the hero down for. With the
        // dark mock's 68 pt hero (PT-R1) the wrapped note no longer outgrows it at 1000, so the case is placed directly.
        let tall = CGSize(width: hero.width, height: hero.height + narrow)
        let placed = PageHeaderLayout.place(hero: hero, band: tall, spacing: SpaceRole.step24, width: hero.width * 3)
        #expect(placed.hero.origin == .zero && placed.band?.minY == 0 && placed.size.height == tall.height)
    }

    /// A view's size as `ImageRenderer` lays it out, at scale 1.
    private static func drawnSize<V: View>(_ view: V) throws -> CGSize {
        let renderer = ImageRenderer(content: view.environment(\.isShotRendering, true))
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        return CGSize(width: image.width, height: image.height)
    }

    @Test("the first render of a page already has that page's panel, not the page before's")
    func firstRenderAfterPageChange() {
        // Clean was shown, so the chrome still says the page has no panel when Skills renders for the first time.
        let chrome = FrameChrome(page: .clean)
        chrome.setWindowWidth(1440)
        chrome.setWindowHeight(900)
        chrome.pageHasInspector = false
        let first = chrome.layout(on: .skills, hasInspector: true)
        let settled = Self.settled(.skills, width: 1440, sidebarHidden: false)
        #expect(first == settled, "the list is not drawn full width for one render and then narrowed by the panel")
        // A region measuring its columns in that render (Inbox evidence, Hooks status, Activity columns).
        let stale = chrome.listWidth(hasInspector: true)
        chrome.pageHasInspector = true
        #expect(stale == chrome.listWidth(hasInspector: true) && stale == 584)
        // And the other way: from Skills to Clean, Clean's body is never narrowed by the panel Skills had.
        let back = chrome.layout(on: .clean, hasInspector: false)
        #expect(back == Self.settled(.clean, width: 1440, sidebarHidden: false))
    }

    @Test("a sheet opened on one page is never drawn on the next one, not even before the page change closes it")
    func sheetStaysOnItsPage() {
        let chrome = FrameChrome(page: .skills)
        chrome.setWindowWidth(1000)
        chrome.pageHasInspector = true
        chrome.openInspector()
        #expect(chrome.layout(on: .skills, hasInspector: true).presentation == .sheet)
        #expect(chrome.layout(on: .hooks, hasInspector: true).presentation == .hidden)
        chrome.pageChanged(to: .hooks)
        #expect(chrome.presentation == .hidden && chrome.shownPage == .hooks)
        chrome.toggleInspector()
        #expect(chrome.layout(on: .hooks, hasInspector: true).presentation == .sheet)
    }

    // MARK: The window's top-left (the mock's `.lights`)

    @Test("the traffic lights' first centre is the mock's: 26 from the window's left, 23 from its top, in both looks")
    func trafficLightPlacement() {
        let size = CGSize(width: 14, height: 14)
        let placement = FrameWindowButtonsPlacement.make(buttonSize: size, pitch: 23)
        #expect(placement.titlebarHeight == 46)
        #expect(placement.origins == [CGPoint(x: 19, y: 16), CGPoint(x: 42, y: 16), CGPoint(x: 65, y: 16)])
        // `.side{padding:0 12px}` + `.lights{padding:6px 8px 0}` + half a 12 pt dot, centred in the 40 pt row below 6.
        #expect(FrameRole.trafficLightCenter == CGPoint(x: ChromeRole.sidebarSideInset + ChromeRole.trafficLightLeading + ChromeRole.trafficLightDot / 2,
                                                        y: ChromeRole.trafficLightTop + (ChromeRole.trafficLightRowHeight - ChromeRole.trafficLightTop) / 2))
        // The lights sit inside the light row, above the brand row.
        #expect(placement.origins[0].y + size.height <= ChromeRole.trafficLightRowHeight)
    }

    @Test("the real buttons of a window (never shown) move there and stay there through a resize")
    func windowButtonsFollowTheMock() {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 760),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: true)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        let anchor = FrameWindowButtonsView()
        window.contentView?.addSubview(anchor)
        let topLeft = { () -> CGPoint in
            let close = window.standardWindowButton(.closeButton)!
            let frame = close.convert(close.bounds, to: nil)
            return CGPoint(x: frame.minX, y: window.frame.height - frame.maxY)
        }
        #expect(topLeft() == CGPoint(x: 19, y: 16))
        window.setContentSize(NSSize(width: 1000, height: 700))
        window.layoutIfNeeded()
        // AppKit lays the title bar out again after the resize; the view's second pass runs on the next turn of the loop.
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        #expect(topLeft() == CGPoint(x: 19, y: 16), "AppKit's own relayout after a resize is undone")
        anchor.removeFromSuperview()
    }
}
