// World events, as you see them: the dotted map, a ring that goes from one to the next, and a closer look at each.
import AppKit
import SwiftUI

extension Catalog {
    static let worldWidgets: [WidgetSpec] = [
        .fed("world", "World events", "globe.desk.fill", .news, "Wars, elections, holidays, festivals, championships and launches, on a map", size: (6, 3), least: (4, 2), most: (12, 6),
             keywords: "world map events war conflict election vote holiday new year christmas festival burning man concert carnival summit protest expo fair oscars olympics championship marathon formula 1 rocket launch eclipse meteor ramadan easter outbreak",
             options: [.choice("when", "Show", [("now", "What's on now"), ("soon", "The next 30 days")])] + WorldFeed.Kind.allCases.map { k in var o = WidgetOption.toggle(k.rawValue, k.title, on: k != .outbreaks); o.note = k.note; return o },
             WorldFeed.self, key: { $0.on("outbreaks") ? "outbreaks" : "" }) { f, c in
            WorldTile(feed: f, soon: c.options["when"] == "soon", kinds: Set(WorldFeed.Kind.allCases.filter { c.options.on($0.rawValue) })) { c.change("when", $0 ? "soon" : "now") }
        },
    ]
}

private struct WorldTile: View {
    let feed: WorldFeed
    let soon: Bool
    let kinds: Set<WorldFeed.Kind>
    let turn: (Bool) -> Void
    /// Which one it's telling about.
    @State private var at = 0
    @State private var over = false
    @State private var chosen: WorldFeed.Event?
    /// The group under the pointer in the key: the others step back.
    @State private var only: WorldFeed.Group?
    /// The one it's zoomed in on, and what Wikipedia says about it.
    @State private var opened: WorldFeed.Event?
    @State private var story: String?
    /// Where the camera is or was last, and how far on the way: 0 is the whole world.
    @State private var place = Atlas.Place(lon: 0, lat: 0, span: 40)
    @State private var part = 0.0
    @State private var tall = 0.45
    /// What it covers and its colour, also on the way back.
    @State private var shape: DisasterFeed.Shape?
    @State private var tint = Color.white
    @Environment(\.unit) private var u
    @Environment(\.edge) private var edge
    @Environment(\.sample) private var sample
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        Fed(feed: feed) { f in
            let events = WorldFeed.pick(f.events, soon: soon, kinds: kinds), tour = Array(events.prefix(12))
            let shown = chosen.flatMap { c in events.first { $0.id == c.id } } ?? opened ?? (tour.isEmpty ? nil : tour[at % tour.count])
            let year = soon ? nil : WorldPlaces.newYear(Date())
            ZStack(alignment: .bottomLeading) {
                map(events, shown, year?.dots).padding(.horizontal, -8 * u)
                foot(shown, gone: f.missing.intersection(kinds), year: year.map { (year: $0.year, city: $0.city) })
            }
            .overlay(alignment: .topLeading) { if opened == nil { choice } else { back } }
            .overlay(alignment: .topTrailing) { key(events).opacity(opened == nil ? 1 : 0).allowsHitTesting(opened == nil) }
            .animation(.easeOut(duration: 0.3), value: opened?.id)
            .animation(.smooth(duration: 0.6), value: soon)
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
        .task(id: opened) {
            guard let e = opened, let s = await feed.about(e), !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.35)) { story = s }
        }
    }

    // MARK: Zooming in

    private func open(_ e: WorldFeed.Event) {
        guard opened?.id != e.id else { close(); return }
        guard opened == nil, part == 0 else {
            // Out of one, and into the other.
            close()
            Task { try? await Task.sleep(for: .seconds(calm ? 0 : 0.75)); if opened == nil { fly(to: e) } }
            return
        }
        fly(to: e)
    }

    private func fly(to e: WorldFeed.Event) {
        chosen = nil
        story = nil
        tint = e.kind.color
        shape = e.shape
        // An eclipse is seen whole. A country needs more room than a town.
        var to = Atlas.Place(lon: e.lon, lat: e.lat, span: e.lit.isEmpty ? 14 : 32)
        if let all = e.shape?.place(near: e.lon, tall: tall) { to = Atlas.Place(lon: all.lon, lat: all.lat, span: min(150, all.span * 1.15)) }
        // First turn the camera: from out here it makes no difference. Then go.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { place = to }
        DispatchQueue.main.async { withAnimation(calm ? nil : .smooth(duration: 1)) { opened = e; part = 1 } }
    }

    private func close() {
        chosen = nil
        withAnimation(calm ? nil : .smooth(duration: 0.8)) { opened = nil; story = nil; part = 0 }
    }

    // MARK: The map

    private func map(_ events: [WorldFeed.Event], _ shown: WorldFeed.Event?, _ newYear: [Int]?) -> some View {
        let nudges = Self.nudges(events)
        return GeometryReader { g in
            Flight(to: place, part: part, size: g.size) { cam in
                ZStack(alignment: .topLeading) {
                    ground(shown, newYear).scaleEffect(x: cam.scaleX, y: cam.scaleY, anchor: .topLeading).offset(x: cam.x, y: cam.y)
                        .opacity(max(0, 1 - cam.part * 2.2))
                    if cam.part > 0.001 { Region(place: place, shape: shape, color: tint, camera: cam, size: g.size) }
                    LinearGradient(colors: [.black.opacity(0), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                        .frame(height: g.size.height * 0.5 + 18 * u).padding(.horizontal, -10 * u).frame(maxHeight: .infinity, alignment: .bottom).offset(y: 18 * u)
                        .opacity(cam.part).allowsHitTesting(false)
                    // The first ones on top.
                    ForEach(events.reversed()) { e in
                        pin(e).position(spot(e, cam, g.size, nudges)).transition(.scale(scale: 0.2).combined(with: .opacity))
                    }
                    if let e = shown, opened == nil { ring(e, at: spot(e, Atlas.Camera(), g.size, nudges)).opacity(1 - min(1, cam.part * 4)).transition(.opacity) }
                }
                .frame(width: g.size.width, height: g.size.height)
            }
            .contentShape(Rectangle())
            .onTapGesture { if opened != nil { close() } }
            .onAppear { tall = g.size.height / max(1, g.size.width) }
            .onChange(of: g.size) { tall = g.size.height / max(1, g.size.width) }
        }
        .clipShape(MapWindow(x: 10 * u, y: 18 * u, corner: 26 * edge))
    }

    /// The dots, with the countries it's telling about lit up, and the ones where a new year has begun.
    private func ground(_ shown: WorldFeed.Event?, _ newYear: [Int]?) -> some View {
        ZStack {
            WorldMap()
            if let newYear { LitDots(dots: newYear, color: Palette.yellow.opacity(0.5)).equatable() }
            if let e = shown, !e.lit.isEmpty {
                LitDots(dots: LitDots.of(e.lit), color: e.kind.color.opacity(e.kind == .wars ? 0.6 : 0.85)).equatable().id(e.id).transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.7), value: shown?.id)
        .allowsHitTesting(false)
    }

    /// Several in one city stand around it instead of on top of each other.
    private static func nudges(_ events: [WorldFeed.Event]) -> [String: CGSize] {
        var had: [WorldFeed.Event] = [], out: [String: CGSize] = [:]
        for e in events {
            let n = had.filter { abs($0.lat - e.lat) < 2.5 && abs($0.lon - e.lon) < 3.5 }.count
            if n > 0 { let a = Double(n) * 2.1; out[e.id] = CGSize(width: cos(a) * 15, height: sin(a) * 13) }
            had.append(e)
        }
        return out
    }

    private func spot(_ e: WorldFeed.Event, _ cam: Atlas.Camera, _ size: CGSize, _ nudges: [String: CGSize]) -> CGPoint {
        let p = cam.at(WorldMap.point(lat: e.lat, lon: e.lon, in: size)), n = nudges[e.id] ?? .zero, k = u * max(0, 1 - cam.part)
        return CGPoint(x: p.x + n.width * k, y: p.y + n.height * k)
    }

    private func pin(_ e: WorldFeed.Event) -> some View {
        let back = only.map { $0 != e.kind.group } ?? false
        return Pin(event: e).equatable()
            .opacity(back ? 0.12 : 1).animation(.easeOut(duration: 0.25), value: back)
            .onHover { inside in if inside { chosen = e } else if chosen?.id == e.id { chosen = nil } }
            .onTapGesture { open(e) }
    }

    /// Glides to the one it's telling about.
    private func ring(_ e: WorldFeed.Event, at p: CGPoint) -> some View {
        let d = Pin.size(e) * 2.2 * u
        let glide: Animation? = calm ? nil : .spring(response: chosen == nil ? 0.9 : 0.35, dampingFraction: 0.78)
        return Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.6 * u).frame(width: d, height: d)
            .shadow(color: e.kind.color, radius: 6 * u)
            .position(p).animation(glide, value: e.id)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    // MARK: Around it

    private var choice: some View {
        HStack(spacing: 2 * u) {
            ForEach([false, true], id: \.self) { s in
                Button { at = 0; turn(s) } label: {
                    Text(s ? "30 days" : "Now").font(.system(size: 11 * u, weight: .semibold)).foregroundStyle(.white.opacity(soon == s ? 1 : 0.6))
                        .padding(.horizontal, 8 * u).padding(.vertical, 3 * u).background(.white.opacity(soon == s ? 0.2 : 0), in: Capsule()).contentShape(Capsule())
                }
                .buttonStyle(.plain).help(s ? "What starts in the next 30 days" : "What's on today and tomorrow").accessibilityAddTraits(soon == s ? .isSelected : [])
            }
        }
        .padding(2 * u).background(.black.opacity(0.25), in: Capsule())
        .padding(.top, -7 * u).padding(.leading, -7 * u).transition(.opacity)
    }

    private var back: some View {
        Button(action: close) {
            Label("World", systemImage: "chevron.left").font(.system(size: 12 * u, weight: .semibold))
                .padding(.horizontal, 9 * u).padding(.vertical, 5 * u).background(.white.opacity(0.16), in: Capsule()).contentShape(Capsule())
        }
        .buttonStyle(PressScale()).help("Back to the whole world")
        .padding(.top, -6 * u).padding(.leading, -6 * u).transition(.opacity)
    }

    /// How many of each group. Pointing at one leaves only those on the map.
    private func key(_ events: [WorldFeed.Event]) -> some View {
        HStack(spacing: 2 * u) {
            ForEach(WorldFeed.Group.allCases, id: \.self) { k in
                let n = events.filter { $0.kind.group == k }.count
                if n > 0 {
                    HStack(spacing: 3 * u) {
                        Image(systemName: k.symbol).font(.system(size: 10 * u, weight: .semibold))
                        Text("\(n)").font(.system(size: 11 * u, weight: .medium)).monospacedDigit().contentTransition(.numericText(value: Double(n)))
                    }
                    .foregroundStyle(.white.opacity(only == k ? 1 : 0.7))
                    .padding(.horizontal, 6 * u).padding(.vertical, 3 * u)
                    .background(.white.opacity(only == k ? 0.18 : 0), in: Capsule()).contentShape(Capsule())
                    .onHover { inside in withAnimation(.easeOut(duration: 0.2)) { if inside { only = k } else if only == k { only = nil } } }
                    .help(k.title).accessibilityElement(children: .ignore).accessibilityLabel("\(n), \(k.title)")
                }
            }
        }
        .shadow(color: .black, radius: 3 * u)
        .padding(.top, -6 * u).padding(.trailing, -6 * u)
    }

    private func foot(_ shown: WorldFeed.Event?, gone: Set<WorldFeed.Kind>, year: (year: Int, city: String)?) -> some View {
        HStack(alignment: .bottom, spacing: 10 * u) {
            ZStack(alignment: .bottomLeading) {
                if let e = shown {
                    Told(event: e, story: opened?.id == e.id ? story : nil).id(e.id).transition(change)
                } else {
                    Text(kinds.isEmpty ? "Choose what to show in this widget's options" : "Nothing on right now").font(.system(size: 14 * u, weight: .medium))
                }
            }
            .animation(.smooth(duration: 0.45), value: shown?.id)
            Spacer(minLength: 0)
            if let e = opened { page(e) } else {
                VStack(alignment: .trailing, spacing: 4 * u) {
                    if !gone.isEmpty {
                        Label("Not all of it", systemImage: "wifi.exclamationmark").font(.system(size: 11 * u)).foregroundStyle(.quiet).lineLimit(1).fixedSize()
                            .help("Can't be reached right now: " + gone.map(\.title).sorted().joined(separator: ", "))
                    }
                    if let year {
                        Label("It's \(String(year.year)) in \(year.city)", systemImage: "party.popper.fill").font(.system(size: 12 * u, weight: .medium)).lineLimit(1).fixedSize()
                            .padding(.horizontal, 9 * u).padding(.vertical, 4 * u).background(Palette.yellow.opacity(0.22), in: Capsule())
                    }
                }
            }
        }
        .shadow(color: .black, radius: 4 * u)
    }

    @ViewBuilder private func page(_ e: WorldFeed.Event) -> some View {
        let article = e.article.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? ""
        let url = article.isEmpty ? e.link : "https://en.wikipedia.org/wiki/" + article
        if !url.isEmpty {
            Button { Apps.open(url: url) } label: {
                Image(systemName: "arrow.up.right.square").font(.system(size: 15 * u, weight: .medium)).frame(width: 24 * u, height: 22 * u).contentShape(Rectangle())
            }
            .buttonStyle(PressScale()).help(article.isEmpty ? "Open its page" : "Read more on Wikipedia").accessibilityLabel("Read more")
        }
    }

    private var change: AnyTransition {
        calm ? .opacity : .asymmetric(insertion: .offset(y: 12 * u).combined(with: .opacity), removal: .offset(y: -12 * u).combined(with: .opacity))
    }
}

/// Some of the map's dots in another colour, exactly over the others.
private struct LitDots: View, Equatable {
    let dots: [Int]
    let color: Color

    static func of(_ countries: [String]) -> [Int] {
        let wanted = Set(countries)
        return WorldPlaces.countries.indices.filter { wanted.contains(WorldPlaces.countries[$0]) }
    }

    var body: some View {
        Canvas { g, size in
            let w = size.width / CGFloat(WorldMap.across), h = size.height / CGFloat(WorldMap.down), d = min(w, h) * 0.72
            let land = WorldMap.dots
            var p = Path()
            for i in dots where i < land.count {
                let x = CGFloat(land[i] % WorldMap.across) + 0.5, y = CGFloat(land[i] / WorldMap.across) + 0.5
                p.addEllipse(in: CGRect(x: x * w - d / 2, y: y * h - d / 2, width: d, height: d))
            }
            g.fill(p, with: .color(color))
        }
        .accessibilityHidden(true)
    }
}

/// What it is, when, and more once it's open.
private struct Told: View {
    let event: WorldFeed.Event
    let story: String?
    @Environment(\.unit) private var u

    var body: some View {
        HStack(alignment: .top, spacing: 9 * u) {
            Image(systemName: event.kind.symbol).font(.system(size: 18 * u, weight: .semibold)).foregroundStyle(event.kind.color).frame(width: 28 * u, height: 32 * u)
            VStack(alignment: .leading, spacing: 1 * u) {
                Text(event.name).font(.system(size: 15 * u, weight: .semibold)).lineLimit(1)
                Text([event.kind.one, event.detail, event.when()].filter { !$0.isEmpty }.joined(separator: ", ")).font(.system(size: 12 * u)).monospacedDigit().foregroundStyle(.quiet).lineLimit(1)
                if let story {
                    Text(story).font(.system(size: 12 * u)).foregroundStyle(.white.opacity(0.85)).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 420 * u, alignment: .leading).padding(.top, 4 * u).transition(.opacity)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One event on the map. Celebrations move, and wars don't.
private struct Pin: View, Equatable {
    nonisolated static func == (a: Pin, b: Pin) -> Bool { a.event == b.event }
    let event: WorldFeed.Event
    @State private var there = false
    @Environment(\.unit) private var u
    @Environment(\.accessibilityReduceMotion) private var calm

    static func size(_ e: WorldFeed.Event) -> CGFloat { 8 + 2.5 * CGFloat(e.size) }

    var body: some View {
        let d = Self.size(event) * u, c = event.kind.color
        ZStack {
            Circle().fill(RadialGradient(colors: [c.opacity(event.kind == .wars ? 0.25 : 0.4), c.opacity(0)], center: .center, startRadius: 0, endRadius: d * 1.2)).frame(width: d * 2.4, height: d * 2.4)
            if event.size > 2, event.kind != .wars {
                PulseRing(color: NSColor(c), time: 2.6 + Double(abs(Int(event.lon)) % 10) / 8).frame(width: d * 2.8, height: d * 2.8)
            }
            if event.size > 1, let loop { Looping(loop: loop.name, speed: loop.speed) { icon(d, c) }.frame(width: d * 1.8, height: d * 1.8) } else { icon(d, c) }
        }
        .frame(width: max(20 * u, d * 1.6), height: max(20 * u, d * 1.6)).contentShape(Circle())
        .scaleEffect(there || calm ? 1 : 0.01).opacity(there || calm ? 1 : 0)
        // From west to east, one after the other.
        .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.15 + (event.lon + 180) / 360 * 0.8)) { there = true } }
        .accessibilityElement(children: .ignore).accessibilityLabel(event.name)
    }

    private func icon(_ d: CGFloat, _ c: Color) -> some View {
        Image(systemName: event.kind.symbol).font(.system(size: event.kind == .summits ? d * 0.8 : d, weight: .bold)).foregroundStyle(c).shadow(color: .black.opacity(0.7), radius: 1.5 * u)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var loop: (name: String, speed: Double)? {
        switch event.kind {
        case .festivals, .holidays: ("swing", 1)
        case .launches: ("float", 1.4)
        case .competitions, .awards: ("breathe", 1.5)
        case .sky: ("pulse", 0.8)
        default: nil
        }
    }
}
