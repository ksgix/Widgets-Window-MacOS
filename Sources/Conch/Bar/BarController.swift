// The bar's window: where it sits, how wide it is, and when it slides away.
import AppKit
import SwiftUI
import Combine

/// Floats at the level of Apple's Dock, on every Space.
final class BarPanel: NSPanel {
    /// Nothing in the bar takes typing. If it could become key, a click on a card or a menu
    /// would keep the keyboard, and ⌘Q would come here instead of the app in front.
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class BarController {
    static let shared = BarController()

    private let panel: BarPanel
    private var contentSize = CGSize(width: 600, height: 90)
    /// False until the bar has reported its real size (`contentSize` is a guess until then).
    private var measured = false
    /// Window width: at least the bar's, and wider while the bar animates smaller.
    private var windowWidth: CGFloat = 0
    private var shrinkWork: DispatchWorkItem?
    private var isHidden = false
    private var lastInside = Date()
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()

    private init() {
        panel = BarPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 90),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        let root = BarRoot { [weak self] size in
            Task { @MainActor in self?.contentSizeChanged(size) }
        }
        let host = FirstClickHost(rootView: root)
        host.sizingOptions = []
        panel.contentView = host
        BarDrag.shared.panel = panel
        CardPopover.shared.barPanel = panel

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.layout(animated: false) }
        }

        // Stop animating while nobody can see the bar.
        let ws = NSWorkspace.shared.notificationCenter
        for (name, away) in [(NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false),
                             (NSWorkspace.sessionDidResignActiveNotification, true), (NSWorkspace.sessionDidBecomeActiveNotification, false)] {
            ws.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor in BarState.shared.screensAway = away }
            }
        }
        DistributedNotificationCenter.default().addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { _ in
            Task { @MainActor in BarState.shared.screensAway = true }
        }
        DistributedNotificationCenter.default().addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in
            Task { @MainActor in BarState.shared.screensAway = false }
        }

        // The strip windows stay out of: the screen's full width, from 6 pt above the bar
        // (its top padding is 9 pt) down to the bottom, in Accessibility's top-left coordinates.
        WindowLimiter.shared.reservedArea = { [weak self] in
            guard let self, BarState.shared.isOn, self.measured, !BarStore.shared.config.autohide,
                  let sf = self.screen?.frame else { return nil }
            let mainHeight = NSScreen.screens.first?.frame.height ?? sf.height
            // Down to the bottom of the screen, whatever is under the bar.
            let height = self.contentSize.height - 9 + 6 + self.floor - sf.minY
            return CGRect(x: sf.minX, y: mainHeight - sf.minY - height, width: sf.width, height: height)
        }
        BarStore.shared.$config
            .map(\.keepWindowsAboveBar)
            .removeDuplicates()
            .dropFirst()
            .sink { on in Task { @MainActor in if on { WindowLimiter.shared.refresh() } } }
            .store(in: &cancellables)

        BarStore.shared.$config
            .map { c in c.cards.filter(\.enabled).map(\.kind.rawValue).sorted() + [String(c.showTrash)] }
            .removeDuplicates()
            .dropFirst()
            .sink { _ in DispatchQueue.main.async { Cards.settle() } }   // the new value isn't in the store yet
            .store(in: &cancellables)

        BarStore.shared.$config
            .map(\.autohide)
            .removeDuplicates()
            .dropFirst()   // only real changes: an animation at launch would fight the first sizing
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.isHidden = false
                    self?.layout(animated: true)
                }
            }
            .store(in: &cancellables)
    }

    /// Puts the bar there or takes it away, as Settings says.
    func set(on: Bool) {
        guard on != BarState.shared.isOn else { return }
        BarState.shared.isOn = on
        Cards.settle()
        if on {
            AppsModel.shared.follow()
            isHidden = false
            lastInside = Date()
            layout(animated: false)
            panel.orderFrontRegardless()
            scheduleTimer(0.1)
            if !Demo.isOn { WindowLimiter.shared.start() }
        } else {
            CardPopover.shared.hide(force: true)
            timer?.invalidate()
            timer = nil
            panel.orderOut(nil)
            WindowLimiter.shared.refresh()
        }
    }

    /// `--bar-snapshot out.png`: draws the bar to a picture.
    func snapshot(to path: String) {
        guard let view = panel.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }

    private var screen: NSScreen? {
        // The first screen is the one with the menu bar, where the Dock normally lives.
        NSScreen.screens.first ?? NSScreen.main
    }

    /// What the bar stands on: the bottom of the screen, or Apple's Dock while that's there.
    private var floor: CGFloat {
        guard let screen else { return 0 }
        let dock = screen.visibleFrame.minY - screen.frame.minY
        // Hidden, it still leaves a few points.
        return dock > 12 ? screen.visibleFrame.minY : screen.frame.minY
    }
    private var lastFloor: CGFloat = 0

    /// The bar's natural size changed (an app opened, a card was added…). SwiftUI reports
    /// the final size at once, then animates the bar towards it; the bar is centred in the
    /// window, so the window grows straight away and shrinks only after the animation,
    /// and the bar never gets cut off or jumps.
    private func contentSizeChanged(_ size: CGSize) {
        guard size.width > 0, size.height > 0, size != contentSize else { return }
        measured = true
        contentSize = size
        fitToScreen()
        shrinkWork?.cancel()
        if size.width >= windowWidth || size.height != panel.frame.height {
            windowWidth = max(windowWidth, size.width)
            layout(animated: false)
        }
        if size.width < windowWidth {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.windowWidth = self.contentSize.width
                self.layout(animated: false)
            }
            shrinkWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { CardPopover.shared.position() }
    }

    /// Shrinks everything (or grows it back) so the bar fits the screen width. Sizes scale
    /// linearly, so one step usually lands; the 2% dead band stops it from wobbling.
    private func fitToScreen() {
        guard let sf = screen?.frame, !BarState.shared.dragging else { return }
        let state = BarState.shared
        let room = sf.width - 16
        let wanted = min(1, state.fitScale * room / contentSize.width)
        if abs(wanted - state.fitScale) > 0.02, contentSize.width > room || state.fitScale < 1 {
            state.fitScale = (wanted * 100).rounded(.down) / 100
        }
    }

    private func targetFrame() -> NSRect {
        guard let sf = screen?.frame else { return panel.frame }
        let width = max(windowWidth, contentSize.width).rounded(.up)
        let x = (sf.midX - width / 2).rounded()
        let y = isHidden ? sf.minY - contentSize.height + 1 : floor
        return NSRect(x: x, y: y, width: width, height: contentSize.height)
    }

    private func layout(animated: Bool) {
        let frame = targetFrame()
        lastFloor = floor
        panel.ignoresMouseEvents = isHidden
        if BarState.shared.barHidden != isHidden { BarState.shared.barHidden = isHidden }
        // Always go through the animator: a zero-length change replaces one still running,
        // where a plain setFrame would be undone when that animation finishes.
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = animated ? 0.18 : 0
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(frame, display: true)
            panel.animator().alphaValue = isHidden ? 0 : 1
        }
    }

    /// The bar's area on screen (the window can be wider while the bar shrinks).
    private var barFrame: NSRect {
        let f = panel.frame
        return NSRect(x: f.midX - contentSize.width / 2, y: f.minY, width: contentSize.width, height: f.height)
    }

    private func tickPointer() {
        CardPopover.shared.watchPointer()
        let state = BarState.shared
        let near = !isHidden && (barFrame.insetBy(dx: -8, dy: -8).contains(NSEvent.mouseLocation) || state.popoverOpen || state.dragging)
        if near != state.pointerNear { state.pointerNear = near }
    }

    private var covered = false
    private var lastCoverCheck = Date.distantPast

    /// True when the frontmost app has a window over the bar's spot, like a full-screen or
    /// maximised window. Window bounds don't need Screen Recording permission.
    private func activeWindowCoversBar() -> Bool {
        guard let sf = screen?.frame, let front = AppsModel.shared.front,
              front.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        // Window bounds are top-left based, measured from the top of the main screen.
        let mainHeight = NSScreen.screens.first?.frame.height ?? sf.height
        let bar = barFrame
        let spot = CGRect(x: bar.minX, y: mainHeight - (floor + contentSize.height), width: bar.width, height: contentSize.height)
        for w in list {
            guard (w[kCGWindowOwnerPID as String] as? Int32) == front.processIdentifier,
                  (w[kCGWindowLayer as String] as? Int) == 0,
                  let dict = w[kCGWindowBounds as String] as? NSDictionary,
                  let r = CGRect(dictionaryRepresentation: dict as CFDictionary),
                  r.width > 200, r.height > 200 else { continue }
            if r.intersects(spot.insetBy(dx: 0, dy: 4)) { return true }
        }
        return false
    }

    /// 10 times a second while something needs a quick answer (the pointer near the bar, a
    /// mini window open, a drag, or the bar hidden and waiting for the pointer at the screen
    /// edge); twice a second otherwise, so an idle bar doesn't keep waking the Mac.
    private func scheduleTimer(_ interval: TimeInterval) {
        timer?.invalidate()
        guard BarState.shared.isOn else { timer = nil; return }
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tickAutohide() }
        }
        timer?.tolerance = interval * 0.2
    }

    private var needsQuickTimer: Bool {
        let state = BarState.shared
        return isHidden || state.pointerNear || state.popoverOpen || state.dragging || BarStore.shared.config.autohide
    }

    private func tickAutohide() {
        defer {
            let want: TimeInterval = needsQuickTimer ? 0.1 : 0.5
            if timer?.timeInterval != want { scheduleTimer(want) }
        }
        tickPointer()
        // Apple's Dock came, went or changed size.
        if floor != lastFloor { layout(animated: true) }
        let config = BarStore.shared.config
        if config.hideWhenCovered, Date().timeIntervalSince(lastCoverCheck) > 0.4 {
            lastCoverCheck = Date()
            covered = activeWindowCoversBar()
        }
        guard config.autohide || (config.hideWhenCovered && covered) else {
            if isHidden { isHidden = false; layout(animated: true) }
            return
        }
        guard let sf = screen?.frame else { return }
        let mouse = NSEvent.mouseLocation

        if isHidden {
            let nearEdge = mouse.y <= sf.minY + 2 && mouse.x >= sf.minX && mouse.x <= sf.maxX
            if nearEdge {
                isHidden = false
                lastInside = Date()
                layout(animated: true)
            }
        } else {
            let inside = barFrame.insetBy(dx: -8, dy: -8).contains(mouse)
                || BarState.shared.popoverOpen || BarState.shared.dragging
            if inside {
                lastInside = Date()
            } else if Date().timeIntervalSince(lastInside) > 0.7 {
                isHidden = true
                layout(animated: true)
            }
        }
    }
}
