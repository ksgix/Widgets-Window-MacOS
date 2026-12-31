// An app folder in the bar: the card shows the first four apps; the mini window shows them all, and
// a click there opens one.
import AppKit
import SwiftUI

struct FolderCard: View {
    let h: CGFloat
    @ObservedObject private var store = BarStore.shared

    var body: some View {
        let apps = Array(Folder.apps.prefix(4))
        let pad = (h * 0.12).rounded(), gap = max(2, (h * 0.06).rounded())
        let cell = (h - 2 * pad - gap) / 2
        LazyVGrid(columns: [GridItem(.fixed(cell), spacing: gap), GridItem(.fixed(cell), spacing: gap)], spacing: gap) {
            ForEach(apps, id: \.self) { id in
                // Plain pictures, so a click anywhere on the card opens the mini window.
                if let icon = Apps.icon(id) {
                    Image(nsImage: icon).resizable().interpolation(.high).frame(width: cell, height: cell)
                }
            }
        }
        .frame(width: h, height: h)
    }
}

enum Folder {
    /// Installed apps from Settings → The bar.
    @MainActor static var apps: [String] {
        BarStore.shared.config.folderApps.filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
    }
}

struct FolderDetail: View {
    var body: some View {
        let apps = Folder.apps
        DetailCard(title: "Apps") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 12) {
                ForEach(apps, id: \.self) { id in
                    Button {
                        Apps.open(id)
                        CardPopover.shared.hide(force: true)
                    } label: {
                        VStack(spacing: 4) {
                            if let icon = Apps.icon(id) { Image(nsImage: icon).resizable().frame(width: 46, height: 46) }
                            Text(Apps.name(id)).font(.system(size: 10)).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
