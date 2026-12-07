import AppKit
import Observation
import SwiftUI

/// An appearance that is shown: dark or light. The app draws dark only (PT4); light stays a value so the light tokens keep
/// a name until a light set is drawn and approved.
enum AppearanceChoice: String {
    case dark, light

    var colorScheme: ColorScheme { self == .dark ? .dark : .light }
}

/// The stored Theme: follow macOS, or fix one appearance. Kept as stored, but neither shown nor applied while the app is
/// dark only (PT4: the theme choice is hidden until a light set is approved).
enum ThemeSetting: String, CaseIterable {
    case system, light, dark

    init(_ choice: AppearanceChoice) { self = choice == .dark ? .dark : .light }
}

/// The remembered Theme, Font size and look (Settings › General › Appearance: Glass or Solid, PT5). The app's own store (`live`) pins `NSApp.appearance` to dark whatever Theme holds
/// (PT4: dark only) and applies the font size to `TypeScale`. Screenshot and test stores apply nothing, so they never touch
/// the window or another test.
@MainActor
@Observable
final class AppearanceStore {
    static let defaultsKey = "spacevibe.appearance"
    static let fontSizeKey = "spacevibe.fontSize"
    static let lookKey = "spacevibe.frameLook"

    private let defaults: UserDefaults
    private let live: Bool
    /// A forced store (screenshots) saves nothing, even when a shot changes it.
    private let persists: Bool

    var theme: ThemeSetting {
        didSet {
            if persists { defaults.set(theme.rawValue, forKey: Self.defaultsKey) }
            applyTheme()
        }
    }

    var fontSize: FontSizeChoice {
        didSet {
            if persists { defaults.set(fontSize.rawValue, forKey: Self.fontSizeKey) }
            applyFontSize()
        }
    }

    /// The look the owner picked (PT5). Glass shows only where the system draws it and Reduce Transparency is off
    /// (`MaterialLook.decide`); Solid otherwise, whatever this holds. Solid until a choice is made: it is the look the owner approved (PT5).
    var look: MaterialLook {
        didSet { if persists { defaults.set(look.rawValue, forKey: Self.lookKey) } }
    }

    init(defaults: UserDefaults = .standard, forced: AppearanceChoice? = nil, live: Bool = false) {
        self.defaults = defaults
        self.live = live
        persists = forced == nil
        // `forced` is for screenshots. Setting a property in init does not fire didSet, so nothing is saved.
        theme = forced.map(ThemeSetting.init) ?? defaults.string(forKey: Self.defaultsKey).flatMap(ThemeSetting.init) ?? .dark
        fontSize = forced == nil ? defaults.string(forKey: Self.fontSizeKey).flatMap(FontSizeChoice.init) ?? .standard : .standard
        look = forced == nil ? defaults.string(forKey: Self.lookKey).flatMap(MaterialLook.init) ?? .solid : .glass
        applyTheme()
        applyFontSize()
    }

    /// The appearance showing now: always dark (PT4), whatever Theme holds.
    var choice: AppearanceChoice { .dark }

    /// Pins the window to dark (PT4); a stored Light or System is kept but not applied.
    private func applyTheme() {
        guard live else { return }
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
    }

    private func applyFontSize() {
        guard live else { return }
        TypeScale.shared.step = fontSize.step
    }
}
