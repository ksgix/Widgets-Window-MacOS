// Settings → Bar: its size and habits, the apps and cards in it, and Apple's Dock.
import SwiftUI
import UniformTypeIdentifiers

struct BarSettings: View {
    @ObservedObject private var store = BarStore.shared
    @ObservedObject private var config = ConfigStore.shared
    @ObservedObject private var apps = AppsModel.shared

    var body: some View {
        Form {
            Section {
                Toggle("Show the bar", isOn: $config.config.barOn)
                size
                Toggle("Hide by itself until the pointer touches the bottom edge", isOn: $store.config.autohide)
                Toggle("Hide when a window covers it", isOn: $store.config.hideWhenCovered)
                Toggle("Show running apps that aren't pinned", isOn: $store.config.showRunningApps)
                Toggle("Show the Trash", isOn: $store.config.showTrash)
            }
            windows
            systemDock
            cards
            pinned
            folder
        }
        .formStyle(.grouped)
    }

    private var size: some View {
        LabeledContent("Size") {
            HStack {
                Slider(value: $store.config.iconSize, in: 32...80, step: 2).frame(width: 220)
                Text("\(Int(store.config.iconSize)) pt").monospacedDigit().frame(width: 44)
            }
        }
    }

    private var windows: some View {
        Section("Windows") {
            Toggle("Keep windows above the bar", isOn: $store.config.keepWindowsAboveBar)
            Text("Windows you resize, zoom or tile stop at the top of the bar, and one you drop on it snaps up onto it.")
                .font(.caption).foregroundStyle(.secondary)
            if store.config.keepWindowsAboveBar, !Sandbox.isOn { AccessibilityStatus() }
        }
    }

    private var systemDock: some View {
        Section("Apple's Dock") {
            Toggle("Hide Apple's Dock while the bar is there", isOn: $store.config.hideSystemDock)
                .disabled(Sandbox.isOn)
            if Sandbox.isOn { Text(Sandbox.disabledNote).font(.caption).foregroundStyle(.orange) }
            Text("Until then the bar sits above it. Your Dock's settings are saved first and put back when you quit, switch this off or switch the bar off. Should it ever stay away, choose “Bring Back Apple’s Dock” in the menu bar, or run scripts/reset.sh --restore-dock.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Cards

    private var cards: some View {
        Section {
            ForEach($store.config.cards) { $card in
                Toggle(isOn: $card.enabled) { Label(card.kind.title, systemImage: card.kind.symbol) }
            }
            .onMove { store.config.cards.move(fromOffsets: $0, toOffset: $1) }
        } header: {
            Text("Cards")
        } footer: {
            Text("In the bar itself you can drag cards and apps to another place, or off it to remove them.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Apps

    private var pinned: some View {
        Section("Apps") {
            ForEach(store.config.pinnedApps, id: \.self) { id in
                AppRow(id: id) { apps.unpin(id) }
            }
            .onMove { store.config.pinnedApps.move(fromOffsets: $0, toOffset: $1) }
            HStack {
                Button("Add App…") { Self.choose { apps.pin(appAt: $0) } }
                Spacer()
                Button("Start Over") { store.config.pinnedApps = BarConfig.startingApps }.help("Finder and the apps in Apple's Dock")
            }
        }
    }

    private var folder: some View {
        Section {
            ForEach(store.config.folderApps, id: \.self) { id in
                AppRow(id: id) { store.config.folderApps.removeAll { $0 == id } }
            }
            .onMove { store.config.folderApps.move(fromOffsets: $0, toOffset: $1) }
            Button("Add App…") {
                Self.choose { url in
                    guard let id = Bundle(url: url)?.bundleIdentifier, !store.config.folderApps.contains(id) else { return }
                    store.config.folderApps.append(id)
                }
            }
        } header: {
            Text("App folder")
        } footer: {
            Text("The first four show on the card.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private static func choose(_ each: (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK { panel.urls.forEach(each) }
    }
}

private struct AppRow: View {
    let id: String
    let remove: () -> Void

    var body: some View {
        HStack {
            if let app = AppsModel.shared.app(for: id) {
                Image(nsImage: AppsModel.shared.icon(for: app)).resizable().frame(width: 20, height: 20)
                Text(app.name)
            } else {
                Image(systemName: "questionmark.app").frame(width: 20, height: 20)
                Text(id).foregroundStyle(.secondary)
                Text("not installed").font(.caption).foregroundStyle(.tertiary)
            }
            Spacer()
            Button(action: remove) { Image(systemName: "minus.circle.fill").foregroundStyle(.red) }.buttonStyle(.borderless)
        }
    }
}

/// Whether macOS lets the bar move windows, checked every two seconds while this is on screen.
private struct AccessibilityStatus: View {
    @State private var trusted = WindowLimiter.shared.trusted

    var body: some View {
        HStack {
            if trusted {
                Label("Allowed in Accessibility", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Label("Needs Accessibility permission", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Spacer()
                Button("Allow…") {
                    WindowLimiter.shared.requestTrust()
                    Links.open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
                }
            }
        }
        .font(.callout)
        .task {
            while !Task.isCancelled {
                trusted = WindowLimiter.shared.trusted
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}
