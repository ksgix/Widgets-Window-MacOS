// Gives a command to your terminal app. A `.command` file opens in whichever app you chose for
// those, usually Terminal, and that needs no permission.
import AppKit

enum LineHandOff {
    private static var folder: URL { FileManager.default.temporaryDirectory.appendingPathComponent("conch-terminal", isDirectory: true) }

    /// Goes to the folder, runs the command and leaves you there. The file takes itself away first,
    /// as a command can have secrets in it.
    static func script(_ command: String, in place: String, file: String, shell: String = LineShell.path) -> String {
        """
        #!\(shell) -il
        rm -f -- \(LineWords.quoted(file))
        cd -- \(LineWords.quoted(place)) 2>/dev/null
        clear
        eval \(LineWords.quoted(command))
        exec \(shell) -il

        """
    }

    /// False if the file couldn't be written.
    @discardableResult static func open(_ command: String, in place: String) -> Bool {
        let files = FileManager.default
        try? files.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let file = folder.appendingPathComponent(UUID().uuidString + ".command")
        let text = script(command, in: place, file: file.path)
        guard files.createFile(atPath: file.path, contents: Data(text.utf8), attributes: [.posixPermissions: 0o700]) else { return false }
        return NSWorkspace.shared.open(file)
    }
}
