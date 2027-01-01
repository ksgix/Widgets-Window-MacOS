// Where the command line sits on a screen. Its window is larger than what you see: there's room for
// the shadow around the line, and for the output below it.
import Foundation

enum LinePlace {
    /// From the window's edges to the line, and how high the line is.
    static let side: CGFloat = 24, above: CGFloat = 12, line: CGFloat = 58

    /// The window's size on a screen with this much room.
    static func size(in area: CGRect) -> CGSize { CGSize(width: min(760, area.width - 20), height: min(560, area.height * 0.86)) }

    /// `x` and `y` are shares of the room there is, from the top left, so a place works on every
    /// screen. Without them it's in the upper part, in the middle.
    static func frame(x: Double?, y: Double?, in area: CGRect) -> CGRect {
        let s = size(in: area), wide = area.width - (s.width - 2 * side), high = area.height - line
        guard let x, let y else {
            return CGRect(x: (area.midX - s.width / 2).rounded(), y: (area.maxY - area.height * 0.14 - s.height).rounded(), width: s.width, height: s.height)
        }
        let left = area.minX + wide * min(1, max(0, x)), top = area.maxY - high * min(1, max(0, y))
        return CGRect(x: (left - side).rounded(), y: (top + above - s.height).rounded(), width: s.width, height: s.height)
    }

    /// The same the other way around, for a window you dragged.
    static func share(of f: CGRect, in area: CGRect) -> (x: Double, y: Double) {
        let wide = max(1, area.width - (f.width - 2 * side)), high = max(1, area.height - line)
        return (min(1, max(0, (f.minX + side - area.minX) / wide)), min(1, max(0, (area.maxY - (f.maxY - above)) / high)))
    }

    /// Moved up as far as it takes for all of the output to be on the screen.
    static func raised(_ home: CGRect, for height: CGFloat, in area: CGRect) -> CGRect {
        var f = home
        let short = area.minY + 8 - (home.maxY - above - height)
        if short > 0 { f.origin.y = min(home.minY + short, area.maxY + above - home.height) }
        return f
    }
}
