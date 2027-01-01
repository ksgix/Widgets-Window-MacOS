// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Conch",
    platforms: [.macOS(.v14)],
    dependencies: [
        // The terminal inside the terminal widget (MIT). One exact version, so an update is always a choice.
        .package(url: "https://github.com/migueldeicaza/SwiftTerm", exact: "1.21.0"),
    ],
    targets: [
        .executableTarget(
            name: "Conch",
            dependencies: ["SwiftTerm"],
            path: "Sources/Conch"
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
