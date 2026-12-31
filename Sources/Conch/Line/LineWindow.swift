// The command line's window: one line in the upper part of the screen you're on, with the output
// under it. It takes the keyboard without bringing this app to the front, so what you were doing
// stays where it is.
import AppKit
import SwiftUI

@MainActor
final class LineWindow: NSObject, NSWindowDelegate {
    static let shared = LineWindow()
    static let size = CGSize(width: 760, height: 560)

    private var panel: LinePanel?
    private var closing = false
    var isOpen: Bool { panel != nil && !closing }

    func toggle() { isOpen ? close() : open() }

    func open() {
        if closing { tearDown() }
        guard panel == nil else { return }
        CardPopover.shared.hide(force: true)
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let v = screen.visibleFrame, size = CGSize(width: min(Self.size.width, v.width - 20), height: min(Self.size.height, v.height * 0.86))
        let top = v.maxY - v.height * 0.14
        let frame = NSRect(x: (v.midX - size.width / 2).rounded(), y: (top - size.height).rounded(), width: size.width, height: size.height)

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
