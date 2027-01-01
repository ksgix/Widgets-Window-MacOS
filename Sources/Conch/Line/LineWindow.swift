// The command line's window: one line in the upper part of the screen you're on, or wherever you
// dragged it, with the output under it. It takes the keyboard without bringing this app to the front, so what you were doing
// stays where it is.
import AppKit
import SwiftUI

@MainActor
final class LineWindow: NSObject, NSWindowDelegate {
    static let shared = LineWindow()
    private var panel: LinePanel?
    private var closing = false
    /// The room on its screen, and where it is when nothing pushes it up.
    private var area = CGRect.zero, home = CGRect.zero
    private var height: CGFloat = 0, dragging = false, moved = false
    var isOpen: Bool { panel != nil && !closing }

    func toggle() { isOpen ? close() : open() }

    func open() {
        if closing { tearDown() }
        guard panel == nil else { return }
        CardPopover.shared.hide(force: true)
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let config = ConfigStore.shared.config
        area = screen.visibleFrame
        home = LinePlace.frame(x: config.lineX, y: config.lineY, in: area)
        let frame = LinePlace.raised(home, for: height, in: area)

        let p = LinePanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false   // drawn with the view, which is smaller than the window
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.animationBehavior = .none
        p.appearance = NSAppearance(named: .darkAqua)
        p.delegate = self
        let host = FirstClickHost(rootView: LineView(model: .shared))
        host.sizingOptions = []
        p.contentView = host
        p.setFrame(frame, display: false)
        panel = p
        LineModel.shared.opened()
        p.alphaValue = 0
        p.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.14
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            p.animator().alphaValue = 1
        }
    }

    /// A program that's still running goes on, and is there when you come back.
    func close() {
        guard let panel, !closing else { return }
        closing = true
        panel.ignoresMouseEvents = true
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.12
            panel.animator().alphaValue = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self, weak panel] in
            if let self, self.closing, self.panel === panel { self.tearDown() }
        }
    }

    // MARK: Moving it

    /// How high the line is with its output. Near the bottom of the screen it goes up to make room.
    func fit(_ height: CGFloat) {
        self.height = height
        guard let panel, !closing, !dragging else { return }
        let to = LinePlace.raised(home, for: height, in: area)
        if to != panel.frame { slide(to) }
    }

    private func slide(_ to: CGRect) {
        NSAnimationContext.runAnimationGroup { c in
            c.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.2
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel?.animator().setFrame(to, display: true)
        }
    }

    /// Back to where it is when you never moved it.
    func putBack() {
        ConfigStore.shared.config.lineX = nil
        ConfigStore.shared.config.lineY = nil
        home = LinePlace.frame(x: nil, y: nil, in: area)
        if panel != nil { slide(LinePlace.raised(home, for: height, in: area)) }
    }

    /// The places to hold it by: the line itself, except for text you typed, and the row at the bottom.
    fileprivate func holds(_ event: NSEvent) -> Bool {
        guard let panel else { return false }
        let p = event.locationInWindow, down = panel.frame.height - p.y - LinePlace.above
        guard p.x > LinePlace.side, p.x < panel.frame.width - LinePlace.side, down > 0, down < height else { return false }
        if down < LinePlace.line {
            guard !LineModel.shared.typed.isEmpty, let text = panel.firstResponder as? NSTextView, text.isEditable else { return true }
            return !text.visibleRect.insetBy(dx: -4, dy: -12).contains(text.convert(p, from: nil))
        }
        return LineModel.shared.showsMore && down > height - 26
    }

    /// Follows the pointer until you let go. A click that doesn't move leaves it, and two put it back.
    fileprivate func drag(_ event: NSEvent) {
        guard let panel else { return }
        if event.clickCount == 2 { putBack(); return }
        let from = NSEvent.mouseLocation, start = panel.frame
        dragging = true
        while let e = panel.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            let now = NSEvent.mouseLocation, by = CGSize(width: now.x - from.x, height: now.y - from.y)
            if moved || hypot(by.width, by.height) > 3 {
                moved = true
                if let s = NSScreen.screens.first(where: { $0.frame.contains(now) }) { area = s.visibleFrame }
                // All of the line stays on the screen, and it likes the middle.
                let at = LinePlace.share(of: start.offsetBy(dx: by.width, dy: by.height), in: area)
                home = LinePlace.frame(x: at.x, y: at.y, in: area)
                if abs(home.midX - area.midX) < 10 { home.origin.x = (area.midX - home.width / 2).rounded() }
                panel.setFrame(home, display: true)
            }
            if e.type == .leftMouseUp { break }
        }
        dragging = false
        if moved {
            let at = LinePlace.share(of: home, in: area)
            ConfigStore.shared.config.lineX = at.x
            ConfigStore.shared.config.lineY = at.y
            fit(height)
        }
        moved = false
        LineModel.shared.refocus()
    }

    private func tearDown() {
        closing = false
        panel?.delegate = nil
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel?.close()
        panel = nil
        LineModel.shared.closed()
    }

    /// You went on with something else. While a program runs, it stays so you can watch.
    func windowDidResignKey(_ notification: Notification) { if !LineModel.shared.running { close() } }
}

final class LinePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { LineWindow.shared.close() }

    /// Before the text field, which would keep the arrows and Tab for itself.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, LineWindow.shared.holds(event) { LineWindow.shared.drag(event); return }
        if event.type == .keyDown {
            if event.keyCode == 53 { cancelOperation(nil); return }
            let composing = (firstResponder as? NSTextView)?.hasMarkedText() ?? false
            if LineModel.shared.key(event, composing: composing) { return }
            // The output was clicked, to copy from it. Typing goes on in the line.
            if let output = firstResponder as? NSTextView, !output.isEditable, event.modifierFlags.isDisjoint(with: [.command, .control]) {
                LineModel.shared.refocus()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.pass(event) }
                return
            }
        }
        super.sendEvent(event)
    }

    private func pass(_ event: NSEvent) { super.sendEvent(event) }

    /// ⌘ and Return, K and the like come here first.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        LineModel.shared.key(event, composing: false) || super.performKeyEquivalent(with: event)
    }
}
