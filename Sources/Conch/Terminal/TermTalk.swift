// The far side of a terminal: the program in its session, what it says, and what you type to it.
// Everything about the picture on screen is in `TermSession`.
import Darwin
import Foundation

final class TermTalk: @unchecked Sendable {   // everything that changes stays on `queue`, except `over`
    private let pid: pid_t, master: Int32
    private let queue = DispatchQueue(label: "conch.term", qos: .userInteractive)
    /// Typing has its own line, as a program that doesn't listen would hold up reading what it says.
    private let writer = DispatchQueue(label: "conch.term.type", qos: .userInteractive)
    private let heard: @MainActor ([UInt8]) -> Void, ended: @MainActor (Int32) -> Void
    private var reader: DispatchSourceRead?, exit: DispatchSourceProcess?
    private var resting = false
    private let lock = NSLock()
    private var over = false
    private var isOver: Bool { lock.lock(); defer { lock.unlock() }; return over }

    /// Both callbacks come on the main thread, `ended` last. It takes the exit status.
    init(_ child: Pty.Child, heard: @escaping @MainActor ([UInt8]) -> Void, ended: @escaping @MainActor (Int32) -> Void) {
        pid = child.pid
        master = child.master
        self.heard = heard
        self.ended = ended
        let reader = DispatchSource.makeReadSource(fileDescriptor: master, queue: queue)
        reader.setEventHandler { [weak self] in self?.read() }
        // After the last letter was typed: a closed number can be another file a moment later.
        reader.setCancelHandler { [writer, master] in writer.async { close(master) } }
        let exit = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: queue)
        exit.setEventHandler { [self] in finish() }   // holds on to this until the program is over
        self.reader = reader
        self.exit = exit
        reader.resume()
        exit.resume()
    }

    // MARK: Reading

    /// What's there now, up to 64 KB. False once there's nothing more to come.
    private func take(_ all: inout [UInt8]) -> Bool {
        var some = [UInt8](repeating: 0, count: 16384)
        while all.count < 65536 {
            let n = Darwin.read(master, &some, some.count)
            if n > 0 { all.append(contentsOf: some[..<n]); continue }
            return n < 0 && (errno == EAGAIN || errno == EINTR)
        }
        return true
    }

    /// One helping at a time: the next is read once this one is drawn, so a flood waits in the
    /// program instead of filling up the memory.
    private func read() {
        guard !isOver, !resting else { return }
        var all: [UInt8] = []
        let more = take(&all)
        rest(true)
        let heard = heard
        DispatchQueue.main.async { [self] in
            if !all.isEmpty { MainActor.assumeIsolated { heard(all) } }
            if more { queue.async { [self] in rest(false) } }
        }
    }

    private func rest(_ on: Bool) {
        guard on != resting, let reader else { return }
        resting = on
        if on { reader.suspend() } else { reader.resume() }
    }

    private func finish() {
        guard !isOver else { return }
        var raw: Int32 = 0
        guard waitpid(pid, &raw, WNOHANG) == pid else {
            queue.asyncAfter(deadline: .now() + 0.05) { [self] in finish() }
            return
        }
        // What it said last can still be on its way.
        var last: [UInt8] = []
        for _ in 0..<50 { var some: [UInt8] = []; let more = take(&some); last += some; if !more || some.isEmpty { break } }
        lock.lock(); over = true; lock.unlock()
        rest(false)   // a source must be running to be let go
        reader?.cancel()
        exit?.cancel()
        reader = nil
        exit = nil
        let status = Pty.status(raw), heard = heard, ended = ended
        DispatchQueue.main.async { MainActor.assumeIsolated { if !last.isEmpty { heard(last) }; ended(status) } }
    }

    // MARK: Talking

    func type(_ bytes: [UInt8]) {
        writer.async { [self] in
            var left = bytes[...]
            while !left.isEmpty, !isOver {
                let n = left.withUnsafeBytes { write(master, $0.baseAddress, $0.count) }
                if n > 0 { left = left.dropFirst(n); continue }
                guard errno == EAGAIN || errno == EINTR else { return }
                // A long paste, and the program is still busy with the start of it.
                var wait = pollfd(fd: master, events: Int16(POLLOUT), revents: 0)
                _ = poll(&wait, 1, 200)
            }
        }
    }

    func resize(rows: Int, columns: Int) {
        guard !isOver else { return }
        var size = Pty.size(rows, columns)
        _ = ioctl(master, TIOCSWINSZ, &size)
    }

    /// The shell shows its prompt and waits for a line: it reads key by key then, as shells do.
    var waitsForYou: Bool {
        var t = termios()
        guard !isOver, tcgetpgrp(master) == pid, tcgetattr(master, &t) == 0 else { return false }
        return t.c_lflag & tcflag_t(ICANON) == 0
    }

    /// The program in front, unless that's the shell itself, and the folder the shell is in.
    func look() -> (program: String?, folder: String?) {
        guard !isOver else { return (nil, nil) }
        var name = [CChar](repeating: 0, count: 256), program: String?
        let front = tcgetpgrp(master)
        if front > 1, front != pid { program = proc_name(front, &name, UInt32(name.count)) > 0 ? String(cString: name) : Self.name(front) }
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return (program, nil) }
        let folder = withUnsafeBytes(of: &info.pvi_cdir.vip_path) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return (program, folder.isEmpty ? nil : folder)
    }

    /// The short name of a program that isn't yours: `top` and `sudo` run as the system.
    private static func name(_ pid: pid_t) -> String? {
        var what: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid], info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
        guard sysctl(&what, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let name = withUnsafeBytes(of: &info.kp_proc.p_comm) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return name.isEmpty ? nil : name
    }

    /// Closes the session, as closing a terminal's window does. What doesn't listen is ended a second later.
    func stop() {
        hang(SIGHUP)
        queue.asyncAfter(deadline: .now() + 1) { [self] in hang(SIGKILL) }
    }

    private func hang(_ signal: Int32) {
        guard !isOver else { return }
        let front = tcgetpgrp(master)
        if front > 1, front != getpgrp() { killpg(front, signal) }
        kill(pid, signal)
    }
}
