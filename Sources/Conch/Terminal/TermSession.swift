// The terminals in the widgets. Each widget has its own, and it goes on while the widgets are
// closed: it ends when you type exit, remove the widget or quit Conch.
import AppKit
import SwiftUI

@MainActor
final class TermSession: ObservableObject {
    let id: String
    let screen = TermScreen()
    /// The program in front. Nil at the shell's own prompt.
    @Published private(set) var program: String?
    @Published private(set) var folder = ""
    /// How it ended. Nil while it runs.
    @Published private(set) var status: Int32?
    /// The keyboard goes here.
    @Published private(set) var typing = false
    /// macOS had no session to spare.
    @Published private(set) var failed = false

    /// Where the next one starts, and what's typed into it first.
    var place = "", first = ""
    private var talk: TermTalk?
    private var looking = false

    var runs: Bool { talk != nil }

    init(_ id: String) {
        self.id = id
        screen.typed = { [weak self] in self?.type($0) }
        screen.resized = { [weak self] in self?.talk?.resize(rows: $0, columns: $1) }
        screen.focused = { [weak self] on in
            guard let self else { return }
            // A view can't tell its widget something while the widget is being drawn.
            DispatchQueue.main.async { self.typing = on }
            if on { Terms.shared.last = id } else if Board.shared.isOpen, Terms.shared.last == id { Terms.shared.last = nil }
        }
    }

    /// Your own shell, whichever it is.
    nonisolated static let shell: String = {
        let own = getpwuid(getuid()).flatMap { String(cString: $0.pointee.pw_shell) } ?? ""
        return access(own, X_OK) == 0 ? own : "/bin/zsh"
    }()

    /// Does nothing if it already runs or was ended.
    func begin(shell: String = TermSession.shell, words: [String] = []) {
        guard talk == nil, status == nil, !failed else { return }
        let home = NSHomeDirectory()
        var isFolder: ObjCBool = false
        let start = FileManager.default.fileExists(atPath: place, isDirectory: &isFolder) && isFolder.boolValue ? place : home
        // A dash before its name makes it read your settings, as in Terminal.
        let child = Pty.start(shell, ["-" + (shell as NSString).lastPathComponent] + words, LineShell.surroundings(shell, whole: true), in: start, rows: screen.rows, columns: screen.columns)
        guard let child else { failed = true; return }
        folder = start
        talk = TermTalk(child, heard: { [weak self] in self?.hear($0) }, ended: { [weak self] in self?.end($0) })
        let line = first.trimmingCharacters(in: .whitespacesAndNewlines)
        if !line.isEmpty, let talk { type(line, into: talk) }
    }

    /// Once the prompt is there, as you would. Typed any sooner, the line shows twice.
    private func type(_ line: String, into talk: TermTalk) {
        Task { @MainActor [weak self] in
            // A shell that never says it's ready gets it anyway.
            for _ in 0..<100 where !talk.waitsForYou { try? await Task.sleep(for: .milliseconds(50)) }
            guard let self, self.talk === talk else { return }
            talk.type(Array((line + "\r").utf8))
        }
    }

    func again() {
        guard talk == nil else { return }
        status = nil
        failed = false
        screen.wipe()
        begin()
    }

    private func type(_ bytes: [UInt8]) {
        if let talk { talk.type(bytes) } else if status != nil, bytes == [13] { again() }
    }

    private func hear(_ bytes: [UInt8]) {
        screen.say(bytes)
        // It said something, so it may have gone somewhere else. Asked once it's quiet, not all the time.
        guard !looking else { return }
        looking = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self else { return }
            looking = false
            look()
        }
    }

    private func look() {
        guard let now = talk?.look() else { return }
        if program != now.program { program = now.program }
        if let f = now.folder, folder != f { folder = f }
    }

    private func end(_ status: Int32) {
        talk = nil
        program = nil
        self.status = status
    }

    func stop() { talk?.stop() }
}

@MainActor
final class Terms {
    static let shared = Terms()
    private(set) var all: [String: TermSession] = [:]
    /// The one you typed in when the widgets closed. It gets the keyboard when they open again.
    var last: String?

    func session(_ id: String) -> TermSession {
        if let s = all[id] { return s }
        let s = TermSession(id)
        all[id] = s
        return s
    }

    /// Ends those of widgets that are gone. Not while the widgets are open, where ⌘Z can bring one back.
    func sweep() {
        guard !Board.shared.isOpen, !all.isEmpty else { return }
        let config = ConfigStore.shared.config
        let kept = config.widgetsOn ? Set(config.pages.flatMap(\.items).map(\.id)) : []
        for (id, s) in all where !kept.contains(id) {
            s.stop()
            all[id] = nil
            if last == id { last = nil }
        }
    }

    func quit() { all.values.forEach { $0.stop() } }

    /// What would be lost by quitting: programs, not a shell that waits.
    var busy: [String] { all.values.compactMap(\.program).sorted() }
}
