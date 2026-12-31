// Runs one command in your own shell, in a real terminal session (a "pty"): programs show colours
// and progress, can ask questions and passwords, and ⌃C stops them, as in Terminal. It's started
// before there's a command, so your settings are read by the time you've typed one.
import Darwin
import Foundation

final class LineShell: @unchecked Sendable {   // everything that changes stays on `queue`
    struct End: Sendable {
        let status: Int32
        /// Where the command left you.
        let folder: String?
    }

    private let queue = DispatchQueue(label: "conch.line", qos: .userInitiated)
    private var update: (@MainActor (LineScreen) -> Void)?
    private var ended: (@MainActor (LineScreen, End) -> Void)?
    /// The command goes to the shell through this.
    private var teller: Int32 = -1
    private var screen: LineScreen
    private var pid: pid_t = 0, master: Int32 = -1
    private var reader: DispatchSourceRead?, exit: DispatchSourceProcess?
    private var showing = false, done = false
    private var interrupts = 0

    /// The shell from System Settings, if it's one this knows how to talk to.
    static let path: String = {
        let own = getpwuid(getuid()).flatMap { String(cString: $0.pointee.pw_shell) } ?? "/bin/zsh"
        return ["zsh", "bash"].contains((own as NSString).lastPathComponent) && access(own, X_OK) == 0 ? own : "/bin/zsh"
    }()

    /// Where the shell listens for its command. macOS's bash closes 3 to 19 when it starts, and zsh
    /// can't let go of one with two digits.
    private static func ear(_ shell: String) -> Int32 { shell.hasSuffix("bash") ? 25 : 3 }

    /// Says when your settings are read and where you are at the end. In between it's only your
    /// command, read after your aliases are there.
    static func script(token: String, ear: Int32) -> String {
        """
        IFS= read -r -d '' conch_line <&\(ear); exec \(ear)<&-
        trap 'printf "\\033]\(token);in;%s\\007" "$PWD"' EXIT
        printf '\\033]\(token);go\\007'
        eval "$conch_line"
        """
    }

    /// What the command finds around it. Long output goes on instead of waiting for a key.
    static func surroundings(_ shell: String, from own: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
        var e = own.filter { !$0.key.hasPrefix("CONCH") && !$0.key.hasPrefix("__CF") && !$0.key.hasPrefix("XPC_") }
        e["TERM"] = "xterm-256color"
        e["COLORTERM"] = "truecolor"
        e["TERM_PROGRAM"] = "Conch"
        e["CLICOLOR"] = "1"
        e["SHELL"] = shell
        for pager in ["PAGER", "GIT_PAGER", "MANPAGER", "SYSTEMD_PAGER"] { e[pager] = "cat" }
        // An app from the Finder isn't told your language, and then anything but plain letters breaks.
        if e["LANG"] == nil, e["LC_ALL"] == nil {
            let here = Locale.current.identifier.components(separatedBy: "@")[0]
            e["LANG"] = Locale.availableIdentifiers.contains(here) && here.contains("_") && !here.contains("-") ? here + ".UTF-8" : "en_US.UTF-8"
        }
        return e
    }

    /// Starts the shell, which then waits for `run`. Nil if macOS has no session to spare.
    init?(in folder: String, columns: Int, shell: String = LineShell.path) {
        let token = "7770;" + UUID().uuidString
        screen = LineScreen(token: token, rows: 40)
        let ear = Self.ear(shell)
        var ends: [Int32] = [-1, -1]
        guard pipe(&ends) == 0 else { return nil }
        let listener = ends[0]
        teller = ends[1]
        _ = fcntl(teller, F_SETFD, FD_CLOEXEC)
        _ = fcntl(teller, F_SETNOSIGPIPE, 1)

        // Between the fork and the new program only plain system calls are safe, so all of this is ready before.
        let words = [shell, "-l", "-i", "-c", Self.script(token: token, ear: ear)]
        let argv: [UnsafeMutablePointer<CChar>?] = words.map { strdup($0) } + [nil]
        let envp: [UnsafeMutablePointer<CChar>?] = Self.surroundings(shell).map { strdup($0.key + "=" + $0.value) } + [nil]
        let file = strdup(shell), place = strdup(folder)
        defer { (argv + envp + [file, place]).forEach { free($0) } }
        var size = winsize(ws_row: 40, ws_col: UInt16(max(20, min(400, columns))), ws_xpixel: 0, ws_ypixel: 0)
        var none = sigset_t()
        sigemptyset(&none)

        let child = argv.withUnsafeBufferPointer { argv in
            envp.withUnsafeBufferPointer { envp in
                let child = forkpty(&master, nil, nil, &size)
                if child == 0 {
                    // This app ignores these to quit cleanly, and a new program would inherit that.
                    signal(SIGINT, SIG_DFL); signal(SIGTERM, SIG_DFL); signal(SIGHUP, SIG_DFL); signal(SIGPIPE, SIG_DFL)
                    sigprocmask(SIG_SETMASK, &none, nil)
                    if listener != ear { dup2(listener, ear) }
                    var fd: Int32 = 3
                    while fd < 1024 { if fd != ear { close(fd) }; fd += 1 }
                    _ = chdir(place)
                    execve(file, argv.baseAddress, envp.baseAddress)
                    _exit(127)
                }
                return child
            }
        }
        close(listener)
        guard child > 0 else { close(teller); return nil }
        pid = child
        _ = fcntl(master, F_SETFL, fcntl(master, F_GETFL) | O_NONBLOCK)
        _ = fcntl(master, F_SETFD, FD_CLOEXEC)

        let reader = DispatchSource.makeReadSource(fileDescriptor: master, queue: queue)
        reader.setEventHandler { [weak self] in self?.readSome() }
        reader.setCancelHandler { [master] in close(master) }
        let exit = DispatchSource.makeProcessSource(identifier: child, eventMask: .exit, queue: queue)
        exit.setEventHandler { [self] in finish() }   // holds on to this until the command is over
        self.reader = reader
        self.exit = exit
        reader.resume()
        exit.resume()
    }

    /// Still there to take a command.
    var isReady: Bool { queue.sync { !done && teller >= 0 } }

    /// Gives it its one command. Both callbacks come on the main thread.
    func run(_ command: String, update: @escaping @MainActor (LineScreen) -> Void, ended: @escaping @MainActor (LineScreen, End) -> Void) {
        queue.async { [self] in
            self.update = update
            self.ended = ended
            guard teller >= 0 else { return }
            put(command.replacingOccurrences(of: "\0", with: "") + "\0", into: teller)
            close(teller)
            teller = -1
        }
    }

    // MARK: Reading

    /// False once there's nothing more to come.
    @discardableResult private func readOnce() -> Bool {
        var bytes = [UInt8](repeating: 0, count: 65536)
        let n = Darwin.read(master, &bytes, bytes.count)
        guard n > 0 else { return false }
        screen.read(Data(bytes[..<n]))
        return true
    }

    private func readSome() {
        guard !done else { return }
        if !readOnce(), errno != EAGAIN, errno != EINTR { reader?.suspendOnce(&paused) }
        show()
    }
    private var paused = false

    /// Ten times a second at most, however much it prints.
    private func show() {
        guard !showing, !done, update != nil else { return }
        showing = true
        queue.asyncAfter(deadline: .now() + 0.1) { [self] in
            showing = false
            guard !done else { return }
            let now = screen, tell = update
            DispatchQueue.main.async { MainActor.assumeIsolated { tell?(now) } }
        }
    }

    private func finish() {
        guard !done else { return }
        var status: Int32 = 0
        guard waitpid(pid, &status, WNOHANG) == pid else {
            queue.asyncAfter(deadline: .now() + 0.05) { [self] in finish() }
            return
        }
        // What it said last can still be on its way.
        var more = 0
        while more < 200, readOnce() { more += 1 }
        done = true
        if paused { paused = false; reader?.resume() }   // a source must be running to be let go
        reader?.cancel()
        exit?.cancel()
        reader = nil
        exit = nil
        if teller >= 0 { close(teller); teller = -1 }
        let tell = ended
        let end = End(status: status & 0x7F == 0 ? (status >> 8) & 0xFF : 128 + (status & 0x7F), folder: screen.folder), last = screen
        DispatchQueue.main.async { MainActor.assumeIsolated { tell?(last, end) } }
    }

    // MARK: Talking back

    /// What you type while it runs goes to the program.
    func send(_ text: String) {
        queue.async { [self] in
            if !done { put(text, into: master) }
        }
    }

    private func put(_ text: String, into file: Int32) {
        var left = Array(text.utf8)[...]
        while !left.isEmpty {
            let n = left.withUnsafeBytes { write(file, $0.baseAddress, $0.count) }
            guard n > 0 else { if errno == EINTR { continue }; return }
            left = left.dropFirst(n)
        }
    }

    /// ⌃C. A program that doesn't listen is ended the third time.
    func interrupt() {
        send("\u{3}")
        queue.async { [self] in
            interrupts += 1
            if interrupts >= 3 { kill(pid, SIGKILL); endFront(SIGKILL) }
        }
    }

    /// Ends it, and what it started, at once.
    func stop() {
        queue.async { [self] in
            guard !done else { return }
            endFront(SIGTERM)
            kill(pid, SIGHUP)
            queue.asyncAfter(deadline: .now() + 1) { [self] in if !done { endFront(SIGKILL); kill(pid, SIGKILL) } }
        }
    }

    private func endFront(_ signal: Int32) {
        let front = tcgetpgrp(master)
        if front > 1, front != getpgrp() { killpg(front, signal) }
    }

    /// It's asking for a password: what's typed isn't shown.
    var asksForPassword: Bool {
        queue.sync {
            var t = termios()
            guard !done, tcgetattr(master, &t) == 0 else { return false }
            return t.c_lflag & tcflag_t(ECHO) == 0 && t.c_lflag & tcflag_t(ICANON) != 0
        }
    }
}

private extension DispatchSourceRead {
    /// At the end of the output the source would fire forever.
    func suspendOnce(_ paused: inout Bool) { if !paused { paused = true; suspend() } }
}
