// The world up close: coastlines, borders, and a camera that flies between the dotted map and a place on it.
// Nothing here is unpacked before someone zooms in, and only what's in view is worked out.
import SwiftUI

enum Atlas {
    struct Spot: Equatable, Sendable { var lon: Double, lat: Double }
    struct Line: Equatable, Sendable {
        let spots: [Spot], west: Double, east: Double, south: Double, north: Double
        init(_ s: [Spot]) {
            spots = s
            west = s.map(\.lon).min() ?? 0; east = s.map(\.lon).max() ?? 0
            south = s.map(\.lat).min() ?? 0; north = s.map(\.lat).max() ?? 0
        }
    }

    static let coasts = unpack(coastData)
    static let borders = unpack(borderData)

    static func unpack(_ text: String) -> [Line] {
        guard let d = Data(base64Encoded: text), let plain = try? (d as NSData).decompressed(using: .zlib) as Data else { return [] }
        var lines: [Line] = [], at = plain.startIndex
        func next() -> Int? {
            var v = 0, shift = 0
            while at < plain.endIndex, shift < 40 {
                let b = Int(plain[at]); at += 1
                v |= (b & 127) << shift
                if b < 128 { return v & 1 == 0 ? v >> 1 : -((v + 1) >> 1) }
                shift += 7
            }
            return nil
        }
        while let n = next() {
            guard n > 0, n < 100_000 else { break }
            var x = 0, y = 0, spots: [Spot] = []
            spots.reserveCapacity(n)
            for _ in 0..<n {
                guard let dx = next(), let dy = next() else { return lines }
                x += dx; y += dy
                spots.append(Spot(lon: Double(x) / 100, lat: Double(y) / 100))
            }
            lines.append(Line(spots))
        }
        return lines
    }

    // MARK: The camera

    /// A place, and how many degrees from side to side.
    struct Place: Equatable, Sendable { var lon: Double, lat: Double, span: Double }

    /// Turns a point on the whole map into one on the screen.
    struct Camera: Equatable, Sendable {
        var scaleX = 1.0, scaleY = 1.0, x = 0.0, y = 0.0
        /// 0 for the whole world, 1 when it has arrived.
        var part = 0.0

        init() {}
        /// On the way to a place. Each moment brings it the same share closer, so it neither rushes nor crawls.
        init(_ p: Place, part: Double, in size: CGSize) {
            guard part > 0, size.width > 0, size.height > 0 else { return }
            let spot = WorldMap.point(lat: p.lat, lon: p.lon, in: size), across = 360 / max(0.5, p.span)
            // Away from the equator a degree of longitude is shorter: shapes keep their form.
            let down = across * (Double(size.width) / 360) / (Double(size.height) / 138) / max(0.3, cos(p.lat * .pi / 180))
            self.part = part
            scaleX = pow(across, part); scaleY = pow(down, part)
            let px = Double(spot.x), py = Double(spot.y)
            x = px + (Double(size.width) * 0.5 - px) * part - scaleX * px
            y = py + (Double(size.height) * 0.46 - py) * part - scaleY * py
        }
        func at(_ p: CGPoint) -> CGPoint { CGPoint(x: Double(p.x) * scaleX + x, y: Double(p.y) * scaleY + y) }
        func at(_ s: Spot, in size: CGSize) -> CGPoint { at(WorldMap.point(lat: s.lat, lon: s.lon, in: size)) }
    }

    /// The lines in view, ready to draw where the camera ends up.
    static func path(_ lines: [Line], closed: Bool, _ camera: Camera, in size: CGSize) -> Path {
        // A little more than what's seen, so nothing ends in sight.
        let box = CGRect(origin: .zero, size: size).insetBy(dx: -size.width * 0.15, dy: -size.height * 0.25)
        let kx = Double(size.width) / 360 * camera.scaleX, ky = Double(size.height) / 138 * camera.scaleY
        guard kx > 0, ky > 0 else { return Path() }
        func x(_ lon: Double) -> Double { (lon + 180) * kx + camera.x }
        func y(_ lat: Double) -> Double { (80 - lat) * ky + camera.y }
        var path = Path()
        for l in lines {
            // The map has an edge in the Pacific, the world hasn't.
            for turn in [0.0, -360, 360] {
                guard x(l.east + turn) >= box.minX, x(l.west + turn) <= box.maxX, y(l.south) >= box.minY, y(l.north) <= box.maxY else { continue }
                var points: [CGPoint] = []
                points.reserveCapacity(l.spots.count)
                for (i, s) in l.spots.enumerated() {
                    let p = CGPoint(x: x(s.lon + turn), y: y(s.lat))
                    // Closer together than can be seen.
                    if i > 0, i < l.spots.count - 1, let last = points.last, abs(last.x - p.x) + abs(last.y - p.y) < 0.6 { continue }
                    points.append(p)
                }
                if closed {
                    points = cut(points, box)
                    if points.count > 2 { path.addLines(points); path.closeSubpath() }
                } else { trace(points, box, &path) }
            }
        }
        return path
    }

    /// A shape cut to a box, one side after the other.
    static func cut(_ shape: [CGPoint], _ box: CGRect) -> [CGPoint] {
        func side(_ p: [CGPoint], _ inside: (CGPoint) -> Bool, _ meet: (CGPoint, CGPoint) -> CGPoint) -> [CGPoint] {
            guard var a = p.last else { return [] }
            var out: [CGPoint] = []
            for b in p {
                if inside(b) { if !inside(a) { out.append(meet(a, b)) }; out.append(b) } else if inside(a) { out.append(meet(a, b)) }
                a = b
            }
            return out
        }
        func upright(_ x: CGFloat) -> (CGPoint, CGPoint) -> CGPoint { { a, b in CGPoint(x: x, y: a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)) } }
        func level(_ y: CGFloat) -> (CGPoint, CGPoint) -> CGPoint { { a, b in CGPoint(x: a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y), y: y) } }
        var p = side(shape, { $0.x >= box.minX }, upright(box.minX))
        p = side(p, { $0.x <= box.maxX }, upright(box.maxX))
        p = side(p, { $0.y >= box.minY }, level(box.minY))
        return side(p, { $0.y <= box.maxY }, level(box.maxY))
    }

    /// Only the stretches of a line that can be in the box.
    private static func trace(_ points: [CGPoint], _ box: CGRect, _ path: inout Path) {
        var drawing = false
        for (a, b) in zip(points, points.dropFirst()) {
            let away = max(a.x, b.x) < box.minX || min(a.x, b.x) > box.maxX || max(a.y, b.y) < box.minY || min(a.y, b.y) > box.maxY
            if away { drawing = false; continue }
            if !drawing { path.move(to: a); drawing = true }
            path.addLine(to: b)
        }
    }
}

/// Works out the camera for every moment of a flight, and nothing in between flights.
struct Flight<Content: View>: View, Animatable {
    var part: Double
    var lon: Double, lat: Double
    /// The logarithm of the span, so that zooming further is as even as the flight.
    var span: Double
    let size: CGSize
    @ViewBuilder let content: (Atlas.Camera) -> Content

    init(to: Atlas.Place, part: Double, size: CGSize, @ViewBuilder content: @escaping (Atlas.Camera) -> Content) {
        self.part = part; lon = to.lon; lat = to.lat; span = log(max(0.5, to.span)); self.size = size; self.content = content
    }
    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>> {
        get { AnimatablePair(AnimatablePair(part, span), AnimatablePair(lon, lat)) }
        set { part = newValue.first.first; span = newValue.first.second; lon = newValue.second.first; lat = newValue.second.second }
    }
    var body: some View { content(Atlas.Camera(Atlas.Place(lon: lon, lat: lat, span: exp(span)), part: max(0, part), in: size)) }
}

/// Coasts, borders, and what an event covers, around one place.
struct Region: View {
    let place: Atlas.Place
    let shape: DisasterFeed.Shape?
    let color: Color
    let camera: Atlas.Camera
    let size: CGSize
    @State private var lines: Lines?

    /// Drawn for one place of the camera. Everywhere else it's only moved and scaled.
    struct Lines: Equatable { let coasts: Path, borders: Path, end: Atlas.Camera }
    private struct Key: Equatable { let place: Atlas.Place, size: CGSize }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // The last ones stay until the next are ready.
            if let l = lines { Land(lines: l).equatable().modifier(Seen(from: l.end, by: camera, size: size)) }
            if let shape {
                let end = Atlas.Camera(place, part: 1, in: size)
                Covered(shape: shape, color: color, end: end, size: size).equatable().modifier(Seen(from: end, by: camera, size: size))
            }
        }
        .opacity(min(1, max(0, (camera.part - 0.3) / 0.4)))
        .allowsHitTesting(false).accessibilityHidden(true)
        .task(id: Key(place: place, size: size)) {
            let place = self.place, size = self.size
            let made = await Task.detached(priority: .userInitiated) { () -> Lines in
                let end = Atlas.Camera(place, part: 1, in: size)
                return Lines(coasts: Atlas.path(Atlas.coasts, closed: true, end, in: size), borders: Atlas.path(Atlas.borders, closed: false, end, in: size), end: end)
            }.value
            if !Task.isCancelled { lines = made }
        }
    }
}

/// A drawing made for one place of the camera, seen from another.
private struct Seen: ViewModifier {
    let from: Atlas.Camera, by: Atlas.Camera, size: CGSize
    func body(content: Content) -> some View {
        let sx = by.scaleX / from.scaleX, sy = by.scaleY / from.scaleY
        content.frame(width: size.width, height: size.height, alignment: .topLeading)
            .scaleEffect(x: sx, y: sy, anchor: .topLeading)
            .offset(x: by.x - sx * from.x, y: by.y - sy * from.y)
    }
}

private struct Land: View, Equatable {
    let lines: Region.Lines
    @Environment(\.unit) private var u

    nonisolated static func == (a: Land, b: Land) -> Bool { a.lines == b.lines }

    var body: some View {
        ZStack(alignment: .topLeading) {
            lines.coasts.fill(.white.opacity(0.1), style: FillStyle(eoFill: true))
            lines.borders.stroke(.white.opacity(0.3), style: StrokeStyle(lineWidth: 1 * u, dash: [3 * u, 3 * u]))
            lines.coasts.stroke(.white.opacity(0.55), lineWidth: 1.2 * u)
        }
    }
}

/// A storm's winds and track, or the ground that burns or is under water.
private struct Covered: View, Equatable {
    let shape: DisasterFeed.Shape
    let color: Color
    let end: Atlas.Camera
    let size: CGSize
    @Environment(\.unit) private var u

    nonisolated static func == (a: Covered, b: Covered) -> Bool { a.end == b.end && a.size == b.size && a.color == b.color && a.shape == b.shape }

    var body: some View {
        DrawnIn(delay: 0.05, time: 0.8) { t in
            ZStack(alignment: .topLeading) {
                ForEach(Array(shape.areas.enumerated()), id: \.offset) { _, a in
                    let c = a.color ?? color, p = Atlas.path(a.rings, closed: true, end, in: size)
                    p.fill(c.opacity(a.wind == 0 ? 0.5 : 0.16), style: FillStyle(eoFill: true)).opacity(t)
                    p.trim(from: 0, to: t).stroke(c.opacity(0.9), lineWidth: (a.wind == 0 ? 0.7 : 1.4) * u)
                }
                Atlas.path(shape.track, closed: false, end, in: size).trim(from: 0, to: t)
                    .stroke(.white, style: StrokeStyle(lineWidth: 2.2 * u, lineCap: .round, lineJoin: .round))
                Atlas.path(shape.ahead, closed: false, end, in: size)
                    .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 1.8 * u, lineCap: .round, lineJoin: .round, dash: [1 * u, 5 * u])).opacity(t)
            }
        }
        .shadow(color: .black.opacity(0.4), radius: 2 * u)
    }
}
