import Foundation

/// The lines of the frame's agent menu (RD-R10; the mock's `cliPopup`). Pure: a page passes plain values, `MenuPanel` draws
/// the result, the tests check it.
enum CLIMenuEntries {
    /// The id of the "All CLIs" line.
    static let allID = "all"

    /// One CLI as the menus need it: who it is and whether it has the page's concept.
    struct Option: Hashable, Sendable {
        let cli: CLIIdentity
        var isSupported = true
    }

    // MARK: All CLIs (Skills, Subagents, Hooks, Rules, Inbox)

    static let scopeHeading = "Show"

    /// "All CLIs" with the CLI count, then every CLI in the fixed order; a CLI without the page's concept is listed, disabled,
    /// as Not supported. `scope` nil is All CLIs.
    static func scope(_ options: [Option], scope: String?) -> [MenuPanelEntry] {
        // A pick no option names (a CLI hidden in Settings since) reads as All CLIs, as the lists apply it.
        let scope = options.contains { $0.cli.id == scope } ? scope : nil
        let all = MenuPanelEntry(id: allID, title: "All CLIs", note: NumberWording.count(options.count), isChosen: scope == nil)
        return [all] + options.map { option in
            MenuPanelEntry(id: option.cli.id, title: option.cli.name, lead: .cli(option.cli),
                           note: option.isSupported ? nil : "Not supported",
                           isChosen: scope == option.cli.id, isEnabled: option.isSupported)
        }
    }

    /// The filter row's dropdown pill (`drop('All agents')`, mock S5, S43): "All agents", or the chosen agent's name.
    static func scopeTitle(_ options: [Option], scope: String?) -> String {
        options.first { $0.cli.id == scope }?.cli.name ?? "All agents"
    }
}
