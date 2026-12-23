// Fires, storms, floods, volcanoes, tsunamis, tornadoes and earthquakes on one map of the world.
import AppKit
import SwiftUI

extension Catalog {
    static let disasterWidgets: [WidgetSpec] = [
        .fed("disasters", "Disasters", "globe.europe.africa.fill", .weather, "Fires, storms, floods and more around the world, on a map", size: (6, 3), least: (4, 2), most: (12, 6),
             keywords: "solar storm aurora space weather drought wildfire forest fire hurricane cyclone typhoon flood volcano tsunami tornado earthquake gdacs nasa natural map",
             options: DisasterFeed.Kind.allCases.map { k in var o = WidgetOption.toggle(k.rawValue, k.title, on: k != .droughts); o.note = k.note; return o },
             DisasterFeed.self) { f, c in
            DisasterTile(feed: f, kinds: Set(DisasterFeed.Kind.allCases.filter { c.options.on($0.rawValue) }))
        },
    ]
}

// MARK: - The data

/// GDACS (the UN and the EU) for fires, storms and floods, NASA for volcanoes, the US centres for tsunamis and tornadoes, USGS for earthquakes.
/// Each is asked on its own, so one that's down doesn't take the others with it.
final class DisasterFeed: Feed {
    enum Kind: String, CaseIterable {
        case fires, storms, floods, volcanoes, tsunamis, tornadoes, quakes, droughts, solar

        var title: String { self == .fires ? "Wildfires" : self == .quakes ? "Earthquakes" : self == .solar ? "Solar storms" : rawValue.capitalized }
        var note: String? {
            switch self {
            case .tornadoes: "Only in the US: no one shares them live for the whole world."
            case .tsunamis: "Alerts for the Pacific, the Caribbean and North America."
            case .droughts: "They last for months and cover whole regions. Click one to see where."
            case .solar: "In the corner instead of on the map, as they concern the whole earth. Only when there is one, or one is expected."
            default: nil
            }
        }
        var symbol: String {
            switch self {
            case .fires: "flame.fill"
            case .storms: "hurricane"
            case .floods: "cloud.heavyrain.fill"
            case .volcanoes: "mountain.2.fill"
            case .tsunamis: "water.waves"
            case .tornadoes: "tornado"
            case .quakes: "waveform.path.ecg"
            case .droughts: "sun.dust.fill"
            case .solar: "sun.max.fill"
            }
        }
        /// Between two that are equally serious, the one to tell about first.
        var weight: Double {
            switch self {
            case .tsunamis: 6
            case .tornadoes: 5
            case .storms: 4
            case .quakes: 3
            case .floods: 2.5
            case .volcanoes: 2
            case .fires: 1
            case .droughts, .solar: 0.5
            }
        }
    }

    struct Event: Identifiable, Equatable {
        let id: String, kind: Kind, title: String, detail: String, date: Date, lat: Double, lon: Double
        /// 1 green, 2 orange, 3 red, as GDACS has it.
        var level = 1
        /// How strong it is for its kind, 0 to 1.
        var force = 0.4
        var link = ""
        /// Where to ask what it covers, and what's known of that already.
        var shape = "", known: Shape?
        /// A drought is never news, however bad it is.
        var urgent: Bool { level > 1 && kind != .droughts }
        var rank: Double { (urgent ? Double(level) : 1) * 10 + kind.weight + force * 0.45 }
    }

    /// What an event covers, and for a storm where it was and where it's going.
    struct Shape: Equatable, Sendable {
        struct Area: Equatable, Sendable {
            let rings: [Atlas.Line], label: String
            /// 1 to 3 for a storm's winds. Anything else has the event's own colour.
            var wind = 0
            var color: Color? { [1: Palette.teal, 2: Palette.orange, 3: Palette.red][wind] }
        }
        var areas: [Area] = [], track: [Atlas.Line] = [], ahead: [Atlas.Line] = []
        var isEmpty: Bool { areas.isEmpty && track.isEmpty && ahead.isEmpty }

        /// Where to look to see all of it, on a map this many times as high as wide. Nil when there's nothing.
        func place(near lon: Double, tall: Double) -> Atlas.Place? {
            var all: [Atlas.Line] = track + ahead
            var west = 1000.0, east = -1000.0, south = 90.0, north = -90.0
            for a in areas { all += a.rings }
            for l in all {
                let middle: Double = (l.west + l.east) / 2, turn: Double = ((middle - lon) / 360).rounded() * 360
                west = min(west, l.west - turn); east = max(east, l.east - turn)
                south = min(south, l.south); north = max(north, l.north)
            }
            guard east > west else { return nil }
            let lat = (south + north) / 2
            // How wide the map gets to be this high.
            let wide: Double = (north - south) / max(0.1, tall) / max(0.3, cos(lat * .pi / 180))
            return Atlas.Place(lon: (west + east) / 2, lat: lat, span: max(east - west, wide))
        }
    }

    enum Part: CaseIterable { case gdacs, volcanoes, tsunamis, tornadoes, quakes, solar }

    /// The most serious first.
    @Published private(set) var events: [Event] = []
    /// What couldn't be asked just now.
    @Published private(set) var missing: Set<Kind> = []
    private var parts: [Part: [Event]] = [:]
    /// GDACS says when nothing has changed: then its long list stays where it is.
    private var mark: String?
    /// What was looked at, for a while.
    private var shapes: [String: Shape] = [:]
    override var every: Double { 600 }

    override func load() async throws {
        async let list = Self.long(parts[.gdacs] == nil ? nil : mark)
        var got = await withTaskGroup(of: (Part, [Event]?).self) { g in
            for p in Part.allCases where p != .gdacs { g.addTask { (p, try? await Self.fetch(p)) } }
            var all: [Part: [Event]?] = [:]
            for await (p, e) in g { all[p] = .some(e) }
            return all
        }
        let long = await list
        try Task.checkCancellation()
        switch long {
        case .new(let events, let m): got[.gdacs] = .some(events); mark = m
        case .same: got[.gdacs] = .some(parts[.gdacs])
        case .none: got[.gdacs] = .some(nil)
        }
        guard got.values.contains(where: { $0 != nil }) else { throw URLError(.cannotConnectToHost) }
        var gone: Set<Kind> = []
        for (p, e) in got {
            if let e { parts[p] = e; continue }
            switch p {
            case .gdacs: gone.formUnion([.fires, .storms, .floods, .droughts])
            case .volcanoes: gone.insert(.volcanoes)
            case .quakes: gone.insert(.quakes)
            // An alert that may be over is worse than none.
            case .tsunamis: gone.insert(.tsunamis); parts[p] = []
            case .tornadoes: gone.insert(.tornadoes); parts[p] = []
            case .solar: gone.insert(.solar); parts[p] = []
            }
        }
        if missing != gone { missing = gone }
        let now = Self.together(parts)
        if now != events { withAnimation(.smooth(duration: 0.6)) { events = now } }
    }

    override func forget() { super.forget(); parts = [:]; events = []; missing = []; mark = nil; shapes = [:] }

    private enum Long: Sendable { case new([Event], String?), same, none }

    /// GDACS' list, unless it's still the one with this mark.
    private nonisolated static func long(_ old: String?) async -> Long {
        do {
            let a = try await Web.answer("https://www.gdacs.org/xml/rss.xml", headers: old.map { ["If-None-Match": $0] } ?? [:])
            return .new(gdacs(a.data), a.head?.value(forHTTPHeaderField: "ETag"))
        } catch let e as Web.Status where e.code == 304 { return .same } catch { return .none }
    }

    /// What an event covers, asked for when someone zooms in on it.
    func shape(of e: Event) async -> Shape? {
        if let s = e.known ?? shapes[e.id + e.shape] { return s }
        guard !sample, !e.shape.isEmpty, let d = try? await Web.data(e.shape) else { return nil }
        let made = await Task.detached(priority: .userInitiated) { Self.shape(JSON(try? JSONSerialization.jsonObject(with: d))) }.value
        guard !made.isEmpty else { return nil }
        if shapes.count > 20 { shapes = [:] }
        shapes[e.id + e.shape] = made
        return made
    }

    private nonisolated static func fetch(_ p: Part) async throws -> [Event] {
        switch p {
        case .gdacs: return []   // see `long`
        case .volcanoes: return volcanoes(try await Web.json("https://eonet.gsfc.nasa.gov/api/v3/events", ["category": "volcanoes", "status": "open", "days": "30"]))
        case .tornadoes: return tornadoes(try await Web.json("https://api.weather.gov/alerts/active", ["event": "Tornado Warning"]))
        case .quakes: return quakes(try await Web.json("https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/4.5_day.geojson"))
        case .solar: return solar(try await Web.json("https://services.swpc.noaa.gov/products/noaa-scales.json")).map { [$0] } ?? []
        case .tsunamis:
            async let pacific = Web.data("https://www.tsunami.gov/events/xml/PHEBAtom.xml"), america = Web.data("https://www.tsunami.gov/events/xml/PAAQAtom.xml")
            return [try await pacific, try await america].compactMap { tsunami(String(decoding: $0, as: UTF8.self), now: Date()) }
        }
    }

    // MARK: Reading

    nonisolated static func together(_ parts: [Part: [Event]]) -> [Event] {
        let serious = parts[.gdacs] ?? []
        // GDACS has the volcanoes people should worry about. NASA has all the others.
        let quiet = spread((parts[.volcanoes] ?? []).filter { v in !serious.contains { $0.kind == .volcanoes && near($0, v, 1) } }, most: 10, apart: 4)
        let all = serious + quiet + (parts[.tsunamis] ?? []) + (parts[.tornadoes] ?? []) + (parts[.quakes] ?? []) + (parts[.solar] ?? [])
        return all.sorted { $0.rank != $1.rank ? $0.rank > $1.rank : $0.id < $1.id }
    }

    private nonisolated static func near(_ a: Event, _ b: Event, _ degrees: Double) -> Bool {
        let x = abs(a.lon - b.lon)
        return abs(a.lat - b.lat) < degrees && min(x, 360 - x) < degrees
    }

    nonisolated static func gdacs(_ d: Data, now: Date = Date()) -> [Event] {
        let all: [Event] = Tags.read(d, ["item"]).items.compactMap { item in
            let f = item.facts
            func fact(_ k: String) -> String { f["gdacs:" + k] ?? "" }
            // Droughts are told about ten days at a time, so the last ones are always over.
            let recent = fact("eventtype") == "DR" && Dates.read(fact("todate")).map { now.timeIntervalSince($0) < 30 * 86400 } == true
            guard recent || fact("iscurrent") == "true" && fact("eventtype") != "DR", let lat = f["geo:lat"].flatMap(Double.init), let lon = f["geo:long"].flatMap(Double.init), abs(lat) <= 90, abs(lon) <= 180 else { return nil }
            let level = ["orange": 2, "red": 3][fact("alertlevel").lowercased()] ?? 1, amount = Double(fact("severity@value")) ?? 0, place = fact("country")
            let kind: Kind, title: String, detail: String, force: Double
            switch fact("eventtype") {
            case "WF":
                kind = .fires; title = place.isEmpty ? "Wildfire" : "Wildfire, " + place
                let area = (amount / 100).rounded()
                detail = area >= 1 ? area.formatted(.number.precision(.fractionLength(0))) + " km² burned" : ""
                force = part(log10(max(1, amount)), 3.7, 5.2)
            case "TC":
                let name = fact("eventname").replacingOccurrences(of: "-[0-9]+$", with: "", options: .regularExpression).capitalized
                let sort = fact("severity").components(separatedBy: "(")[0].trimmingCharacters(in: .whitespaces).lowercased()
                kind = .storms; title = ((sort.isEmpty ? "Tropical storm" : sort.prefix(1).uppercased() + sort.dropFirst()) + " " + name).trimmingCharacters(in: .whitespaces)
                detail = amount > 0 ? "\(Int(min(999, amount).rounded())) km/h winds" : ""
                force = part(amount, 60, 250)
            case "FL":
                kind = .floods; title = place.isEmpty ? "Flood" : "Flood, " + place
                let people = Double(fact("population@value")) ?? 0, words = fact("population")
                detail = people > 0 && words.first?.isNumber == true ? words : ""
                force = part(log10(max(1, people)), 0, 4)
            case "VO":
                kind = .volcanoes; title = (fact("eventname").isEmpty ? "Volcano" : fact("eventname").capitalized) + (place.isEmpty ? "" : ", " + place); detail = "erupting"; force = 0.6
            case "DR":
                let region = fact("eventname").replacingOccurrences(of: "-[0-9]+$", with: "", options: .regularExpression)
                kind = .droughts; title = "Drought, " + (region.isEmpty ? place : region)
                detail = amount >= 1 ? amount.formatted(.number.precision(.fractionLength(0))) + " km² affected" : ""
                force = part(log10(max(1, amount)), 4, 6.3)
            default: return nil   // earthquakes come from USGS
            }
            guard let id = fact("eventid").nothing else { return nil }
            let round = fact("episodeid"), asks = kind != .volcanoes && !id.isEmpty && (id + round).allSatisfy { $0.isASCII && $0.isNumber } && !round.isEmpty
            return Event(id: fact("eventtype") + id, kind: kind, title: title, detail: detail, date: (kind == .droughts ? nil : Dates.read(fact("datemodified"))) ?? Dates.read(fact("todate")) ?? Date(), lat: lat, lon: lon,
                         level: level, force: force, link: (f["link"] ?? "").replacingOccurrences(of: "http://", with: "https://"),
                         shape: asks ? "https://www.gdacs.org/gdacsapi/api/polygons/getgeometry?eventtype=\(fact("eventtype"))&eventid=\(id)&episodeid=\(round)" : "")
        }
        return all.filter { $0.kind != .fires } + spread(all.filter { $0.kind == .fires })
    }

    /// GDACS draws a storm's winds of 60, 90 and 120 km/h, where it was, and where it's expected.
    nonisolated static func shape(_ j: JSON) -> Shape {
        func line(_ c: JSON) -> Atlas.Line? {
            let s: [Atlas.Spot] = c.list.compactMap { p in
                guard let lon = p[0].number, let lat = p[1].number, abs(lon) <= 540, abs(lat) <= 90 else { return nil }
                return Atlas.Spot(lon: lon, lat: lat)
            }
            // Across the date line it goes on past 180.
            var out: [Atlas.Spot] = [], turn = 0.0
            for (i, p) in s.enumerated() {
                if i > 0 { let step = p.lon - s[i - 1].lon; if step > 180 { turn -= 360 } else if step < -180 { turn += 360 } }
                out.append(Atlas.Spot(lon: p.lon + turn, lat: p.lat))
            }
            return out.count > 1 ? Atlas.Line(out) : nil
        }
        var out = Shape()
        for f in j["features"].list {
            let p = f["properties"], g = f["geometry"], sort = p["Class"].string ?? "", label = p["polygonlabel"].string ?? ""
            switch g["type"].string {
            case "LineString":
                if let l = line(g["coordinates"]) { if p["forecast"].bool == true { out.ahead.append(l) } else { out.track.append(l) } }
            case "Polygon", "MultiPolygon":
                // With a key it's the wind at one hour, which the whole zone has in it already.
                guard sort.hasPrefix("Poly_"), sort != "Poly_Global", sort != "Poly_Cones", !p["key"].exists else { continue }
                var raw: [JSON] = g["coordinates"].list
                if g["type"].string == "MultiPolygon" { raw = raw.flatMap(\.list) }
                var rings: [Atlas.Line] = []
                for c in raw { if let l = line(c), max(l.east - l.west, l.north - l.south) > 0.005 { rings.append(l) } }
                if !rings.isEmpty { out.areas.append(Shape.Area(rings: rings, label: label, wind: ["Poly_Green": 1, "Poly_Orange": 2, "Poly_Red": 3][sort] ?? 0)) }
            default: continue
            }
        }
        out.areas.sort { $0.wind < $1.wind }
        return out
    }

    /// Hundreds of fires burn on any day, most of them small and side by side. The worst fifteen, not on top of each other.
    nonisolated static func spread(_ all: [Event], most: Int = 15, apart: Double = 5) -> [Event] {
        var kept: [Event] = []
        for f in all.sorted(by: { $0.rank != $1.rank ? $0.rank > $1.rank : $0.id < $1.id }) where !kept.contains(where: { near($0, f, apart) }) {
            kept.append(f)
            if kept.count == most { break }
        }
        return kept
    }

    /// What the ring visits: everything serious, then the worst of each kind, the second of each, and so on.
    nonisolated static func tour(_ events: [Event], most: Int = 8) -> [Event] {
        var turn: [Kind: Int] = [:], calm: [(turn: Int, event: Event)] = []
        for e in events where !e.urgent { calm.append((turn[e.kind, default: 0], e)); turn[e.kind, default: 0] += 1 }
        // Within a turn they keep their order.
        let rounds = (0..<max(1, most)).flatMap { n in calm.filter { $0.turn == n }.map(\.event) }
        return Array((events.filter(\.urgent) + rounds).prefix(most))
    }

    nonisolated static func volcanoes(_ j: JSON) -> [Event] {
        j["events"].list.compactMap { e in
            guard let id = e["id"].string, let at = e["geometry"].list.last, let lon = at["coordinates"][0].number, let lat = at["coordinates"][1].number else { return nil }
            return Event(id: id, kind: .volcanoes, title: e["title"].string ?? "Volcano", detail: "active", date: at["date"].date ?? Date(), lat: lat, lon: lon, link: e["sources"][0]["url"].string ?? "")
        }
    }

    nonisolated static func tornadoes(_ j: JSON) -> [Event] {
        j["features"].list.compactMap { f in
            let p = f["properties"], corners = f["geometry"]["coordinates"][0].list
            let lons = corners.compactMap { $0[0].number }, lats = corners.compactMap { $0[1].number }
            guard let id = p["id"].string, !lons.isEmpty, lons.count == lats.count else { return nil }
            let place = p["areaDesc"].string?.components(separatedBy: ";").first ?? ""
            let area = Shape.Area(rings: [Atlas.Line(zip(lons, lats).map { Atlas.Spot(lon: $0, lat: $1) })], label: "")
            return Event(id: id, kind: .tornadoes, title: "Tornado warning" + (place.isEmpty ? "" : ", " + place), detail: "US", date: p["sent"].date ?? Date(),
                         lat: lats.reduce(0, +) / Double(lats.count), lon: lons.reduce(0, +) / Double(lons.count), level: 3, force: 0.5, link: "https://www.weather.gov", known: Shape(areas: [area]))
        }
    }

    /// The US space weather center's scales, 1 to 5: storms (G), flares that disturb radio (R) and radiation (S).
    /// What's going on now, or else a storm expected in the next three days.
    nonisolated static func solar(_ j: JSON) -> Event? {
        func size(_ day: String, _ scale: String) -> Int { j[day][scale]["Scale"].int ?? 0 }
        let words = ["", "minor", "moderate", "strong", "severe", "extreme"], link = "https://www.swpc.noaa.gov"
        func event(_ title: String, _ detail: String, _ n: Int) -> Event {
            Event(id: "solar", kind: .solar, title: title, detail: detail, date: Date(), lat: 0, lon: 0, level: n >= 4 ? 3 : n == 3 ? 2 : 1, force: Double(n) / 5, link: link)
        }
        let now = [("G", "Solar storm", "It can bring auroras far from the poles, and trouble satellites and power grids."), ("R", "Solar flare", "It can disturb radio on the day side of the earth."), ("S", "Solar radiation", "It can disturb satellites and radio near the poles.")]
        if let worst = now.max(by: { size("0", $0.0) < size("0", $1.0) }) {
            let n = min(5, size("0", worst.0))
            if n > 0 { return event(worst.1 + ", " + words[n], worst.2 + " \(worst.0)\(n) of 5.", n) }
        }
        let ahead = ["1", "2", "3"].max { size($0, "G") < size($1, "G") } ?? "1", n = min(5, size(ahead, "G"))
        guard n > 0 else { return nil }
        let day = j[ahead]["DateStamp"].date.map { $0.formatted(.dateTime.weekday(.wide)) }
        return event("Solar storm likely " + (ahead == "1" ? "today" : day ?? "soon"), "A " + words[n] + " one: G\(n) of 5. It can bring auroras far from the poles.", n)
    }

    nonisolated static func quakes(_ j: JSON) -> [Event] {
        QuakeFeed.read(j).filter { $0.size >= 5 }.map { q in
            Event(id: q.id, kind: .quakes, title: q.place.isEmpty ? "Earthquake" : q.place, detail: String(format: "magnitude %.1f", q.size), date: q.date, lat: q.lat, lon: q.lon,
                  level: q.size >= 7 ? 3 : q.size >= 6 ? 2 : 1, force: part(q.size, 5, 8), link: q.link)
        }
    }

    /// A centre's newest bulletin, if it's an alert. Most only say that an earthquake made no tsunami.
    nonisolated static func tsunami(_ xml: String, now: Date) -> Event? {
        func find(_ pattern: String) -> String? {
            guard let r = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]), let m = r.firstMatch(in: xml, range: NSRange(xml.startIndex..., in: xml)), let at = Range(m.range(at: 1), in: xml) else { return nil }
            return xml[at].trimmingCharacters(in: .whitespacesAndNewlines).nothing
        }
        guard let sort = find("Category:</strong>([^<]*)")?.lowercased(), !sort.contains("cancel"), find("<title>([^<]*)")?.lowercased().contains("cancel") != true,
              let level = ["warning": 3, "threat": 3, "watch": 2, "advisory": 2].first(where: { sort.contains($0.key) }),
              let lat = find("<geo:lat>([^<]*)").flatMap(Double.init), let lon = find("<geo:long>([^<]*)").flatMap(Double.init),
              let date = find("<updated>([^<]*)").flatMap(Dates.read), now.timeIntervalSince(date) < 86400 else { return nil }
        let place = find("Affected Region:\\s*</strong>([^<]*)")?.capitalized
        return Event(id: find("<id>([^<]*)") ?? "tsunami", kind: .tsunamis, title: "Tsunami " + level.key + (place.map { ", " + $0 } ?? ""), detail: "see the bulletin", date: date, lat: lat, lon: lon, level: level.value, force: level.value == 3 ? 1 : 0.6,
                     link: "https://www.tsunami.gov")
    }

    /// Where a value stands between two others, 0 to 1.
    private nonisolated static func part(_ v: Double, _ low: Double, _ high: Double) -> Double { min(1, max(0, (v - low) / (high - low))) }

    /// A made-up hurricane that turns north.
    private static var sampleShape: Shape {
        let was: [(Double, Double)] = [(-52, 14.5), (-56, 16), (-60, 18), (-64, 20), (-67, 22)]
        let next: [(Double, Double)] = [(-67, 22), (-69.5, 24.5), (-71, 27.5), (-70.5, 31), (-67, 35)]
        func line(_ p: [(Double, Double)]) -> Atlas.Line { Atlas.Line(p.map { Atlas.Spot(lon: $0.0, lat: $0.1) }) }
        func zone(_ r: Double, _ wind: Int, _ label: String) -> Shape.Area {
            // Around the way it will go: out on one side, back on the other.
            var left: [(Double, Double)] = [], right: [(Double, Double)] = []
            for (i, p) in next.enumerated() {
                let wide: Double = r * (1 - Double(i) * 0.12)
                left.append((p.0 - wide, p.1 + r * 0.3)); right.insert((p.0 + wide, p.1 - r * 0.3), at: 0)
            }
            return Shape.Area(rings: [line(left + right + [left[0]])], label: label, wind: wind)
        }
        return Shape(areas: [zone(4.2, 1, "60 km/h"), zone(2.6, 2, "90 km/h"), zone(1.4, 3, "120 km/h")], track: [line(was)], ahead: [line(next)])
    }

    override func fill() {
        func ago(_ hours: Double) -> Date { Date().addingTimeInterval(-hours * 3600) }
        events = Self.together([.gdacs: [
            Event(id: "1", kind: .storms, title: "Tropical storm Zita", detail: "130 km/h winds", date: ago(2), lat: -11.6, lon: -148, level: 2, force: 0.4),
            Event(id: "2", kind: .storms, title: "Hurricane Odell", detail: "215 km/h winds", date: ago(1), lat: 22, lon: -67, level: 3, force: 0.8, known: Self.sampleShape),
            Event(id: "3", kind: .floods, title: "Flood, Bangladesh", detail: "", date: ago(9), lat: 23.7, lon: 90.4, level: 2, force: 0.5),
            Event(id: "4", kind: .fires, title: "Wildfire, Australia", detail: "342 km² burned", date: ago(5), lat: -17, lon: 133, level: 2, force: 0.6),
            Event(id: "5", kind: .fires, title: "Wildfire, South Sudan", detail: "1,197 km² burned", date: ago(4), lat: 8, lon: 28, force: 0.9),
            Event(id: "6", kind: .fires, title: "Wildfire, Portugal", detail: "61 km² burned", date: ago(7), lat: 40, lon: -8, force: 0.1),
            Event(id: "7", kind: .fires, title: "Wildfire, Brazil", detail: "188 km² burned", date: ago(11), lat: -10, lon: -55, force: 0.4),
            Event(id: "8", kind: .fires, title: "Wildfire, Canada", detail: "240 km² burned", date: ago(6), lat: 56, lon: -118, force: 0.5),
            Event(id: "15", kind: .droughts, title: "Drought, Central America", detail: "433,400 km² affected", date: ago(40), lat: 17.2, lon: -93.7, level: 2, force: 0.7)],
            .solar: [Event(id: "14", kind: .solar, title: "Solar storm, moderate", detail: "It can bring auroras far from the poles, and trouble satellites and power grids. G2 of 5.", date: ago(1), lat: 0, lon: 0, force: 0.4)],
            .volcanoes: [Event(id: "9", kind: .volcanoes, title: "Etna Volcano, Italy", detail: "active", date: ago(50), lat: 37.7, lon: 15),
                         Event(id: "10", kind: .volcanoes, title: "Krakatau Volcano, Indonesia", detail: "active", date: ago(80), lat: -6.1, lon: 105.4)],
            .tornadoes: [Event(id: "11", kind: .tornadoes, title: "Tornado warning, Cleveland, OK", detail: "US", date: ago(0.2), lat: 35.2, lon: -97.4, level: 3, force: 0.5)],
            .quakes: [Event(id: "12", kind: .quakes, title: "60 km E of Miyako, Japan", detail: "magnitude 6.1", date: ago(3), lat: 39.6, lon: 142.7, level: 2, force: 0.4),
                      Event(id: "13", kind: .quakes, title: "40 km W of Coquimbo, Chile", detail: "magnitude 5.2", date: ago(14), lat: -30, lon: -71.8, force: 0.1)]])
    }
}

/// Red and orange are for the serious ones. The others have a colour for their kind.
private func danger(_ e: DisasterFeed.Event) -> Color {
    if e.level > 1 { return e.level > 2 ? Palette.red : Palette.orange }
    switch e.kind {
    case .fires, .tornadoes: return Palette.yellow
    case .storms, .tsunamis: return Palette.teal
    case .floods: return Palette.blue
    case .volcanoes: return Palette.pink
    case .quakes: return Palette.green
    case .droughts: return Color(red: 0.87, green: 0.72, blue: 0.53)
    case .solar: return Palette.yellow
    }
}

// MARK: - The map

/// A ring glides from one to the next and tells about each, until you point at one yourself.
private struct DisasterTile: View {
    let feed: DisasterFeed
    let kinds: Set<DisasterFeed.Kind>
    /// Which of the worst it's telling about.
    @State private var at = 0
    @State private var over = false
    @State private var chosen: DisasterFeed.Event?
    /// The kind under the pointer in the key: the others step back.
    @State private var only: DisasterFeed.Kind?
    /// The one it's zoomed in on.
    @State private var opened: DisasterFeed.Event?
    /// Where the camera is or was last, and how far on the way: 0 is the whole world.
    @State private var place = Atlas.Place(lon: 0, lat: 0, span: 40)
    @State private var part = 0.0
    /// The map's height for its width.
    @State private var tall = 0.45
    @State private var shape: DisasterFeed.Shape?
    /// Its colour, also on the way back.
    @State private var tint = Color.white
    @Environment(\.unit) private var u
    @Environment(\.edge) private var edge
    @Environment(\.sample) private var sample
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        Fed(feed: feed) { f in
            let events = f.events.filter { kinds.contains($0.kind) && $0.kind != .solar }, tour = DisasterFeed.tour(events)
            let shown = chosen.flatMap { c in events.first { $0.id == c.id } } ?? opened ?? (tour.isEmpty ? nil : tour[at % tour.count])
            ZStack(alignment: .bottomLeading) {
                map(events, shown).padding(.horizontal, -8 * u)
                foot(shown, gone: f.missing.intersection(kinds), sun: kinds.contains(.solar) ? f.events.first { $0.kind == .solar } : nil)
            }
            .overlay(alignment: .topTrailing) { key(events).opacity(opened == nil ? 1 : 0).allowsHitTesting(opened == nil) }
            .overlay(alignment: .topLeading) { if opened != nil { back } }
            .animation(.easeOut(duration: 0.3), value: opened?.id)
            .onHover { over = $0; if !$0 { chosen = nil; only = nil } }
            .task(id: tour.map(\.id)) {
                at = 0
                guard !sample, !calm, tour.count > 1 else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(6))
                    // Not while someone's reading.
                    if !Task.isCancelled, !over, opened == nil { at = (at + 1) % tour.count }
                }
            }
        }
        .card(18)
        .task(id: opened) { await look() }
    }

    // MARK: Zooming in

    private var pace: Animation? { calm ? nil : .smooth(duration: 1) }

    private func open(_ e: DisasterFeed.Event) {
        guard opened?.id != e.id else { close(); return }
        guard opened == nil, part == 0 else {
            // Out of one, and into the other.
            close()
            Task { try? await Task.sleep(for: .seconds(calm ? 0 : 0.75)); if opened == nil { fly(to: e) } }
            return
        }
        fly(to: e)
    }

    private func fly(to e: DisasterFeed.Event) {
        shape = nil
        chosen = nil
        tint = danger(e)
        // First turn the camera, without a sound: from out here it makes no difference. Then go.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { place = Atlas.Place(lon: e.lon, lat: e.lat, span: Self.span(e.kind)) }
        DispatchQueue.main.async { withAnimation(pace) { opened = e; part = 1 } }
    }

    private func close() {
        chosen = nil
        withAnimation(calm ? nil : .smooth(duration: 0.8)) { opened = nil; part = 0 }
    }

    /// Asks what it covers, and makes room for all of it.
    private func look() async {
        guard let e = opened, let s = await feed.shape(of: e), !Task.isCancelled else { return }
        // Not in the middle of the flight.
        if !calm { try? await Task.sleep(for: .seconds(0.7)) }
        guard !Task.isCancelled else { return }
        shape = s
        guard var fit = s.place(near: e.lon, tall: tall) else { return }
        // With air around it, and never so close that there's nothing else to see.
        let least: Double = e.kind == .storms ? 14 : 1.8, most: Double = e.kind == .droughts ? 140 : 80, air: Double = e.kind == .droughts ? 1.25 : e.kind == .storms ? 1.35 : 2.6
        fit.span = min(most, max(least, fit.span * air))
        withAnimation(pace) { place = fit }
    }

    /// Degrees from side to side to begin with.
    private static func span(_ k: DisasterFeed.Kind) -> Double {
        switch k {
        case .storms: 34
        case .droughts, .solar: 40
        case .tsunamis: 50
        case .quakes: 24
        case .volcanoes: 16
        case .tornadoes: 9
        case .fires, .floods: 10
        }
    }

    private var back: some View {
        Button(action: close) {
            Label("World", systemImage: "chevron.left").font(.system(size: 12 * u, weight: .semibold))
                .padding(.horizontal, 9 * u).padding(.vertical, 5 * u).background(.white.opacity(0.16), in: Capsule()).contentShape(Capsule())
        }
        .buttonStyle(PressScale()).help("Back to the whole world")
        .padding(.top, -6 * u).padding(.leading, -6 * u).transition(.opacity)
    }

    private func map(_ events: [DisasterFeed.Event], _ shown: DisasterFeed.Event?) -> some View {
        GeometryReader { g in
            Flight(to: place, part: part, size: g.size) { cam in
                ZStack(alignment: .topLeading) {
                    WorldMap().scaleEffect(x: cam.scaleX, y: cam.scaleY, anchor: .topLeading).offset(x: cam.x, y: cam.y)
                        .opacity(max(0, 1 - cam.part * 2.2))
                    if cam.part > 0.001 { Region(place: place, shape: shape, color: tint, camera: cam, size: g.size) }
                    // So the words stay readable over coasts.
                    LinearGradient(colors: [.black.opacity(0), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                        .frame(height: g.size.height * 0.42 + 18 * u).padding(.horizontal, -10 * u).frame(maxHeight: .infinity, alignment: .bottom).offset(y: 18 * u)
                        .opacity(cam.part).allowsHitTesting(false)
                    // The worst on top.
                    ForEach(events.reversed()) { e in
                        spot(e).position(cam.at(WorldMap.point(lat: e.lat, lon: e.lon, in: g.size))).transition(.scale(scale: 0.2).combined(with: .opacity))
                    }
                    if let e = shown, opened == nil { ring(e, in: g.size).opacity(1 - min(1, cam.part * 4)).transition(.opacity) }
                }
                .frame(width: g.size.width, height: g.size.height)
            }
            .contentShape(Rectangle())
            .onTapGesture { if opened != nil { close() } }
            .onAppear { tall = g.size.height / max(1, g.size.width) }
            .onChange(of: g.size) { tall = g.size.height / max(1, g.size.width) }
        }
        // Up close most of the map is outside.
        .clipShape(Window(x: 10 * u, y: 18 * u, corner: 26 * edge))
    }

    /// Whether what it covers is large enough here to be seen without its symbol.
    private var covers: Bool {
        guard let e = opened, let s = shape, !s.areas.isEmpty, let all = s.place(near: e.lon, tall: tall) else { return false }
        return all.span / place.span > 0.12
    }

    private func spot(_ e: DisasterFeed.Event) -> some View {
        let back = only.map { $0 != e.kind } ?? false
        // The ground that burns says more than a flame on top of it.
        let bare = opened?.id == e.id && e.kind != .storms && covers
        return Marker(event: e, lively: ![.fires, .droughts].contains(e.kind) || e.level > 1 || e.force > 0.55).equatable()
            .opacity(bare ? 0 : back ? 0.12 : 1).animation(.easeOut(duration: 0.25), value: back).animation(.easeOut(duration: 0.5), value: bare)
            .onHover { inside in if inside { chosen = e } else if chosen?.id == e.id { chosen = nil } }
            .onTapGesture { open(e) }
    }

    /// Glides to the one it's telling about.
    private func ring(_ e: DisasterFeed.Event, in size: CGSize) -> some View {
        let d = Marker.size(e) * 2.1 * u
        let glide: Animation? = calm ? nil : .spring(response: chosen == nil ? 0.9 : 0.35, dampingFraction: 0.78)
        return Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.6 * u).frame(width: d, height: d)
            .shadow(color: danger(e), radius: 6 * u)
            .position(WorldMap.point(lat: e.lat, lon: e.lon, in: size))
            .animation(glide, value: e.id)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func foot(_ shown: DisasterFeed.Event?, gone: Set<DisasterFeed.Kind>, sun: DisasterFeed.Event?) -> some View {
        HStack(alignment: .bottom, spacing: 10 * u) {
            ZStack(alignment: .bottomLeading) {
                if let e = shown {
                    Words(event: e).id(e.id).transition(change)
                } else {
                    Text(kinds.isEmpty ? "Choose what to show in this widget's options" : "Nothing serious right now").font(.system(size: 14 * u, weight: .medium))
                }
            }
            .animation(.smooth(duration: 0.45), value: shown?.id)
            Spacer(minLength: 0)
            if let e = opened { up(e) } else {
                VStack(alignment: .trailing, spacing: 4 * u) {
                    if !gone.isEmpty {
                        Label("Not all of it", systemImage: "wifi.exclamationmark").font(.system(size: 11 * u)).foregroundStyle(.quiet).lineLimit(1).fixedSize()
                            .help("Can't be reached right now: " + gone.map(\.title).sorted().joined(separator: ", "))
                    }
                    if let sun { Sun(event: sun).transition(.opacity) }
                }
            }
        }
        .shadow(color: .black, radius: 4 * u)
    }

    /// Up close: what a storm's colours mean, how far things are, and the event's own page.
    private func up(_ e: DisasterFeed.Event) -> some View {
        HStack(alignment: .bottom, spacing: 12 * u) {
            if let winds = shape?.areas.filter({ $0.wind > 0 }), !winds.isEmpty {
                HStack(spacing: 7 * u) {
                    ForEach(winds, id: \.wind) { w in
                        HStack(spacing: 3 * u) {
                            Circle().fill(w.color ?? .white).frame(width: 6 * u, height: 6 * u)
                            Text(w.label.replacingOccurrences(of: " km/h", with: w.wind == winds.last?.wind ? " km/h" : ""))
                        }
                    }
                }
                .font(.system(size: 11 * u)).monospacedDigit().foregroundStyle(.quiet).fixedSize().help("Where the wind reaches this speed")
            }
            if !e.link.isEmpty {
                Button { Apps.open(url: e.link) } label: {
                    Image(systemName: "arrow.up.right.square").font(.system(size: 15 * u, weight: .medium)).frame(width: 24 * u, height: 22 * u).contentShape(Rectangle())
                }
                .buttonStyle(PressScale()).help("Open its page").accessibilityLabel("Open its page")
            }
        }
        .transition(.opacity)
    }

    private var change: AnyTransition {
        calm ? .opacity : .asymmetric(insertion: .offset(y: 12 * u).combined(with: .opacity), removal: .offset(y: -12 * u).combined(with: .opacity))
    }

    /// How many of each. Pointing at one leaves only those on the map.
    private func key(_ events: [DisasterFeed.Event]) -> some View {
        HStack(spacing: 2 * u) {
            ForEach(DisasterFeed.Kind.allCases, id: \.self) { k in
                let n = events.filter { $0.kind == k }.count
                if n > 0 {
                    HStack(spacing: 3 * u) {
                        Image(systemName: k.symbol).font(.system(size: 10 * u, weight: .semibold))
                        Text("\(n)").font(.system(size: 11 * u, weight: .medium)).monospacedDigit().contentTransition(.numericText(value: Double(n)))
                    }
                    .foregroundStyle(.white.opacity(only == k ? 1 : 0.7))
                    .padding(.horizontal, 6 * u).padding(.vertical, 3 * u)
                    .background(.white.opacity(only == k ? 0.18 : 0), in: Capsule()).contentShape(Capsule())
                    .onHover { inside in withAnimation(.easeOut(duration: 0.2)) { if inside { only = k } else if only == k { only = nil } } }
                    .help(k.title).accessibilityElement(children: .ignore).accessibilityLabel("\(n) \(k.title)")
                }
            }
        }
        .shadow(color: .black, radius: 3 * u)
        .padding(.top, -6 * u).padding(.trailing, -6 * u)
    }
}

/// The sun's own storms, which have no place on the map.
private struct Sun: View {
    let event: DisasterFeed.Event
    @State private var hover = false
    @Environment(\.unit) private var u

    var body: some View {
        HStack(spacing: 5 * u) {
            Looping(loop: "spin", speed: 0.25 + event.force * 0.5) { Image(systemName: event.kind.symbol).font(.system(size: 13 * u, weight: .semibold)).foregroundStyle(danger(event)).frame(maxWidth: .infinity, maxHeight: .infinity) }
                .frame(width: 20 * u, height: 20 * u)
            Text(event.title).font(.system(size: 12 * u, weight: .medium)).lineLimit(1).fixedSize()
        }
        .padding(.leading, 5 * u).padding(.trailing, 9 * u).padding(.vertical, 3 * u)
        .background(danger(event).opacity(hover ? 0.32 : 0.18), in: Capsule()).contentShape(Capsule())
        .onHover { inside in withAnimation(.easeOut(duration: 0.2)) { hover = inside } }
        .onTapGesture { Apps.open(url: event.link) }
        .help(event.detail).accessibilityElement(children: .ignore).accessibilityLabel(event.title + ". " + event.detail).accessibilityAddTraits(.isLink)
    }
}

/// The widget's own outline, from the map inside its margins.
private struct Window: Shape {
    let x: CGFloat, y: CGFloat, corner: CGFloat
    func path(in r: CGRect) -> Path { Path(roundedRect: r.insetBy(dx: -x, dy: -y), cornerRadius: corner, style: .continuous) }
}

/// What it is, how bad, and since when.
private struct Words: View {
    let event: DisasterFeed.Event
    @Environment(\.unit) private var u

    var body: some View {
        HStack(alignment: .center, spacing: 9 * u) {
            Image(systemName: event.kind.symbol).font(.system(size: (event.kind == .volcanoes ? 16 : 21) * u, weight: .semibold)).foregroundStyle(danger(event)).frame(width: 28 * u)
            VStack(alignment: .leading, spacing: 1 * u) {
                Text(event.title).font(.system(size: 15 * u, weight: .semibold)).lineLimit(1)
                Text([event.detail, when].filter { !$0.isEmpty }.joined(separator: ", ")).font(.system(size: 12 * u)).monospacedDigit().foregroundStyle(.quiet).lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var when: String {
        let ago = Dates.ago(event.date), text = ago == "now" ? "just now" : ago + " ago"
        return [.quakes, .tornadoes, .tsunamis].contains(event.kind) ? text : "updated " + text
    }
}

/// One event: bigger the worse it is, then orange and red, and moving the way it does.
private struct Marker: View, Equatable {
    nonisolated static func == (a: Marker, b: Marker) -> Bool { a.event == b.event && a.lively == b.lively }
    let event: DisasterFeed.Event
    /// Small fires keep still.
    let lively: Bool
    @State private var there = false
    @Environment(\.unit) private var u
    @Environment(\.accessibilityReduceMotion) private var calm

    static func size(_ e: DisasterFeed.Event) -> CGFloat { 9 + 7 * CGFloat(e.force) + 3 * CGFloat(e.level - 1) }

    var body: some View {
        let d = Self.size(event) * u, c = danger(event)
        ZStack {
            Circle().fill(RadialGradient(colors: [c.opacity(0.4), c.opacity(0)], center: .center, startRadius: 0, endRadius: d * 1.2)).frame(width: d * 2.4, height: d * 2.4)
            if event.urgent || event.kind == .quakes {
                PulseRing(color: NSColor(c), time: 2.2 + Double(abs(Int(event.lon)) % 10) / 8).frame(width: d * 3, height: d * 3)
            }
            if lively, let loop { Looping(loop: loop.name, speed: loop.speed) { icon(d, c) }.frame(width: d * 1.7, height: d * 1.7) } else { icon(d, c) }
        }
        .frame(width: max(20 * u, d * 1.6), height: max(20 * u, d * 1.6)).contentShape(Circle())
        .scaleEffect(there || calm ? 1 : 0.01).opacity(there || calm ? 1 : 0)
        // From west to east, one after the other.
        .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.15 + (event.lon + 180) / 360 * 0.8)) { there = true } }
        .accessibilityElement(children: .ignore).accessibilityLabel(event.title)
    }

    private func icon(_ d: CGFloat, _ c: Color) -> some View {
        // The mountains are twice as wide as the others.
        Image(systemName: event.kind.symbol).font(.system(size: event.kind == .volcanoes ? d * 0.72 : d, weight: .bold)).foregroundStyle(c).shadow(color: .black.opacity(0.7), radius: 1.5 * u)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var loop: (name: String, speed: Double)? {
        switch event.kind {
        case .fires: ("pulse", 0.9 + event.force * 0.6)
        case .storms: ("spin", 0.8 + event.force * 1.6)
        case .tornadoes: ("swing", 1.8)
        case .floods, .tsunamis: ("float", 1.3)
        case .volcanoes: ("breathe", 1.6)
        case .quakes, .droughts, .solar: nil
        }
    }
}
