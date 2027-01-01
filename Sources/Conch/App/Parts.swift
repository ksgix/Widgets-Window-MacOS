// The parts of the app, each with a switch in Settings. One that's off isn't there at all: no
// window, no shortcut, and nothing fetched for it.
import Combine
import Foundation

@MainActor
enum Parts {
    private static var watch: Set<AnyCancellable> = []

    static func start() {
        HotKey.widgets.action = { Board.shared.toggle() }
        HotKey.line.action = { LineWindow.shared.toggle() }
        let config = ConfigStore.shared.$config
        config.map(\.barOn).removeDuplicates().sink { bar($0) }.store(in: &watch)
        config.map(\.widgetsOn).removeDuplicates().sink { widgets($0) }.store(in: &watch)
        config.map(\.lineOn).removeDuplicates().sink { line($0) }.store(in: &watch)
        BarStore.shared.$config.map(\.hideSystemDock).removeDuplicates().dropFirst()
            .sink { hide in systemDock(bar: ConfigStore.shared.config.barOn, hide: hide) }.store(in: &watch)
    }

    private static func bar(_ on: Bool) {
        systemDock(bar: on, hide: BarStore.shared.config.hideSystemDock)
        BarController.shared.set(on: on)
    }

    /// Apple's Dock is only away while the bar is there in its place.
    private static func systemDock(bar: Bool, hide: Bool) {
        if bar, hide, !Demo.isOn { SystemDock.hide() } else { SystemDock.restore() }
    }

    private static func line(_ on: Bool) {
        if on { HotKey.line.register(ConfigStore.shared.config.lineShortcut) } else { HotKey.line.unregister(); LineWindow.shared.close() }
    }

    private static func widgets(_ on: Bool) {
        if on { HotKey.widgets.register(ConfigStore.shared.config.shortcut) } else { HotKey.widgets.unregister(); Board.shared.close() }
        // The switch isn't in the settings yet.
        DispatchQueue.main.async { Terms.shared.sweep() }
    }
}
