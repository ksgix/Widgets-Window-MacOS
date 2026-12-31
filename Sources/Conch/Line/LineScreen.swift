// What a program prints, as lines of coloured text. Understands what programs use in ordinary
// output: colours, progress bars that redraw their line, and clearing. One that wants the whole
// screen, like vim, is only noticed (`wantsScreen`), and belongs in a terminal app.
import AppKit

struct LineScreen: Sendable {
    enum Ink: Equatable, Sendable { case code(Int), rgb(Int, Int, Int) }

    struct Style: Equatable, Sendable {
        var ink: Ink?, paper: Ink?
        var bold = false, dim = false, italic = false, underline = false, inverse = false
    }

    struct Cell: Sendable {
        var text: Character
        var style: Style
    }

    static let most = 2000, widest = 4000

    private(set) var lines: [[Cell]] = [[]]
    /// The first lines are gone, as there were too many.
    private(set) var cut = false
    /// It switched to the other screen, which only whole-screen programs do.
    private(set) var wantsScreen = false
    /// When the command started: the shell reads your settings first.
    private(set) var began: Date?
    /// The folder the shell was in at the end.
    private(set) var folder: String?

    /// Only the shell this belongs to knows it, so no program can say where the next command runs.
    let token: String
    /// How many lines the program thinks its screen has.
    let rows: Int

    private var row = 0, column = 0, saved = (row: 0, column: 0)
    private var style = Style()
    private var rest: [UInt8] = []

    private enum State { case text, escape, control, title, titleEnd, skipOne }
    private var state = State.text
    private var told = ""

    init(token: String = "", rows: Int = 40) {
        self.token = token
        self.rows = rows
    }

    var isEmpty: Bool { lines.allSatisfy { $0.allSatisfy { $0.text == " " } } }
    var text: String { lines.map { String($0.map(\.text)) }.joined(separator: "\n") }

    // MARK: Reading

    /// Takes the next bytes. A letter or a command cut in two waits for the rest.
    mutating func read(_ data: Data) {
        rest.append(contentsOf: data)
        var whole = rest.count
        // Up to three bytes at the end can be the start of a letter.
        for back in 1...3 where back <= rest.count {
            let b = rest[rest.count - back]
            if b & 0xC0 == 0x80 { continue }
            let length = b >= 0xF0 ? 4 : b >= 0xE0 ? 3 : b >= 0xC0 ? 2 : 1
            if length > back { whole = rest.count - back }
            break
        }
        let now = String(decoding: rest[..<whole], as: UTF8.self)
        rest.removeFirst(whole)
        for s in now.unicodeScalars { take(s) }
    }

    private mutating func take(_ s: Unicode.Scalar) {
        switch state {
        case .text: plain(s)
        case .escape:
            state = .text
            switch s {
            case "[": state = .control; told = ""
            case "]", "P", "_", "^": state = .title; told = ""
            case "(", ")", "#", "%": state = .skipOne
            case "7": saved = (row, column)
            case "8": go(saved.row, saved.column)
            case "M": go(row - 1, column)
            case "c": clear()
            default: break
            }
        case .skipOne: state = .text
        case .control:
            if s.value >= 0x40, s.value <= 0x7E {
                state = .text
                control(Character(s))
            } else if told.utf8.count < 200 { told.unicodeScalars.append(s) }
        case .title:
            if s.value == 7 { state = .text; title() } else if s.value == 27 { state = .titleEnd } else if told.utf8.count < 4000 { told.unicodeScalars.append(s) }
        case .titleEnd:
            state = .text
            title()
        }
    }

    private mutating func plain(_ s: Unicode.Scalar) {
        switch s.value {
        case 27: state = .escape
        case 10, 11, 12: go(row + 1, column)
        case 13: column = 0
        case 8: column = max(0, column - 1)
        case 9: go(row, (column / 8 + 1) * 8)
        case 0..<32, 127: break
        default: put(s)
        }
    }

    private mutating func put(_ s: Unicode.Scalar) {
        // Accents and the parts of an emoji go with the letter before them.
        if column > 0, column <= lines[row].count {
            let before = lines[row][column - 1].text
            if s.properties.isGraphemeExtend || s.value == 0x200D || s.properties.isEmojiModifier || before.unicodeScalars.last?.value == 0x200D {
                var joined = String(before)
                joined.unicodeScalars.append(s)
                if joined.count == 1, joined.unicodeScalars.count < 16 { lines[row][column - 1].text = Character(joined); return }
            }
        }
        guard column < Self.widest else { return }
        let cell = Cell(text: Character(s), style: style)
        if column < lines[row].count { lines[row][column] = cell } else {
            fill(to: column)
            lines[row].append(cell)
        }
        column += 1
    }

    private mutating func fill(to width: Int) {
        while lines[row].count < width { lines[row].append(Cell(text: " ", style: Style())) }
    }

    private mutating func go(_ r: Int, _ c: Int) {
        row = max(0, r)
        column = min(Self.widest, max(0, c))
        // Never more than a screen further than there is.
        row = min(row, lines.count - 1 + rows)
        while lines.count <= row { lines.append([]) }
        guard lines.count > Self.most else { return }
        let extra = lines.count - Self.most
        lines.removeFirst(extra)
        row = max(0, row - extra)
        cut = true
    }

    private mutating func clear() {
        lines = [[]]
        row = 0
        column = 0
        style = Style()
        cut = false
    }

    // MARK: Commands in the text

    /// `ESC ] token ; go BEL`: the shell has read its settings, and what comes now is the command's.
    private mutating func title() {
        guard !token.isEmpty, told.hasPrefix(token + ";") else { return }
        let what = told.dropFirst(token.count + 1)
        if what == "go" { clear(); began = Date() } else if what.hasPrefix("in;") { folder = String(what.dropFirst(3)) }
    }

    private mutating func control(_ what: Character) {
        let own = told.hasPrefix("?")
        let numbers = told.drop { !$0.isNumber && $0 != ";" }.split(separator: ";", omittingEmptySubsequences: false).map { Int($0.prefix { $0.isNumber }) }
        func n(_ i: Int, _ usual: Int) -> Int { min(9999, max(0, (numbers.indices.contains(i) ? numbers[i] : nil) ?? usual)) }
        let top = max(0, lines.count - rows)
        switch what {
        case "m": if told.first.map({ $0.isNumber || $0 == ";" }) ?? true { paint(numbers.map { $0 ?? 0 }) }
        case "h": if own, numbers.contains(where: { $0 == 1049 || $0 == 1047 || $0 == 47 }) { wantsScreen = true }
        case "A": go(row - max(1, n(0, 1)), column)
        case "B": go(row + max(1, n(0, 1)), column)
        case "C": go(row, column + max(1, n(0, 1)))
        case "D": go(row, column - max(1, n(0, 1)))
        case "E": go(row + max(1, n(0, 1)), 0)
        case "F": go(row - max(1, n(0, 1)), 0)
        case "G": go(row, n(0, 1) - 1)
        case "H", "f": go(top + max(1, n(0, 1)) - 1, n(1, 1) - 1)
        case "s": saved = (row, column)
        case "u": go(saved.row, saved.column)
        case "K":
            switch n(0, 0) {
            case 0: if column < lines[row].count { lines[row].removeLast(lines[row].count - column) }
            case 1: for i in 0..<min(column + 1, lines[row].count) { lines[row][i] = Cell(text: " ", style: Style()) }
            default: lines[row] = []
            }
        case "J":
            switch n(0, 0) {
            case 0:
                if column < lines[row].count { lines[row].removeLast(lines[row].count - column) }
                if row + 1 < lines.count { lines.removeLast(lines.count - row - 1) }
            case 1: break
            default: let keep = style; clear(); style = keep
            }
        case "P":
            let from = min(column, lines[row].count)
            lines[row].removeSubrange(from..<min(lines[row].count, from + max(1, n(0, 1))))
        case "X":
            let from = min(column, lines[row].count)
            for i in from..<min(lines[row].count, from + max(1, n(0, 1))) { lines[row][i] = Cell(text: " ", style: Style()) }
        default: break
        }
    }

    private mutating func paint(_ codes: [Int]) {
        var i = 0
        func colour() -> Ink? {
            guard i + 1 < codes.count else { return nil }
            if codes[i + 1] == 5, i + 2 < codes.count { i += 2; return .code(min(255, codes[i])) }
            if codes[i + 1] == 2, i + 4 < codes.count { i += 4; return .rgb(min(255, codes[i - 2]), min(255, codes[i - 1]), min(255, codes[i])) }
            return nil
        }
        if codes.isEmpty { style = Style() }
        while i < codes.count {
            switch codes[i] {
            case 0: style = Style()
            case 1: style.bold = true
            case 2: style.dim = true
            case 3: style.italic = true
            case 4: style.underline = true
            case 7: style.inverse = true
            case 22: style.bold = false; style.dim = false
            case 23: style.italic = false
            case 24: style.underline = false
            case 27: style.inverse = false
            case 30...37: style.ink = .code(codes[i] - 30)
            case 38: style.ink = colour()
            case 39: style.ink = nil
            case 40...47: style.paper = .code(codes[i] - 40)
            case 48: style.paper = colour()
            case 49: style.paper = nil
            case 90...97: style.ink = .code(codes[i] - 90 + 8)
            case 100...107: style.paper = .code(codes[i] - 100 + 8)
            default: break
            }
            i += 1
        }
    }

    // MARK: Showing

    /// Everything as text to show, without the empty lines at the end.
    func drawn(size: CGFloat) -> NSAttributedString {
        let plain = NSFont.monospacedSystemFont(ofSize: size, weight: .regular), bold = NSFont.monospacedSystemFont(ofSize: size, weight: .bold)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        let out = NSMutableAttributedString()
        var last = lines.count
        while last > 0, lines[last - 1].allSatisfy({ $0.text == " " && $0.style.paper == nil && !$0.style.inverse }) { last -= 1 }

        func look(_ s: Style) -> [NSAttributedString.Key: Any] {
            var front = s.ink.map(Self.colour) ?? NSColor(white: 0.93, alpha: 1), back = s.paper.map(Self.colour)
            if s.inverse { (front, back) = (back ?? NSColor(white: 0.1, alpha: 1), front) }
            if s.dim { front = front.withAlphaComponent(0.6) }
            var a: [NSAttributedString.Key: Any] = [.font: s.bold ? bold : plain, .foregroundColor: front, .paragraphStyle: paragraph]
            if let back { a[.backgroundColor] = back }
            if s.underline { a[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            if s.italic { a[.obliqueness] = 0.15 }
            return a
        }

        for (i, line) in lines.prefix(last).enumerated() {
            var run = "", style = Style()
            for cell in line {
                if cell.style != style {
                    if !run.isEmpty { out.append(NSAttributedString(string: run, attributes: look(style))) }
                    run = ""
                    style = cell.style
                }
                run.append(cell.text)
            }
            if i < last - 1 { run += "\n" }
            if !run.isEmpty { out.append(NSAttributedString(string: run, attributes: look(style))) }
        }
        return out
    }

    /// The usual sixteen, softened for a dark background, then the colour cube and the greys.
    static func colour(_ ink: Ink) -> NSColor {
        switch ink {
        case .rgb(let r, let g, let b): return NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
        case .code(let n) where n < 16:
            let hex = [0x6B7078, 0xFF6B63, 0x5BD07A, 0xF2C14E, 0x6AA8FF, 0xD08BFF, 0x55C8D9, 0xDADDE2,
                       0x8E949E, 0xFF8F88, 0x86E39C, 0xFFD97A, 0x94C1FF, 0xE0B0FF, 0x86DEEA, 0xFFFFFF][n]
            return colour(.rgb(hex >> 16, hex >> 8 & 255, hex & 255))
        case .code(let n) where n < 232:
            let steps = [0, 95, 135, 175, 215, 255], k = n - 16
            return colour(.rgb(steps[k / 36], steps[k / 6 % 6], steps[k % 6]))
        case .code(let n):
            let grey = 8 + (n - 232) * 10
            return colour(.rgb(grey, grey, grey))
        }
    }
}
