// Fires, storms, floods, volcanoes, tsunamis, tornadoes and earthquakes on one map of the world.
import AppKit
import SwiftUI

extension Catalog {
    static let disasterWidgets: [WidgetSpec] = [
        .fed("disasters", "Disasters", "globe.europe.africa.fill", .weather, "Fires, storms, floods and more around the world, on a map", size: (6, 3), least: (4, 2), most: (12, 6),
             keywords: "wildfire forest fire hurricane cyclone typhoon flood volcano tsunami tornado earthquake gdacs nasa natural map",
             options: DisasterFeed.Kind.allCases.map { k in var o = WidgetOption.toggle(k.rawValue, k.title, on: true); o.note = k.note; return o },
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
        case fires, storms, floods, volcanoes, tsunamis, tornadoes, quakes

        var title: String { self == .fires ? "Wildfires" : self == .quakes ? "Earthquakes" : rawValue.capitalized }
        var note: String? {
            switch self {
            case .tornadoes: "Only in the US: no one shares them live for the whole world."
            case .tsunamis: "Alerts for the Pacific, the Caribbean and North America."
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
        var rank: Double { Double(level) * 10 + kind.weight + force * 0.45 }
    }

    enum Part: CaseIterable { case gdacs, volcanoes, tsunamis, tornadoes, quakes }

    /// The most serious first.
    @Published private(set) var events: [Event] = []
    /// What couldn't be asked just now.
    @Published private(set) var missing: Set<Kind> = []
    private var parts: [Part: [Event]] = [:]
    override var every: Double { 600 }

    override func load() async throws {
        let got = await withTaskGroup(of: (Part, [Event]?).self) { g in
            for p in Part.allCases { g.addTask { (p, try? await Self.fetch(p)) } }
            var all: [Part: [Event]?] = [:]
            for await (p, e) in g { all[p] = .some(e) }
            return all
        }
        try Task.checkCancellation()
        guard got.values.contains(where: { $0 != nil }) else { throw URLError(.cannotConnectToHost) }
        var gone: Set<Kind> = []
        for (p, e) in got {
            if let e { parts[p] = e; continue }
            switch p {
            case .gdacs: gone.formUnion([.fires, .storms, .floods])
            case .volcanoes: gone.insert(.volcanoes)
            case .quakes: gone.insert(.quakes)
            // An alert that may be over is worse than none.
            case .tsunamis: gone.insert(.tsunamis); parts[p] = []
            case .tornadoes: gone.insert(.tornadoes); parts[p] = []
            }
        }
        if missing != gone { missing = gone }
        let now = Self.together(parts)
        if now != events { withAnimation(.smooth(duration: 0.6)) { events = now } }
    }

    override func forget() { super.forget(); parts = [:]; events = []; missing = [] }

    private nonisolated static func fetch(_ p: Part) async throws -> [Event] {
        switch p {
        case .gdacs: return gdacs(try await Web.data("https://www.gdacs.org/xml/rss.xml"))
        case .volcanoes: return volcanoes(try await Web.json("https://eonet.gsfc.nasa.gov/api/v3/events", ["category": "volcanoes", "status": "open", "days": "30"]))
        case .tornadoes: return tornadoes(try await Web.json("https://api.weather.gov/alerts/active", ["event": "Tornado Warning"]))
        case .quakes: return quakes(try await Web.json("https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/4.5_day.geojson"))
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
        let all = serious + quiet + (parts[.tsunamis] ?? []) + (parts[.tornadoes] ?? []) + (parts[.quakes] ?? [])
        return all.sorted { $0.rank != $1.rank ? $0.rank > $1.rank : $0.id < $1.id }
    }

    private nonisolated static func near(_ a: Event, _ b: Event, _ degrees: Double) -> Bool {
        let x = abs(a.lon - b.lon)
        return abs(a.lat - b.lat) < degrees && min(x, 360 - x) < degrees
    }

    nonisolated static func gdacs(_ d: Data) -> [Event] {
        let all: [Event] = Tags.read(d, ["item"]).items.compactMap { item in
            let f = item.facts
            func fact(_ k: String) -> String { f["gdacs:" + k] ?? "" }
            guard fact("iscurrent") == "true", let lat = f["geo:lat"].flatMap(Double.init), let lon = f["geo:long"].flatMap(Double.init), abs(lat) <= 90, abs(lon) <= 180 else { return nil }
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
            default: return nil   // earthquakes come from USGS, and a drought is no dot on a map
            }
            guard let id = fact("eventid").nothing else { return nil }
            return Event(id: fact("eventtype") + id, kind: kind, title: title, detail: detail, date: Dates.read(fact("datemodified")) ?? Dates.read(fact("todate")) ?? Date(), lat: lat, lon: lon,
                         level: level, force: force, link: (f["link"] ?? "").replacingOccurrences(of: "http://", with: "https://"))
        }
        return all.filter { $0.kind != .fires } + spread(all.filter { $0.kind == .fires })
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
        for e in events where e.level == 1 { calm.append((turn[e.kind, default: 0], e)); turn[e.kind, default: 0] += 1 }
        // Within a turn they keep their order.
        let rounds = (0..<max(1, most)).flatMap { n in calm.filter { $0.turn == n }.map(\.event) }
        return Array((events.filter { $0.level > 1 } + rounds).prefix(most))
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
            return Event(id: id, kind: .tornadoes, title: "Tornado warning" + (place.isEmpty ? "" : ", " + place), detail: "US", date: p["sent"].date ?? Date(),
                         lat: lats.reduce(0, +) / Double(lats.count), lon: lons.reduce(0, +) / Double(lons.count), level: 3, force: 0.5, link: "https://www.weather.gov")
        }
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

    override func fill() {
        func ago(_ hours: Double) -> Date { Date().addingTimeInterval(-hours * 3600) }
        events = Self.together([.gdacs: [
            Event(id: "1", kind: .storms, title: "Tropical storm Zita", detail: "130 km/h winds", date: ago(2), lat: -11.6, lon: -148, level: 2, force: 0.4),
            Event(id: "2", kind: .storms, title: "Hurricane Odell", detail: "215 km/h winds", date: ago(1), lat: 22, lon: -67, level: 3, force: 0.8),
            Event(id: "3", kind: .floods, title: "Flood, Bangladesh", detail: "", date: ago(9), lat: 23.7, lon: 90.4, level: 2, force: 0.5),
            Event(id: "4", kind: .fires, title: "Wildfire, Australia", detail: "342 km² burned", date: ago(5), lat: -17, lon: 133, level: 2, force: 0.6),
            Event(id: "5", kind: .fires, title: "Wildfire, South Sudan", detail: "1,197 km² burned", date: ago(4), lat: 8, lon: 28, force: 0.9),
            Event(id: "6", kind: .fires, title: "Wildfire, Portugal", detail: "61 km² burned", date: ago(7), lat: 40, lon: -8, force: 0.1),
            Event(id: "7", kind: .fires, title: "Wildfire, Brazil", detail: "188 km² burned", date: ago(11), lat: -10, lon: -55, force: 0.4),
            Event(id: "8", kind: .fires, title: "Wildfire, Canada", detail: "240 km² burned", date: ago(6), lat: 56, lon: -118, force: 0.5)],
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
    @Environment(\.unit) private var u
    @Environment(\.sample) private var sample
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        Fed(feed: feed) { f in
            let events = f.events.filter { kinds.contains($0.kind) }, tour = DisasterFeed.tour(events)
            let shown = chosen.flatMap { c in events.first { $0.id == c.id } } ?? (tour.isEmpty ? nil : tour[at % tour.count])
            ZStack(alignment: .bottomLeading) {
                map(events, shown).padding(.horizontal, -8 * u)
                foot(shown, gone: f.missing.intersection(kinds))
            }
            .overlay(alignment: .topTrailing) { key(events) }
            .onHover { over = $0; if !$0 { chosen = nil; only = nil } }
            .task(id: tour.map(\.id)) {
                at = 0
                guard !sample, !calm, tour.count > 1 else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(6))
                    // Not while someone's reading.
                    if !Task.isCancelled, !over { at = (at + 1) % tour.count }
                }
            }
        }
        .card(18)
    }

    private func map(_ events: [DisasterFeed.Event], _ shown: DisasterFeed.Event?) -> some View {
        GeometryReader { g in
            WorldMap()
            // The worst on top.
            ForEach(events.reversed()) { e in
                spot(e).position(WorldMap.point(lat: e.lat, lon: e.lon, in: g.size)).transition(.scale(scale: 0.2).combined(with: .opacity))
            }
            if let e = shown { ring(e, in: g.size) }
        }
    }

    private func spot(_ e: DisasterFeed.Event) -> some View {
        let back = only.map { $0 != e.kind } ?? false
        return Marker(event: e, lively: e.kind != .fires || e.level > 1 || e.force > 0.55)
            .opacity(back ? 0.12 : 1).animation(.easeOut(duration: 0.25), value: back)
            .onHover { inside in if inside { chosen = e } else if chosen?.id == e.id { chosen = nil } }
            .onTapGesture { if !e.link.isEmpty { Apps.open(url: e.link) } }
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

    private func foot(_ shown: DisasterFeed.Event?, gone: Set<DisasterFeed.Kind>) -> some View {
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
            if !gone.isEmpty {
                Label("Not all of it", systemImage: "wifi.exclamationmark").font(.system(size: 11 * u)).foregroundStyle(.quiet).lineLimit(1).fixedSize()
                    .help("Can't be reached right now: " + gone.map(\.title).sorted().joined(separator: ", "))
            }
        }
        .shadow(color: .black, radius: 4 * u)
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

/// What it is, how bad, and since when.
private struct Words: View {
    let event: DisasterFeed.Event
    @Environment(\.unit) private var u

    var body: some View {
        HStack(alignment: .center, spacing: 9 * u) {
            Image(systemName: event.kind.symbol).font(.system(size: 21 * u, weight: .semibold)).foregroundStyle(danger(event)).frame(width: 28 * u)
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
private struct Marker: View {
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
            if event.level > 1 || event.kind == .quakes {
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
        case .quakes: nil
        }
    }
}
