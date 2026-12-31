// The bar's settings. Kept in a file of their own, so a bar full of apps and a page full of
// widgets can't get in each other's way. The city, accounts and the like are shared: those are in
// ConfigStore.
import Combine
import Foundation

/// The cards that sit next to the apps, in their usual order.
enum CardKind: String, Codable, CaseIterable, Identifiable {
    case weather, folder, habits, nowplaying, github, reminders, screentime

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weather: "Weather"
        case .folder: "App Folder"
        case .habits: "TickTick"
        case .nowplaying: "Now Playing"
        case .github: "GitHub"
        case .reminders: "Reminders"
        case .screentime: "Screen Time & Battery"
        }
    }

    var symbol: String {
        switch self {
        case .weather: "cloud.sun.fill"
        case .folder: "square.grid.2x2"
        case .habits: "square.grid.3x3.square"
        case .nowplaying: "play.circle"
        case .github: "square.grid.3x3.fill"
        case .reminders: "checklist"
        case .screentime: "battery.75percent"
        }
    }

    /// Card width as a multiple of the card height.
    var aspect: Double {
        switch self {
        case .weather: 3.1
        case .folder: 1
        case .screentime: 2.3
        case .nowplaying: 3.7
        case .github, .habits, .reminders: 2.9
        }
    }
}

struct CardEntry: Codable, Equatable, Identifiable {
    var kind: CardKind
    var enabled: Bool
    var id: String { kind.rawValue }
}

struct BarConfig: Codable, Equatable {
    var pinnedApps: [String] = BarConfig.defaultPinned
    /// Apps kept in Apple's Dock at the last launch. Only ones that are new since then are
    /// pinned at the next, so an app you unpin in the bar doesn't come back.
    var systemDockApps: [String] = []
    var cards: [CardEntry] = CardKind.allCases.map { CardEntry(kind: $0, enabled: true) }
    var iconSize: Double = 52
    var autohide = false
    /// Slide away while the active window reaches down to where the bar sits (full-screen
    /// and maximised windows), and come back when the pointer touches the bottom edge.
    var hideWhenCovered = true
    /// Icon colour for every app: "" original, "mono", or a tint colour as "#RRGGBB".
    var iconColor = ""
    /// Per-app icon colours (bundle ID → same values), overriding `iconColor`.
    var appIconColors: [String: String] = [:]
    /// Windows stop at the top of the bar, like with Apple's Dock (needs Accessibility permission).
    var keepWindowsAboveBar = true
    var showRunningApps = true
    /// The Trash at the right end of the bar.
    var showTrash = true
    var hideSystemDock = false
    /// Bundle IDs in the app folder card (the first four show on the card).
    var folderApps = ["com.apple.finder", "com.apple.Music", "com.apple.Photos", "com.apple.mail",
                      "com.apple.FaceTime", "com.apple.Maps", "com.apple.AddressBook", "com.apple.TV"]

    /// Cards are as tall as the app icons and grow sideways, so the bar stays low like Apple's Dock.
    var cardHeight: Double { iconSize.rounded() }

    static let defaultPinned = [
        "com.apple.finder",
        "com.apple.Safari",
        "com.google.Chrome",
        "com.anthropic.claudefordesktop",
        "com.spotify.client",
        "com.TickTick.task.mac",
        "com.microsoft.VSCode",
        "com.apple.Terminal",
        "com.apple.systempreferences",
    ]

    /// Finder and the apps kept in Apple's Dock, or `defaultPinned` if those can't be read.
    static var startingApps: [String] {
        let kept = SystemDockApps.read()
        return kept.isEmpty ? defaultPinned : ["com.apple.finder"] + kept
    }

    /// Decodes saved JSON on top of the defaults, so a setting that's new, missing or unreadable
    /// doesn't take the others with it.
    static func load(from data: Data) -> BarConfig {
        guard let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return BarConfig() }
        var c = BarConfig()
        func read<T: Decodable>(_ key: String, _ to: WritableKeyPath<BarConfig, T>) {
            guard let v = saved[key], let d = try? JSONSerialization.data(withJSONObject: v, options: .fragmentsAllowed),
                  let value = try? JSONDecoder().decode(T.self, from: d) else { return }
            c[keyPath: to] = value
        }
        read("pinnedApps", \.pinnedApps)
        read("systemDockApps", \.systemDockApps)
        read("iconSize", \.iconSize)
        read("autohide", \.autohide)
        read("hideWhenCovered", \.hideWhenCovered)
        read("iconColor", \.iconColor)
        read("appIconColors", \.appIconColors)
        read("keepWindowsAboveBar", \.keepWindowsAboveBar)
        read("showRunningApps", \.showRunningApps)
        read("showTrash", \.showTrash)
        read("hideSystemDock", \.hideSystemDock)
        read("folderApps", \.folderApps)
        c.iconSize = min(80, max(32, c.iconSize))

        // Dockyard called them widgets. Its first versions had others, and then it's the usual ones.
        if let list = (saved["cards"] ?? saved["widgets"]) as? [[String: Any]], list.contains(where: { $0["kind"] as? String == CardKind.nowplaying.rawValue }) {
            c.cards = []
            for one in list {
                guard let kind = CardKind(rawValue: one["kind"] as? String ?? ""), !c.cards.contains(where: { $0.kind == kind }) else { continue }
                c.cards.append(CardEntry(kind: kind, enabled: one["enabled"] as? Bool ?? true))
            }
            for kind in CardKind.allCases where !c.cards.contains(where: { $0.kind == kind }) { c.cards.append(CardEntry(kind: kind, enabled: false)) }
        }
        return c
    }

    /// From Dockyard's settings. Apple's Dock stays where it is until you ask for it here.
    static func fromDockyard(_ data: Data) -> BarConfig {
        var c = load(from: data)
        c.hideSystemDock = false
        return c
    }
}

@MainActor
final class BarStore: ObservableObject {
    static let shared = BarStore()

    @Published var config: BarConfig {
        didSet { if config != oldValue { scheduleSave() } }
    }
    /// The bar has never been here, nor was Dockyard's.
    let isFirstLaunch: Bool

    private let fileURL = Sandbox.dataDirectory.appendingPathComponent("bar.json")
    private var saveWork: DispatchWorkItem?

    private init() {
        // Dockyard's file is only read, so going back to it finds everything as it was.
        let old = Sandbox.dataDirectory.appendingPathComponent("config.json")
        if Demo.isOn {
            config = Demo.bar
            isFirstLaunch = false
        } else if let data = try? Data(contentsOf: fileURL) {
            config = BarConfig.load(from: data)
            isFirstLaunch = false
        } else if let data = try? Data(contentsOf: old) {
            config = BarConfig.fromDockyard(data)
            isFirstLaunch = false
        } else {
            config = BarConfig()
            isFirstLaunch = true
        }
    }

    /// Run once at launch: pins the apps kept in Apple's Dock that the bar hasn't seen yet.
    func bringOverSystemDockApps() {
        guard !Demo.isOn else { return }
        let kept = SystemDockApps.read()
        guard !kept.isEmpty else { return }
        var c = config
        c.pinnedApps = isFirstLaunch ? BarConfig.startingApps
            : SystemDockApps.merge(kept: kept, into: c.pinnedApps, seen: c.systemDockApps)
        c.systemDockApps = kept
        if c != config { config = c }
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.saveNow() }
        }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    func saveNow() {
        guard !Demo.isOn else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(config) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func shows(_ kind: CardKind) -> Bool { config.cards.first { $0.kind == kind }?.enabled ?? false }
}

extension Demo {
    /// A tidy bar: common apps, every card, no unpinned running apps.
    static var bar: BarConfig {
        var c = BarConfig()
        c.cards = [CardKind.weather, .nowplaying, .habits, .reminders, .github, .screentime, .folder].map { CardEntry(kind: $0, enabled: true) }
        c.showRunningApps = false
        c.keepWindowsAboveBar = false
        return c
    }
}
