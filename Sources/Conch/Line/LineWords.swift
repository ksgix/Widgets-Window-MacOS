// Reads a command without running it: which programs it starts, and what Tab could add.
import Foundation

enum LineWords {
    /// Programs that take over the whole window.
    static let whole: Set<String> = ["vim", "vi", "nvim", "view", "vimdiff", "nano", "pico", "emacs", "micro", "hx", "less", "more", "most", "top", "htop", "btop", "ssh", "mosh", "telnet",
                                     "sftp", "ftp", "tmux", "screen", "zellij", "mc", "nnn", "ranger", "yazi", "lazygit", "lazydocker", "tig", "gitui", "fzf", "watch", "claude", "codex", "gemini", "k9s", "ncdu", "visudo", "vipw"]
    /// These only do without a file or a question to work on.
    static let alone: Set<String> = ["python", "python3", "node", "irb", "ruby", "swift", "lua", "ghci", "psql", "mysql", "sqlite3", "redis-cli", "bc", "zsh", "bash", "sh", "fish", "su", "login"]
    /// Words that stand before the program.
    private static let before: Set<String> = ["sudo", "command", "exec", "time", "nohup", "env", "nice", "builtin", "noglob", "then", "do", "else", "if", "while", "!"]

    /// The commands in a line, each as its words, without quotes.
    static func commands(_ line: String) -> [[String]] {
        var all: [[String]] = [], words: [String] = [], word = "", inWord = false
        var quote: Character?, escaped = false
        func endWord() { if inWord { words.append(word) }; word = ""; inWord = false }
        func endCommand() { endWord(); if !words.isEmpty { all.append(words) }; words = [] }
        for c in line {
            if escaped { word.append(c); escaped = false; continue }
            if c == "\\", quote != "'" { escaped = true; inWord = true; continue }
            if let q = quote { if c == q { quote = nil } else { word.append(c) }; continue }
            switch c {
            case "'", "\"": quote = c; inWord = true
            case " ", "\t": endWord()
            case "|", ";", "&", "\n", "(", ")", "{", "}": endCommand()
            default: word.append(c); inWord = true
            }
        }
        endCommand()
        return all
    }

    /// `sudo`, `NAME=value`, or a switch for one of those.
    private static func stands(_ word: String, before later: Bool) -> Bool {
        if before.contains(word) { return true }
        if word.hasPrefix("-") { return later }
        return word.contains("=") && !word.hasPrefix("=") && !word.hasPrefix("/")
    }

    /// A program that needs a window of its own, or nil.
    static func needsWindow(_ line: String) -> String? {
        for words in commands(line) {
            var rest = words[...]
            while let w = rest.first, stands(w, before: rest.startIndex > 0) { rest = rest.dropFirst() }
            guard let first = rest.first else { continue }
            let name = (first as NSString).lastPathComponent, arguments = rest.dropFirst()
            // Asking for its version or its help isn't using it.
            if arguments.contains(where: { ["--version", "-V", "--help"].contains($0) }) { continue }
            if whole.contains(name) {
                // `ssh host command` answers and is done, and so does `claude -p`.
                if name == "ssh", sshCommand(Array(arguments)) { continue }
                if ["claude", "gemini"].contains(name), arguments.contains(where: { ["-p", "--print"].contains($0) }) { continue }
                if name == "codex", arguments.first == "exec" { continue }
                if name == "top", arguments.contains("-l") { continue }
                return name
            }
            if alone.contains(name), arguments.isEmpty, words == commands(line).first, !line.contains("|"), !line.contains("<") { return name }
        }
        return nil
    }

    /// Whether something comes after the server's name. `-p 2222` and the like take the next word with
    /// them, and `-t` asks for a window even then. `-N`, `-f`, `-G` and `-Q` never show one.
    private static func sshCommand(_ words: [String]) -> Bool {
        var rest = words[...], servers = 0
        while let w = rest.popFirst() {
            // The second word that isn't a switch starts the command, and the rest is the command's own.
            guard w.hasPrefix("-"), w.count > 1 else { if servers == 1 { return true }; servers = 1; continue }
            if w == "--" { continue }
            for (i, c) in w.dropFirst().enumerated() {
                if "tT".contains(c) { if c == "t" { return false }; continue }
                if "NfGQV".contains(c) { return true }
                if "BbcDEeFIiJLlmOoPpRSWw".contains(c) {
                    if i == w.count - 2 { _ = rest.popFirst() }
                    break
                }
            }
        }
        return false
    }

    // MARK: Tab

    /// The last word with the rest of a file's name, and what else it could be if there are several.
    static func complete(_ line: String, in folder: String, home: String = NSHomeDirectory()) -> (line: String, others: [String])? {
        // Where the last word starts: after a space that isn't escaped.
        var start = line.startIndex, escaped = false
        for i in line.indices {
            if escaped { escaped = false } else if line[i] == "\\" { escaped = true } else if " |;&=<>".contains(line[i]) { start = line.index(after: i) }
        }
        let typed = String(line[start...]).replacingOccurrences(of: "\\", with: "")
        guard !typed.contains("\""), !typed.contains("'") else { return nil }
        let cut = typed.lastIndex(of: "/").map { typed.index(after: $0) } ?? typed.startIndex
        let place = String(typed[..<cut]), begun = String(typed[cut...])
        if typed == "~" { return (line + "/", []) }
        let path = place.isEmpty ? folder : place.hasPrefix("~/") ? home + place.dropFirst(1) : place.hasPrefix("/") ? place : folder + "/" + place
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: path) else { return nil }
        // `cd` only goes to folders.
        let onlyFolders = commands(String(line[..<start])).last?.first == "cd"
        func isFolder(_ n: String) -> Bool { var d: ObjCBool = false; return FileManager.default.fileExists(atPath: path + "/" + n, isDirectory: &d) && d.boolValue }
        let small = begun.lowercased(), dots = begun.hasPrefix(".")
        let found = names.filter { n in
            guard n.lowercased().hasPrefix(small), dots || !n.hasPrefix(".") else { return false }
            return !onlyFolders || isFolder(n)
        }
        .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        guard let first = found.first else { return nil }
        var same = first
        for n in found.dropFirst() { while !n.lowercased().hasPrefix(same.lowercased()) { same.removeLast() } }
        if same.count < begun.count { same = begun }
        var end = place + same
        if found.count == 1, isFolder(first) { end += "/" }
        let safe = end.map { " \\()&;|<>'\"$`*?[]#!".contains($0) ? "\\" + String($0) : String($0) }.joined()
        return (String(line[..<start]) + safe + (found.count == 1 && !end.hasSuffix("/") ? " " : ""), found.count > 1 ? found : [])
    }

    /// In single quotes, for a shell.
    static func quoted(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }

    /// "~/Code/conch" for a folder in your home.
    static func short(_ folder: String, home: String = NSHomeDirectory()) -> String {
        folder == home ? "~" : folder.hasPrefix(home + "/") ? "~" + folder.dropFirst(home.count) : folder
    }
}
