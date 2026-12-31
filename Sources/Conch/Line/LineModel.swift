// The command line's memory: what's typed, where it runs, what came out, and what you ran before.
import AppKit
import SwiftUI

@MainActor
final class LineModel: ObservableObject {
    static let shared = LineModel()

    @Published var typed = ""
    @Published private(set) var folder = NSHomeDirectory()
    /// The command that runs or ran last.
    @Published private(set) var command = ""
    @Published private(set) var output = NSAttributedString()
    @Published private(set) var running = false
    /// How it ended. Nil before the first one, and while one runs.
    @Published private(set) var status: Int32?
    /// The program waits for a password.
    @Published private(set) var secret = false
    /// Something to say under the line: names for Tab, or why it didn't start.
    @Published private(set) var note: String?
    /// It wants a whole window, so it's better off in a terminal app.
    @Published private(set) var needsWindow = false
    @Published private(set) var cut = false
    /// Goes up when the keyboard should go to the line again.
    @Published private(set) var focus = 0
    @Published private(set) var took: TimeInterval = 0

    private var shell: LineShell?
    /// The next command's shell, reading your settings meanwhile.
    private var next: LineShell?
    private var started = Date()
    private var watch: Timer?
    private var past: [String] = []
    private var at: Int?, begun = ""
    static let size: CGFloat = 12.5, columns = 88

    var hasOutput: Bool { output.length > 0 }
    var showsMore: Bool { hasOutput || running || status != nil || note != nil }

    private init() { past = Self.load() }

    func opened() {
        note = nil
        focus += 1
        if !FileManager.default.fileExists(atPath: folder) { folder = NSHomeDirectory() }
        prepare()
    }

    /// The line was put away: nothing waits without it.
    func closed() {
        next?.stop()
        next = nil
    }

    private func prepare() {
        guard !running, next == nil else { return }
        next = LineShell(in: folder, columns: Self.columns)
    }

    func refocus() { focus += 1 }

    // MARK: Running

    func submit() {
        if running {
            shell?.send(typed + "\n")
            typed = ""
            return
        }
        let line = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return }
        remember(typed)
        typed = ""
        switch line {
        case "clear": clear()
        case "exit", "logout": LineWindow.shared.close()
        default:
            if LineWords.needsWindow(line) != nil { handOff(line) } else { run(line) }
        }
    }

    /// Runs it here, whatever it is.
    func run(_ line: String) {
        command = line
        output = NSAttributedString()
        status = nil
        note = nil
        needsWindow = false
        cut = false
        started = Date()
        let waiting = next?.isReady == true ? next : nil
        next = nil
        guard let s = waiting ?? LineShell(in: folder, columns: Self.columns) else {
            note = "macOS couldn’t start another terminal session."
            return
        }
        shell = s
        running = true
        s.run(line, update: { [weak self] in self?.show($0) }, ended: { [weak self] in self?.end($0, $1) })
        let t = Timer(timeInterval: 0.25, repeats: true) { _ in MainActor.assumeIsolated { LineModel.shared.look() } }
        RunLoop.main.add(t, forMode: .common)
        watch = t
    }

    private func look() {
        let asks = shell?.asksForPassword ?? false
        if asks != secret { secret = asks; typed = ""; focus += 1 }
    }

    private func show(_ s: LineScreen) {
        guard running else { return }
        if s.wantsScreen, !needsWindow {
            needsWindow = true
            shell?.stop()
        }
        guard !needsWindow else { return }
        output = s.drawn(size: Self.size)
        cut = s.cut
    }

    private func end(_ s: LineScreen, _ end: LineShell.End) {
        watch?.invalidate()
        watch = nil
        shell = nil
        if s.wantsScreen { needsWindow = true }
        output = needsWindow ? NSAttributedString() : s.drawn(size: Self.size)
        cut = s.cut
        if let f = end.folder, FileManager.default.fileExists(atPath: f) { folder = f }
        took = Date().timeIntervalSince(s.began ?? started)
        running = false
        status = end.status
        if secret { secret = false; typed = "" }
        focus += 1
        if LineWindow.shared.isOpen { prepare() }
    }

    /// Runs the command in your terminal app instead.
    func handOff(_ line: String) {
        guard LineHandOff.open(line, in: folder) else { note = "The terminal app didn’t open."; return }
        clear()
        LineWindow.shared.close()
    }

    func interrupt() { shell?.interrupt() }
    func endOfInput() { shell?.send("\u{4}") }

    /// The app quits: don't leave the program behind.
    func quit() { shell?.stop(); next?.stop() }

    func clear() {
        guard !running else { return }
        output = NSAttributedString()
        command = ""
        status = nil
        note = nil
        needsWindow = false
    }

    // MARK: Keys

    /// True if the key did something here and the text field shouldn't have it.
    func key(_ event: NSEvent, composing: Bool) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        switch (event.keyCode, flags) {
        case (8, .control): if running { interrupt() } else { typed = "" }
        case (2, .control): if running { endOfInput() } else { LineWindow.shared.close() }
        case (40, .command), (37, .control): clear()
        case (36, .command):
            let line = typed.trimmingCharacters(in: .whitespaces).isEmpty ? command : typed
            guard !running, !line.isEmpty else { return false }
            remember(line)
            typed = ""
            handOff(line)
        case (126, []) where !composing && !running: older()
        case (125, []) where !composing && !running: newer()
        case (48, []) where !composing && !running: complete()
        default: return false
        }
        return true
    }

    private func complete() {
        guard let c = LineWords.complete(typed, in: folder) else { NSSound.beep(); return }
        if c.line == typed || !c.others.isEmpty {
            let names = c.others.prefix(12).joined(separator: "   ")
            note = c.others.isEmpty ? nil : names + (c.others.count > 12 ? "   and \(c.others.count - 12) more" : "")
        } else { note = nil }
        typed = c.line
    }

    // MARK: Before

    private func older() {
        guard !past.isEmpty else { return }
        if at == nil { begun = typed }
        let next = max(0, (at ?? past.count) - 1)
        at = next
        typed = past[next]
    }

    private func newer() {
        guard let now = at else { return }
        at = now + 1 < past.count ? now + 1 : nil
        typed = at.map { past[$0] } ?? begun
    }

    /// One that starts with a space isn't kept, as in zsh.
    private func remember(_ line: String) {
        at = nil
        guard !line.hasPrefix(" ") else { return }
        let line = line.trimmingCharacters(in: .whitespacesAndNewlines)
        past.removeAll { $0 == line }
        past.append(line)
        past = Array(past.suffix(200))
        guard !Demo.isOn, let data = try? JSONEncoder().encode(past) else { return }
        try? data.write(to: Self.file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Self.file.path)
    }

    var remembers: Bool { !past.isEmpty }
    func forget() {
        past = []
        at = nil
        try? FileManager.default.removeItem(at: Self.file)
        objectWillChange.send()
    }

    private static let file = Sandbox.dataDirectory.appendingPathComponent("line-history.json")
    private static func load() -> [String] {
        guard !Demo.isOn, let data = try? Data(contentsOf: file) else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }
}
