// The system-wide shortcuts. Carbon's hot keys need no permission, and the key press
// doesn't reach the app you're in.
import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    /// `NSEvent.ModifierFlags` raw value: only ⌘ ⌥ ⌃ ⇧.
    var modifiers: UInt
    /// The key as typed on the keyboard it was recorded on, e.g. "W".
    var key: String

    static let standard = Shortcut(keyCode: UInt32(kVK_ANSI_W), modifiers: NSEvent.ModifierFlags.option.rawValue, key: "W")
    static let line = Shortcut(keyCode: UInt32(kVK_ANSI_T), modifiers: NSEvent.ModifierFlags.option.rawValue, key: "T")
    static let allowed: NSEvent.ModifierFlags = [.command, .option, .control, .shift]

    private var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers) }

    var label: String {
        (flags.contains(.control) ? "⌃" : "") + (flags.contains(.option) ? "⌥" : "")
            + (flags.contains(.shift) ? "⇧" : "") + (flags.contains(.command) ? "⌘" : "") + key
    }

    var carbonModifiers: UInt32 {
        var m = 0
        if flags.contains(.command) { m |= cmdKey }
        if flags.contains(.option) { m |= optionKey }
        if flags.contains(.control) { m |= controlKey }
        if flags.contains(.shift) { m |= shiftKey }
        return UInt32(m)
    }

    /// Nil unless the press includes ⌘, ⌥ or ⌃: a plain letter would make that key unusable.
    init?(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection(Self.allowed)
        guard !flags.isDisjoint(with: [.command, .option, .control]) else { return nil }
        let typed = event.charactersIgnoringModifiers?.uppercased() ?? ""
        let named: [Int: String] = [kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_LeftArrow: "←", kVK_RightArrow: "→",
                                    kVK_UpArrow: "↑", kVK_DownArrow: "↓"]
        self.init(keyCode: UInt32(event.keyCode), modifiers: flags.rawValue, key: named[Int(event.keyCode)] ?? typed)
        if key.isEmpty { return nil }
    }

    init(keyCode: UInt32, modifiers: UInt, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }
}

@MainActor
final class HotKey: ObservableObject {
    /// Shows and hides the widgets.
    static let widgets = HotKey(1)
    /// Shows and hides the command line.
    static let line = HotKey(2)
    private static let all = [widgets, line]

    /// Set when macOS refuses the shortcut, usually because another app has it.
    @Published private(set) var problem: String?
    var action: (() -> Void)?
    private let number: UInt32
    private var ref: EventHotKeyRef?
    private static var handler: EventHandlerRef?

    private init(_ number: UInt32) { self.number = number }

    func register(_ shortcut: Shortcut) {
        unregister()
        if Self.handler == nil {
            var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
                var id = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
                let pressed = id.id
                MainActor.assumeIsolated { HotKey.all.first { $0.number == pressed }?.action?() }
                return noErr
            }, 1, &type, nil, &Self.handler)
        }
        let id = EventHotKeyID(signature: OSType(0x444B_5944), id: number)   // "DKYD"
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.carbonModifiers, id, GetApplicationEventTarget(), 0, &ref)
        problem = status == noErr ? nil : "\(shortcut.label) is already taken, here or by another app. Choose another shortcut."
    }

    func unregister() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        problem = nil
    }
}
