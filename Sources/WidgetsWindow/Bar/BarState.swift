import AppKit

/// What the bar is doing right now, for everything in it.
@MainActor
final class BarState: ObservableObject {
    static let shared = BarState()
    /// The bar is switched on in Settings.
    @Published var isOn = false
    /// A mini window is open or an item is being dragged, so auto-hide waits.
    @Published var popoverOpen = false
    @Published var dragging = false
    /// Below 1 when the bar at full size would be wider than the screen.
    @Published var fitScale: Double = 1
    /// The bar is auto-hidden, or the screens are asleep or locked.
    @Published var barHidden = false
    @Published var screensAway = CGDisplayIsAsleep(CGMainDisplayID()) != 0   // already asleep at launch
    /// The pointer is on the bar, or a mini window is open.
    @Published var pointerNear = false
    var animationsPaused: Bool { barHidden || screensAway }
}
