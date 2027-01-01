#if DEBUG
// Checks for the bar and the command line, part of `--check`. The commands here really run, in the
// shell this Mac has.
import AppKit
import SwiftUI

@MainActor
enum ShellChecks {
    typealias OK = (_ what: String, _ yes: Bool) -> Void

    static func run(_ ok: OK) {
        bar(ok)
        cards(ok)
        words(ok)
        tab(ok)
        screen(ok)
        for path in Set([LineShell.path, "/bin/zsh", "/bin/bash"]).sorted() {
            use = path
            shell { what, yes in ok((path as NSString).lastPathComponent + ": " + what, yes) }
        }
    }

    // MARK: The bar

    private static func bar(_ ok: OK) {
        let old = Data(#"{"pinnedApps":["a","b"],"iconSize":64,"autohide":true,"hideSystemDock":true,"weatherCity":"Lisbon","widgets":[{"kind":"github","enabled":true},{"kind":"nowplaying","enabled":false},{"kind":"claude","enabled":true},{"kind":"github","enabled":false}]}"#.utf8)
        let c = BarConfig.fromDockyard(old)
        ok("Dockyard's apps, size and habits carry over", c.pinnedApps == ["a", "b"] && c.iconSize == 64 && c.autohide)
        ok("Apple's Dock stays until asked", !c.hideSystemDock)
        ok("its cards keep their order", c.cards.prefix(2).map(\.kind) == [.github, .nowplaying] && c.cards[0].enabled && !c.cards[1].enabled)
        ok("each card once, new ones off", c.cards.count == CardKind.allCases.count && !c.cards.dropFirst(2).contains(where: \.enabled))
        var mine = BarConfig()
        mine.hideSystemDock = true
        mine.appIconColors = ["x": "mono"]
        mine.cards.swapAt(0, 3)
        let again = (try? JSONEncoder().encode(mine)).map(BarConfig.load)
        ok("the bar's settings read back as they were", again == mine)
        ok("a setting that can't be read doesn't take the others along", BarConfig.load(from: Data(#"{"iconSize":"big","showTrash":false}"#.utf8)) == { var b = BarConfig(); b.showTrash = false; return b }())
        ok("a size off the scale is brought back", BarConfig.load(from: Data(#"{"iconSize":900}"#.utf8)).iconSize == 80)

        let merged = SystemDockApps.merge(kept: ["safari", "mail", "new", "gone"], into: ["finder", "safari", "mail"], seen: ["safari", "mail", "gone"])
        ok("a new app in Apple's Dock comes along, one you removed doesn't", merged == ["finder", "safari", "mail", "new"])

        let list = """
        67) "Code" ASN:0x0-0x1:
            bundleID="com.microsoft.VSCode"
            bundle path="/Applications/Visual Studio Code.app"
            pid = 1 type="Foreground" (exited-with-subordinates)
            coalition: 32017    relatedCoalitionIDs: ( 30051)  relatedCoalitionPIDs: ( 10625)
        68) "Mail" ASN:0x0-0x2:
            bundleID="com.apple.mail"
            bundle path="/System/Applications/Mail.app"
            pid = 2 type="Foreground"
        """
        let left = LingeringApps.parse(list)
        ok("an app that left something running", left.count == 1 && left.first?.id == "com.microsoft.VSCode" && left.first?.coalitions == [32017, 30051])

        let t = FileManager.default.temporaryDirectory.appendingPathComponent("conch-check-\(getpid())")
        try? FileManager.default.createDirectory(at: t, withIntermediateDirectories: true)
        ok("an empty Trash", Trash.itemCount(in: t) == 0)
        try? Data().write(to: t.appendingPathComponent("a"))
        try? Data().write(to: t.appendingPathComponent(".DS_Store"))
        ok("a full Trash", Trash.itemCount(in: t) == 1)
        try? FileManager.default.removeItem(at: t)
    }

    /// Every card and its mini window can be drawn.
    private static func cards(_ ok: OK) {
        Stores.shared.keep([])   // fills in the made-up data
        for kind in CardKind.allCases {
            let face = NSHostingView(rootView: CardFace(kind: kind, h: 52)).fittingSize
            ok("the \(kind.rawValue) card is \(face)", face.height == 52 && abs(face.width - 52 * kind.aspect) <= 1)
            let more = NSHostingView(rootView: CardDetail(kind: kind)).fittingSize
            ok("the \(kind.rawValue) mini window is \(more)", more.width == 300 && more.height > 80 && more.height < 900)
        }
    }

    // MARK: The command line

    private static func words(_ ok: OK) {
        for (line, want) in [("vim notes.txt", "vim"), ("sudo vim /etc/hosts", "vim"), ("FOO=1 /usr/bin/top", "top"), ("ls | less", "less"), ("cd x && ssh box", "ssh"), ("python3", "python3"), ("sudo -E nano a", "nano"),
                             ("ssh -p 2222 box", "ssh"), ("ssh -p2222 box", "ssh"), ("ssh -i ~/.ssh/key -4 me@box", "ssh"), ("ssh box -p 22", "ssh"), ("ssh -vvAp 22 box", "ssh"), ("ssh -t box top", "ssh")] {
            ok("\(line) needs a window", LineWords.needsWindow(line) == want)
        }
        for line in ["ls -la", "echo vim", "git log", "ssh box uptime", "ssh -p 2222 box uptime", "ssh -i key -l me box ls -la", "ssh -4p22 box uptime", "ssh -N -L 80:a:80 box", "python3 a.py", "echo 1 | python3", "vim --version", "claude -p hi", "echo 'a | less'", "top -l 1", "grep less a", "cat \"my vim\""] {
            ok("\(line) doesn't", LineWords.needsWindow(line) == nil)
        }
        ok("words without their quotes", LineWords.commands(#"echo "a b" 'c;d' e\ f; ls"#) == [["echo", "a b", "c;d", "e f"], ["ls"]])
        ok("quotes for a shell", LineWords.quoted("it's") == #"'it'\''s'"#)
        ok("a short folder", LineWords.short("/Users/me/Code", home: "/Users/me") == "~/Code" && LineWords.short("/Users/me", home: "/Users/me") == "~" && LineWords.short("/Users/mel", home: "/Users/me") == "/Users/mel")
        let s = LineHandOff.script("vim it's", in: "/tmp/a b", file: "/tmp/f", shell: "/bin/zsh")
        ok("a file for the terminal app", s.hasPrefix("#!/bin/zsh -il\nrm -f -- '/tmp/f'\ncd -- '/tmp/a b'") && s.contains(#"eval 'vim it'\''s'"#))
    }

    private static func tab(_ ok: OK) {
        let files = FileManager.default, t = files.temporaryDirectory.appendingPathComponent("conch-tab-\(getpid())").path
        for d in ["Photos", "Projects/inner"] { try? files.createDirectory(atPath: t + "/" + d, withIntermediateDirectories: true) }
        for f in ["my file.txt", "Notes.md", ".hidden", "Phone.txt"] { files.createFile(atPath: t + "/" + f, contents: nil) }
        func c(_ line: String) -> String? { LineWords.complete(line, in: t, home: t)?.line }
        ok("Tab finishes a file", c("cat no") == "cat Notes.md ")
        ok("Tab escapes a space", c("cat my") == #"cat my\ file.txt "#)
        ok("Tab goes as far as it can", c("ls p") == "ls P" && LineWords.complete("ls Pho", in: t)?.others == ["Phone.txt", "Photos"])
        ok("cd only goes to folders", c("cd pho") == "cd Photos/")
        ok("Tab goes on inside a folder", c("ls Projects/") == "ls Projects/inner/")
        ok("Tab knows your home", c("ls ~/Pro") == "ls ~/Projects/")
        ok("Tab finds nothing", c("cat zz") == nil && c("cat .hid") == "cat .hidden ")
        try? files.removeItem(atPath: t)
    }

    private static func screen(_ ok: OK) {
        func show(_ s: String, rows: Int = 40) -> LineScreen { var l = LineScreen(token: "k", rows: rows); l.read(Data(s.utf8)); return l }
        ok("lines", show("a\r\nb").text == "a\nb")
        ok("a progress bar redraws its line", show("10%\r100%\r\u{1B}[Kdone").text == "done")
        ok("a shorter text over a longer one", show("abcdef\rxy").text == "xycdef")
        ok("two lines up and over", show("one\r\ntwo\r\n\u{1B}[2A\u{1B}[2KONE\r\n").text == "ONE\ntwo\n")
        ok("clear", show("a\r\nb\u{1B}[H\u{1B}[2Jc").text == "c")
        ok("a word printed over itself, as in man", show("N\u{8}NA\u{8}A").text == "NA")
        ok("titles and links aren't text", show("\u{1B}]0;title\u{7}\u{1B}]8;;https://x\u{1B}\\link\u{1B}]8;;\u{1B}\\").text == "link")
        ok("letters of every kind", show("Zoë 日本 👩‍👩‍👧 é e\u{301}").text == "Zoë 日本 👩‍👩‍👧 é e\u{301}")
        var half = LineScreen()
        for b in Array("日\u{1B}[31m本".utf8) { half.read(Data([b])) }
        ok("bytes one at a time", half.text == "日本" && half.lines[0][1].style.ink == .code(1))
        let red = show("\u{1B}[1;31mno\u{1B}[0m ok \u{1B}[38;5;208mx\u{1B}[48;2;1;2;3my")
        ok("colours", red.lines[0][0].style.bold && red.lines[0][0].style.ink == .code(1) && red.lines[0][3].style == LineScreen.Style())
        ok("more colours", red.lines[0][6].style.ink == .code(208) && red.lines[0][7].style.paper == .rgb(1, 2, 3))
        ok("vim wants the screen", show("\u{1B}[?1049h").wantsScreen && !show("\u{1B}[?25l\u{1B}[?2004h").wantsScreen)
        ok("the shell's own notes", show("noise\u{1B}]k;go\u{7}x\u{1B}]k;in;/tmp\u{7}").text == "x" && show("\u{1B}]k;in;/tmp\u{7}").folder == "/tmp")
        ok("nobody else's", show("noise\u{1B}]z;go\u{7}\u{1B}]7770;in;/tmp\u{7}").folder == nil)
        let many = show((1...2500).map { "\($0)\r\n" }.joined())
        ok("only the last lines are kept", many.lines.count == LineScreen.most && many.cut && many.text.hasSuffix("2500\n"))
        ok("wild numbers do no harm", show("\u{1B}[99999999999B\u{1B}[-5A\u{1B}[;;m\u{1B}[999Cx\u{1B}[9999P\u{1B}[K").lines.count < 60)
        ok("drawn without the empty end", show("a\r\nb\r\n\r\n").drawn(size: 12).string == "a\nb")
    }

    /// Runs a command here and waits for its end.
    private static var use = LineShell.path
    private static func go(_ line: String, in folder: String = "/usr", type: [(after: Double, text: String)] = [], stopAfter: Double? = nil) -> (screen: LineScreen, end: LineShell.End, asked: Bool)? {
        var result: (LineScreen, LineShell.End)?, asked = false
        guard let s = LineShell(in: folder, columns: 80, shell: use) else { return nil }
        s.run(line, update: { _ in }, ended: { result = ($0, $1) })
        for t in type { DispatchQueue.main.asyncAfter(deadline: .now() + t.after) { asked = asked || s.asksForPassword; s.send(t.text) } }
        if let stopAfter { DispatchQueue.main.asyncAfter(deadline: .now() + stopAfter) { s.interrupt() } }
        let until = Date().addingTimeInterval(20)
        while result == nil, Date() < until { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05)) }
        guard let result else { s.stop(); return nil }
        return (result.0, result.1, asked)
    }

    private static func shell(_ ok: OK) {
        let a = go("echo hello; pwd")
        ok("a command runs where you are: \(a?.screen.text ?? "nothing")", a?.screen.text == "hello\n/usr\n" && a?.end.status == 0)
        ok("cd carries over", go("cd lib && false").map { $0.end.folder == "/usr/lib" && $0.end.status == 1 } ?? false)
        ok("so does it before an exit", go("cd /; exit 7").map { $0.end.folder == "/" && $0.end.status == 7 } ?? false)
        ok("an unknown command", go("surely-not-a-command").map { $0.end.status == 127 && !$0.screen.isEmpty } ?? false)
        ok("it's a terminal, with colours and a size", go("test -t 0 && test -t 1 && echo $TERM; stty size").map { $0.screen.text.hasPrefix("xterm-256color\n40 80") } ?? false)
        ok("a pipe", go("printf 'b\\na\\n' | sort | tr '\\n' ' '").map { $0.screen.text.hasPrefix("a b") } ?? false)
        ok("letters of every kind go through", go("echo 'Zoë 日本'").map { $0.screen.text == "Zoë 日本\n" } ?? false)
        ok("quotes stay as typed", go(#"echo "it's" '$HOME' \"x\""#).map { $0.screen.text == "it's $HOME \"x\"\n" } ?? false)
        let answered = go("read x; echo got $x", type: [(1.5, "yes\n")])
        ok("an answer: \(answered?.screen.text ?? "nothing")", answered?.screen.text.contains("got yes") ?? false)
        ok("and no password asked", answered?.asked == false)
        let password = go("stty -echo; read x; stty echo; echo length ${#x}", type: [(1.5, "secret\n")])
        ok("a password isn't shown: \(password?.screen.text ?? "nothing")", password.map { $0.asked && $0.screen.text.contains("length 6") && !$0.screen.text.contains("secret") } ?? false)
        let began = Date(), stopped = go("sleep 30", stopAfter: 1.5)
        ok("⌃C stops it: \(stopped.map { "\($0.end.status)" } ?? "never") after \(Int(Date().timeIntervalSince(began))) s", stopped.map { $0.end.status == 130 } ?? false && Date().timeIntervalSince(began) < 10)
        ok("a lot of output", go("seq 1 60000").map { $0.screen.cut && $0.screen.text.hasSuffix("60000\n") } ?? false)
        ok("your own settings are read, and what they print isn't shown", go("alias conch_a='echo aliased'; eval conch_a").map { $0.screen.text == "aliased\n" } ?? false)
        ok("a line over several lines", go("for i in 1 2\ndo echo $i\ndone").map { $0.screen.text == "1\n2\n" } ?? false)
        if let s = LineShell(in: "/usr", columns: 80, shell: use) {
            let idle = Date()
            RunLoop.main.run(until: idle.addingTimeInterval(1.5))
            ok("one that waits is ready", s.isReady)
            s.stop()
            RunLoop.main.run(until: Date().addingTimeInterval(1.6))
            ok("and gone when it isn't needed", !s.isReady)
        } else { ok("a shell that waits", false) }
        ok("the last words of a quick one", go("printf end").map { $0.screen.text == "end" } ?? false)
    }
}
#endif
