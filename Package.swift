// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Conch",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Conch",
            dependencies: ["SwiftTerm"],
            path: "Sources/Conch"
        ),
        // The terminal inside the terminal widget, by others (MIT). See Vendor/SwiftTerm/README.md.
        .target(
            name: "SwiftTerm",
            path: "Vendor/SwiftTerm/Sources"
        ),
        // Prototype: an app whose icon in Apple's real Dock is a live widget.
        .executableTarget(
            name: "DockTile",
            path: "Sources/DockTile"
        ),
        // Prototype: wide widgets floated over spacer tiles in Apple's real Dock.
        .executableTarget(
            name: "DockOverlay",
            path: "Sources/DockOverlay"
        ),
    ]
)
