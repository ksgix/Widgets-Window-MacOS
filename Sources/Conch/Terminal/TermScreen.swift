// The picture of a terminal, drawn by SwiftTerm (MIT licence, see Resources/SwiftTerm-LICENSE.txt).
// The only file that knows SwiftTerm: it has names, such as Color, that SwiftUI has too.
import AppKit
import SwiftTerm

@MainActor
final class TermScreen: TerminalView {
    /// What's typed, for the program.
    var typed: ([UInt8]) -> Void = { _ in }
    var resized: (_ rows: Int, _ columns: Int) -> Void = { _, _ in }
    var focused: (Bool) -> Void = { _ in }
    private let ear = Ear()

    init() {
        // Large enough for a program that starts before the widget has its place.
        super.init(frame: CGRect(x: 0, y: 0, width: 640, height: 400), font: Self.face("", 12.5),
                   options: TerminalOptions(cursorStyle: .steadyBlock, scrollback: 5000))
        ear.screen = self
        terminalDelegate = ear
        // As in Terminal: ⌥ writes the signs that need it, such as @ and { on many keyboards.
        optionAsMetaKey = false
        nativeForegroundColor = NSColor(white: 0.93, alpha: 1)
        // The widget's own surface is behind it.
        nativeBackgroundColor = NSColor(white: 0.07, alpha: 1)
        backgroundOpacity = 0
        caretColor = NSColor(white: 0.9, alpha: 1)
        caretTextColor = .black
        selectedTextBackgroundColor = NSColor(srgbRed: 0.27, green: 0.42, blue: 0.68, alpha: 1)
        selectedTextForegroundColor = .white
        installColors((0..<16).map { Self.ink(LineScreen.colour(.code($0))) })
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    private static func ink(_ c: NSColor) -> SwiftTerm.Color {
        func part(_ v: CGFloat) -> UInt16 { UInt16(max(0, min(1, v)) * 65535) }
        return SwiftTerm.Color(red: part(c.redComponent), green: part(c.greenComponent), blue: part(c.blueComponent))
    }

    static func face(_ name: String, _ size: CGFloat) -> NSFont {
        (name.isEmpty ? nil : NSFont(name: name, size: size)) ?? .monospacedSystemFont(ofSize: size, weight: .regular)
    }

    /// Setting a font makes everything anew, so only when it's another one.
    func write(in name: String, size: CGFloat) {
        let new = Self.face(name, max(5, (size * 4).rounded() / 4))
        if new != font { font = new }
    }

    var rows: Int { getTerminal().rows }
    var columns: Int { getTerminal().cols }
    /// All that's there, the lines that scrolled away too.
    var text: String { String(decoding: getTerminal().getBufferAsData(), as: UTF8.self) }

    func say(_ bytes: [UInt8]) { feed(byteArray: bytes[...]); showBar() }
    /// As new, for the next program.
    func wipe() { feed(text: "\u{1B}c"); clearScrollback(); showBar() }

    /// No scroll bar where there's nothing to scroll.
    private func showBar() {
        let bar = subviews.first { $0 is NSScroller }
        if bar?.isHidden == canScroll { bar?.isHidden = !canScroll }
    }

    override var hasFocus: Bool {
        get { super.hasFocus }
        set { super.hasFocus = newValue; focused(newValue) }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard window?.firstResponder === self else { return super.performKeyEquivalent(with: event) }
        // ⌘K, as in Terminal: only the line you're on stays.
        if flags == .command, event.keyCode == 40 {
            clearScrollback()
            typed([0x0C])
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// ⌃C on a Russian or Greek keyboard says ⌃С or ⌃Ψ, which no program knows. The key's place counts
    /// then. The window asks before it hands over a key, as SwiftTerm doesn't.
    func latin(_ event: NSEvent) -> NSEvent {
        guard event.type == .keyDown, event.modifierFlags.intersection([.command, .shift, .option, .control]) == .control,
              let c = event.charactersIgnoringModifiers?.unicodeScalars.first?.value, c > 127, c < 0xF700,
              let key = Self.keys[event.keyCode], let code = key.asciiValue else { return event }
        return NSEvent.keyEvent(with: .keyDown, location: event.locationInWindow, modifierFlags: event.modifierFlags, timestamp: event.timestamp, windowNumber: event.windowNumber, context: nil,
                                characters: String(UnicodeScalar(code & 0x1F)), charactersIgnoringModifiers: String(key), isARepeat: event.isARepeat, keyCode: event.keyCode) ?? event
    }

    /// The letters by their keys' places on a US keyboard.
    private static let keys: [UInt16: Character] = [0: "a", 1: "s", 2: "d", 3: "f", 4: "h", 5: "g", 6: "z", 7: "x", 8: "c", 9: "v", 11: "b", 12: "q", 13: "w", 14: "e", 15: "r", 16: "y", 17: "t",
                                                    31: "o", 32: "u", 34: "i", 35: "p", 37: "l", 38: "j", 40: "k", 45: "n", 46: "m", 33: "[", 30: "]", 42: "\\"]

    /// A program can ask the number pad for codes instead of numbers, and Python does without reading
    /// them. As on other terminals with Num Lock on, a number stays a number.
    static func plain(_ b: [UInt8]) -> [UInt8] {
        guard b.count == 3, b[0] == 27, b[1] == UInt8(ascii: "O") else { return b }
        switch b[2] {
        case UInt8(ascii: "j")...UInt8(ascii: "y"): return [b[2] - 64]   // j is *, p is 0, y is 9
        case UInt8(ascii: "X"): return [UInt8(ascii: "=")]
        case UInt8(ascii: "M"): return [13]
        default: return b
        }
    }

    /// What the program asks for. It can be on a server that isn't yours, so it can't read or
    /// change the clipboard, and only web and mail addresses open, on a ⌘ click.
    @MainActor
    private final class Ear: @preconcurrency TerminalViewDelegate {
        weak var screen: TermScreen?
        func send(source: TerminalView, data: ArraySlice<UInt8>) { screen?.typed(TermScreen.plain(Array(data))) }
        func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) { screen?.resized(newRows, newCols) }
        func requestOpenLink(source: TerminalView, link: String, params: [String: String]) {
            guard let s = URL(string: link)?.scheme?.lowercased(), ["http", "https", "mailto"].contains(s) else { return }
            Apps.open(url: link, yours: true)
        }
        /// Only where you see what beeps.
        func bell(source: TerminalView) { if source.window?.isKeyWindow == true { NSSound.beep() } }
        func clipboardCopy(source: TerminalView, content: Data) {}
        func clipboardRead(source: TerminalView) -> Data? { nil }
        func setTerminalTitle(source: TerminalView, title: String) {}
        func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
        func scrolled(source: TerminalView, position: Double) {}
        func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}
    }
}
