// Starts a program in a terminal session of its own (a "pty"). The command line and the terminal
// widget both use it.
import Darwin
import Foundation

enum Pty {
    struct Child {
        let pid: pid_t
        /// This side of the session: what's written here is typed, what's read here is what it says.
        let master: Int32
    }

    /// `words` starts with the name the program sees for itself. `ear` is one more file it gets, and
    /// under which number. Nil if macOS has no session to spare.
    static func start(_ program: String, _ words: [String], _ around: [String: String], in folder: String, rows: Int, columns: Int, ear: (file: Int32, number: Int32)? = nil) -> Child? {
        // Between the fork and the new program only plain system calls are safe, so all of this is ready before.
        let argv: [UnsafeMutablePointer<CChar>?] = words.map { strdup($0) } + [nil]
        let envp: [UnsafeMutablePointer<CChar>?] = around.map { strdup($0.key + "=" + $0.value) } + [nil]
        let file = strdup(program), place = strdup(folder)
        defer { (argv + envp + [file, place]).forEach { free($0) } }
        var size = Self.size(rows, columns)
        var none = sigset_t()
        sigemptyset(&none)
        let from = ear?.file ?? -1, to = ear?.number ?? -1
        var master: Int32 = -1

        let child = argv.withUnsafeBufferPointer { argv in
            envp.withUnsafeBufferPointer { envp in
                let child = forkpty(&master, nil, nil, &size)
                if child == 0 {
                    // This app ignores these to quit cleanly, and a new program would inherit that.
                    signal(SIGINT, SIG_DFL); signal(SIGTERM, SIG_DFL); signal(SIGHUP, SIG_DFL); signal(SIGPIPE, SIG_DFL)
                    sigprocmask(SIG_SETMASK, &none, nil)
                    if from >= 0, from != to { dup2(from, to) }
                    var fd: Int32 = 3
                    while fd < 1024 { if fd != to { close(fd) }; fd += 1 }
                    _ = chdir(place)
                    execve(file, argv.baseAddress, envp.baseAddress)
                    _exit(127)
                }
                return child
            }
        }
        guard child > 0 else { return nil }
        _ = fcntl(master, F_SETFL, fcntl(master, F_GETFL) | O_NONBLOCK)
        _ = fcntl(master, F_SETFD, FD_CLOEXEC)
        return Child(pid: child, master: master)
    }

    static func size(_ rows: Int, _ columns: Int) -> winsize {
        winsize(ws_row: UInt16(max(1, min(1000, rows))), ws_col: UInt16(max(2, min(1000, columns))), ws_xpixel: 0, ws_ypixel: 0)
    }

    /// How a program ended, as shells count it: 128 and more for a signal.
    static func status(_ raw: Int32) -> Int32 { raw & 0x7F == 0 ? (raw >> 8) & 0xFF : 128 + (raw & 0x7F) }
}
