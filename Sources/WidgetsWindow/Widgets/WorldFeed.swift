// What happens in the world: wars, elections, holidays, festivals, championships, launches and more.
// Yearly events come from a list in the app's repository, the rest from open services.
import Foundation
import SwiftUI

final class WorldFeed: Feed {
    enum Group: String, CaseIterable {
        case politics, celebrations, culture, sport
        var title: String {
            switch self {
            case .politics: "World and politics"
            case .celebrations: "Celebrations"
            case .culture: "Culture and tech"
            case .sport: "Sport and sky"
            }
        }
        var symbol: String {
            switch self {
            case .politics: "building.columns.fill"
            case .celebrations: "party.popper.fill"
            case .culture: "theatermasks.fill"
            case .sport: "trophy.fill"
            }
        }
    }

    enum Kind: String, CaseIterable {
        case wars, elections, protests, summits, outbreaks, holidays, festivals, religion, awards, fairs, competitions, launches, sky

        var title: String {
            switch self {
            case .religion: "Religious days"
            case .awards: "Awards and film festivals"
            case .fairs: "Expos and fairs"
            case .launches: "Rocket launches"
            case .sky: "Eclipses and meteors"
            default: rawValue.capitalized
            }
        }
        /// What one of them is.
        var one: String {
            switch self {
            case .wars: "Armed conflict"
            case .elections: "Election"
            case .protests: "Protests"
            case .summits: "Summit"
            case .outbreaks: "Outbreak"
            case .holidays: "Holiday"
            case .festivals: "Festival"
            case .religion: "Religious day"
            case .awards: "Awards and film"
            case .fairs: "Expo or fair"
            case .competitions: "Competition"
            case .launches: "Rocket launch"
            case .sky: "In the sky"
            }
        }
        var note: String? {
            switch self {
            case .wars: "Conflicts with 1,000 or more deaths this year or last, from Wikipedia. Marked on a country, not on a front line."
            case .outbreaks: "Reports from the World Health Organization in the past 30 days."
            case .holidays: "Public holidays of the coming week."
            default: nil
            }
        }
        var symbol: String {
            switch self {
            case .wars: "shield.lefthalf.filled"
            case .elections: "checkmark.rectangle.stack.fill"
            case .protests: "megaphone.fill"
            case .summits: "person.3.fill"
            case .outbreaks: "facemask.fill"
            case .holidays: "gift.fill"
            case .festivals: "party.popper.fill"
            case .religion: "moon.stars.fill"
            case .awards: "theatermasks.fill"
            case .fairs: "building.2.fill"
            case .competitions: "trophy.fill"
            case .launches: "paperplane.fill"
            case .sky: "sparkles"
            }
        }
        var group: Group {
            switch self {
            case .wars, .elections, .protests, .summits, .outbreaks: .politics
            case .holidays, .festivals, .religion: .celebrations
            case .awards, .fairs: .culture
            case .competitions, .launches, .sky: .sport
            }
        }
        var color: Color {
            switch self {
            case .wars: Color(red: 0.86, green: 0.45, blue: 0.42)
            case .elections, .summits: Palette.blue
            case .protests: Palette.orange
            case .outbreaks: Palette.green
            case .holidays: Palette.yellow
            case .festivals: Palette.pink
            case .religion: Palette.violet
            case .awards: Color(red: 0.93, green: 0.77, blue: 0.47)
            case .fairs: Palette.teal
            case .competitions: Palette.green
            case .launches: Color(red: 0.8, green: 0.86, blue: 1)
            case .sky: Palette.violet
            }
        }
        /// So that no kind crowds out the others.
        var most: Int {
            switch self {
            case .wars: 22
            case .holidays, .launches: 5
            case .protests, .outbreaks: 7
            case .competitions, .festivals: 10
            default: 8
            }
        }
    }

    struct Event: Identifiable, Equatable, Sendable {
        let id: String, kind: Kind, name: String
        var detail = ""
        let from: Date
        /// The first moment after it.
        let to: Date
        /// What to say when the days aren't certain.
        var about = ""
        let lat: Double, lon: Double
        /// 1 to 3.
        var size = 1
        /// Its Wikipedia article, and a page of its own if it has one.
        var article = "", link = ""
        /// The countries it's in.
        var lit: [String] = []
        var shape: DisasterFeed.Shape?

        /// "tomorrow", "in 5 days", "until January 5"
        func when(_ now: Date = Date()) -> String {
            let c = Calendar.current, today = c.startOfDay(for: now), first = c.startOfDay(for: from)
            if kind == .wars { return "since " + String(c.component(.year, from: from)) }
            if kind == .protests { return "since " + Self.day(from) }
            if kind == .outbreaks { return "reported " + Self.day(from) }
            if !about.isEmpty { return about }
            let days = c.dateComponents([.day], from: today, to: first).day ?? 0
            if kind == .launches, days < 2, from > now { return (days == 0 ? "today at " : "tomorrow at ") + from.formatted(date: .omitted, time: .shortened) }
            if days > 1 { return "in \(days) days" }
            if days == 1 { return "tomorrow" }
            let last = c.startOfDay(for: to.addingTimeInterval(-1))
            return last <= today ? (days == 0 || first == last ? "today" : "last day") : "until " + Self.day(last)
        }
        static func day(_ d: Date) -> String { d.formatted(.dateTime.day().month(.wide)) }
    }

    enum Part: CaseIterable {
        case list, wars, elections, protests, sports, holidays, outbreaks, launches
        /// Seconds until it's worth asking again.
        var age: Double { self == .launches ? 3 * 3600 : self == .wars || self == .elections ? 24 * 3600 : 12 * 3600 }
        var kind: Kind? {
            switch self {
            case .list: nil
            case .wars: .wars
            case .elections: .elections
            case .protests: .protests
            case .sports: .competitions
            case .holidays: .holidays
            case .outbreaks: .outbreaks
            case .launches: .launches
            }
        }
    }

    @Published private(set) var events: [Event] = []
    @Published private(set) var missing: Set<Kind> = []
    private var parts: [Part: [Event]] = [:], asked: [Part: Date] = [:]
    private var told: [String: String] = [:]
    /// Most of it is asked once a day; this only looks whether something is due.
    override var every: Double { 1800 }

    override func load() async throws {
        // The app's own copy first: it's there at once.
        if parts[.list] == nil {
            parts[.list] = await Task.detached(priority: .userInitiated) { Self.list(Self.own, now: Date()) }.value
            show()
            // And straight on to the rest, while this is on screen.
            reload()
            return
        }
        let now = Date(), due = Part.allCases.filter { p in
            // Outbreaks only when someone wants them.
            (p != .outbreaks || key.contains("outbreaks")) && asked[p].map { now.timeIntervalSince($0) > p.age } ?? true
        }
        let got = await withTaskGroup(of: (Part, [Event]?).self) { g in
            for p in due { g.addTask { (p, try? await Self.fetch(p, now)) } }
            var all: [(Part, [Event]?)] = []
            for await one in g { all.append(one) }
            return all
        }
        try Task.checkCancellation()
        for (p, e) in got {
            if let e { parts[p] = e; asked[p] = now; if let k = p.kind { missing.remove(k) } } else if let k = p.kind, parts[p] == nil { missing.insert(k) }
        }
        show()
    }

    private func show() {
        let all = Self.together(parts)
        if all != events { withAnimation(.smooth(duration: 0.6)) { events = all } }
    }

    override func forget() { super.forget(); parts = [:]; asked = [:]; events = []; missing = []; told = [:] }

    /// Who's asking, as Wikimedia wants to know.
    private nonisolated static var who: [String: String] { ["User-Agent": "WidgetsWindow/2.2 (https://github.com/ksgix/Widgets-Window-MacOS)"] }
    private nonisolated static let wiki = "https://en.wikipedia.org/w/api.php"

    private nonisolated static func page(_ name: String) async throws -> String {
        guard let t = try await Web.json(wiki, ["action": "parse", "page": name, "prop": "wikitext", "redirects": "1", "format": "json", "formatversion": "2"], headers: who)["parse"]["wikitext"].string else { throw URLError(.badServerResponse) }
        return t
    }
    private nonisolated static func wikidata(_ q: String) async throws -> [JSON] {
        try await Web.json("https://query.wikidata.org/sparql", ["query": q, "format": "json"], headers: who)["results"]["bindings"].list
    }

    private nonisolated static func fetch(_ p: Part, _ now: Date) async throws -> [Event] {
        let year = Calendar.current.component(.year, from: now)
        switch p {
        case .list:
            let all = list(try await Web.data("https://raw.githubusercontent.com/ksgix/Widgets-Window-MacOS/main/docs/world-events.json"), now: now)
            // A broken file never takes the place of the app's own.
            guard all.count > 40 else { throw URLError(.cannotParseResponse) }
            return all
        case .wars:
            let all = wars(try await page("List_of_ongoing_armed_conflicts"))
            guard !all.isEmpty else { throw URLError(.cannotParseResponse) }
            return all
        case .elections:
            var all = elections(try await page("\(year)_national_electoral_calendar"), year: year)
            if Calendar.current.component(.year, from: now.addingTimeInterval(32 * 86400)) > year { all += elections((try? await page("\(year + 1)_national_electoral_calendar")) ?? "", year: year + 1) }
            return all
        case .protests: return protests(try await wikidata(protestQuery(now)))
        case .sports: return sports(try await wikidata(sportQuery(now)))
        case .holidays: return holidays(try await Web.json("https://date.nager.at/api/v3/NextPublicHolidaysWorldwide"), home: Locale.current.region?.identifier)
        case .outbreaks: return outbreaks(try await Web.json("https://www.who.int/api/news/diseaseoutbreaknews", ["$top": "20", "$orderby": "PublicationDate desc", "$select": "Id,Title,PublicationDate,ItemDefaultUrl"]), now: now)
        case .launches: return launches(try await Web.json("https://ll.thespacedevs.com/2.3.0/launches/upcoming/", ["limit": "15", "mode": "normal"]))
        }
    }

    /// Two or three lines about it, asked for when someone opens it.
    func about(_ e: Event) async -> String? {
        guard !e.article.isEmpty else { return nil }
        if let t = told[e.article] { return t }
        guard !sample, let name = e.article.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "_-.")))
        else { return nil }
        guard let t = try? await Web.json("https://en.wikipedia.org/api/rest_v1/page/summary/" + name, headers: Self.who)["extract"].string, !t.isEmpty else { return nil }
        if told.count > 60 { told = [:] }
        told[e.article] = t
        return t
    }

    // MARK: Choosing

    nonisolated static func together(_ parts: [Part: [Event]]) -> [Event] {
        let own = parts[.list] ?? []
        // A championship that's in the list already.
        let live = (parts[.sports] ?? []).filter { s in !own.contains { $0.kind == .competitions && abs($0.from.timeIntervalSince(s.from)) < 90000 && abs($0.lat - s.lat) < 6 && abs($0.lon - s.lon) < 9 } }
        var all = own + live
        for p in Part.allCases where p != .list && p != .sports { all += parts[p] ?? [] }
        return all
    }

    /// What's on today and tomorrow, or what starts in the next 30 days. The biggest, with something of every kind.
    nonisolated static func pick(_ events: [Event], soon: Bool, kinds: Set<Kind>, now: Date = Date(), most: Int = 40) -> [Event] {
        let c = Calendar.current, today = c.startOfDay(for: now)
        let next = c.date(byAdding: .day, value: 1, to: today) ?? now, after = c.date(byAdding: .day, value: 2, to: today) ?? now, end = c.date(byAdding: .day, value: 31, to: today) ?? now
        let fit = events.filter { e in
            guard kinds.contains(e.kind) else { return false }
            if soon { return e.from >= next && e.from < end && e.kind != .wars && e.kind != .protests && e.kind != .outbreaks }
            // Days that aren't certain can't be today.
            return e.from < after && e.to > now && e.about.isEmpty
        }
        let sorted = fit.sorted { a, b in a.size != b.size ? a.size > b.size : a.from != b.from ? (soon ? a.from < b.from : a.from > b.from) : a.id < b.id }
        var had: [Kind: Int] = [:], rounds: [(turn: Int, event: Event)] = []
        for e in sorted {
            let n = had[e.kind, default: 0]
            if n < e.kind.most { rounds.append((n, e)); had[e.kind] = n + 1 }
        }
        let order = Dictionary(uniqueKeysWithValues: Kind.allCases.enumerated().map { ($1, $0) })
        // The first of each kind, the second of each, and so on. Wars never open the round.
        return Array(rounds.sorted { a, b in
            if a.turn != b.turn { return a.turn < b.turn }
            if (a.event.kind == .wars) != (b.event.kind == .wars) { return b.event.kind == .wars }
            return a.event.size != b.event.size ? a.event.size > b.event.size : order[a.event.kind, default: 0] < order[b.event.kind, default: 0]
        }.map(\.event).prefix(most))
    }

    // MARK: Reading

    nonisolated static var own: Data { Data(base64Encoded: listData).flatMap { try? ($0 as NSData).decompressed(using: .zlib) as Data } ?? Data() }

    /// The yearly events. A star stands for every year.
    nonisolated static func list(_ d: Data, now: Date) -> [Event] {
        let j = JSON(try? JSONSerialization.jsonObject(with: d)), c = Calendar.current, year = c.component(.year, from: now)
        func day(_ s: String, _ y: Int) -> Date? {
            let p = s.split(separator: "-").map(String.init)
            guard p.count == 3, let m = Int(p[1]), let d = Int(p[2]), (1...12).contains(m), (1...31).contains(d), let y = p[0] == "*" ? y : Int(p[0]) else { return nil }
            return c.date(from: DateComponents(year: y, month: m, day: d))
        }
        return j["events"].list.compactMap { r in
            guard let kind = r[0].string.flatMap(Kind.init(rawValue:)), let name = r[1].string, let lat = r[2].number, let lon = r[3].number, abs(lat) <= 90, abs(lon) <= 180, let a = r[4].string, let b = r[5].string else { return nil }
            var y = year
            if a.hasPrefix("*"), let last = day(b, year), last.addingTimeInterval(86400) <= now { y += 1 }
            guard let from = day(a, y), let last = day(b, y), last >= from, let to = c.date(byAdding: .day, value: 1, to: last) else { return nil }
            var e = Event(id: "\(kind.rawValue) \(name) \(a)", kind: kind, name: name, from: from, to: to, about: r[6].string ?? "", lat: lat, lon: lon, size: min(3, max(1, r[8].int ?? 1)), article: r[7].string ?? "")
            let ring: [Atlas.Spot] = kind == .sky ? j["eclipses"][a].list.compactMap { p in p[0].number.flatMap { x in p[1].number.map { Atlas.Spot(lon: x, lat: $0) } } } : []
            if let first = ring.first, ring.count > 3 { e.shape = DisasterFeed.Shape(areas: [.init(rings: [Atlas.Line(ring + [first])], label: "")]) }
            return e
        }
    }

    /// Wikipedia's text without notes, and links as (article, words).
    private nonisolated static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "<ref[^>/]*/>|<ref[^>]*>[\\s\\S]*?</ref>|<!--[\\s\\S]*?-->", with: "", options: .regularExpression)
    }
    private nonisolated static let linkForm = try? NSRegularExpression(pattern: "\\[\\[([^\\]|]+)(?:\\|([^\\]]*))?\\]\\]")
    private nonisolated static func links(_ s: String) -> [(article: String, words: String)] {
        (linkForm?.matches(in: s, range: NSRange(s.startIndex..., in: s)) ?? []).compactMap { m in
            guard let a = Range(m.range(at: 1), in: s) else { return nil }
            return (String(s[a]), Range(m.range(at: 2), in: s).map { String(s[$0]) } ?? String(s[a]))
        }
    }

    /// The first two tables of Wikipedia's list: conflicts with more than 10,000 and more than 1,000 deaths this year or last.
    nonisolated static func wars(_ text: String) -> [Event] {
        let t = plain(text)
        guard let a = t.range(of: "===Major wars"), let b = t.range(of: "===Minor wars", range: a.upperBound..<t.endIndex) else { return [] }
        let end = t.range(of: "\n===", range: b.upperBound..<t.endIndex)?.lowerBound ?? t.endIndex
        var all: [Event] = []
        for (part, size) in [(t[a.upperBound..<b.lowerBound], 3), (t[b.upperBound..<end], 2)] {
            for row in String(part).components(separatedBy: "\n|-").dropFirst() {
                guard let first = row.components(separatedBy: "\n").first(where: { $0.hasPrefix("*") && !$0.hasPrefix("**") }), let start = row.range(of: "\\b(19|20)[0-9]{2}\\b", options: .regularExpression), let link = links(first).first else { continue }
                // "Myanmar civil war ([[...|since 2021]])" without what's in brackets.
                var name = first.replacingOccurrences(of: "\\[\\[(?:[^\\]|]*\\|)?([^\\]]*)\\]\\]", with: "$1", options: .regularExpression)
                name = name.replacingOccurrences(of: "\\([^)]*\\)|'''?|\\{\\{[^}]*\\}\\}", with: "", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: "* "))
                var flags: [(String, String)] = [], rest = row[...]
                while let r = rest.range(of: "\\{\\{flag[a-z+]*\\|[^}|]+", options: .regularExpression) {
                    let country = String(rest[r].split(separator: "|").last ?? "")
                    if let code = WorldPlaces.code(country) { flags.append((country, code)) }
                    rest = rest[r.upperBound...]
                }
                // Of all the countries it touches, the one its names mention first.
                let names = row.components(separatedBy: "\n").filter { $0.hasPrefix("*") }.joined(separator: " ")
                let main = flags.compactMap { f in names.range(of: String(f.0.prefix(max(4, f.0.count - 2)))).map { (names.distance(from: names.startIndex, to: $0.lowerBound), f.1) } }.min { $0.0 < $1.0 }?.1 ?? flags.first?.1
                guard !name.isEmpty, let main, let at = WorldPlaces.all[main], let year = Int(row[start]), let from = Calendar.current.date(from: DateComponents(year: year, month: 1, day: 1)) else { continue }
                all.append(Event(id: "war " + link.article, kind: .wars, name: name.prefix(1).uppercased() + name.dropFirst(), detail: size == 3 ? "10,000 or more deaths this year or last" : "1,000 or more deaths this year or last", from: from, to: .distantFuture, lat: at.lat, lon: at.lon, size: size, article: link.article, lit: [main]))
            }
        }
        return all
    }

    /// "* 16 January: [[Elections in Nigeria|Nigeria]], [[2027 Nigerian general election|President]]", or a day with several below it.
    nonisolated static func elections(_ text: String, year: Int) -> [Event] {
        let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        var all: [Event] = [], day: Date?
        for line in plain(text).components(separatedBy: "\n") where line.hasPrefix("*") {
            var body = line
            if !line.hasPrefix("**") {
                day = nil
                guard let r = line.range(of: "^\\* *[0-9]{1,2}[^:\\[]*:", options: .regularExpression) else { continue }
                let head = line[r], d = Int(head.drop { !$0.isNumber }.prefix { $0.isNumber }), m = months.firstIndex { head.contains($0) }
                if let d, let m { day = Calendar.current.date(from: DateComponents(year: year, month: m + 1, day: d)) }
                body = String(line[r.upperBound...])
            }
            let l = links(body)
            guard let day, l.count > 1, let code = WorldPlaces.code(l[0].words), let at = WorldPlaces.all[code] else { continue }
            let title = l[1].article.replacingOccurrences(of: "^[0-9]{4}(–[0-9]{2,4})? ", with: "", options: .regularExpression)
            all.append(Event(id: "vote " + l[1].article, kind: .elections, name: title.prefix(1).uppercased() + title.dropFirst(), detail: l[0].words, from: day, to: day.addingTimeInterval(86400), lat: at.capital.lat, lon: at.capital.lon,
                             size: title.contains("presidential") || title.contains("general") || title.contains("parliamentary") ? 3 : 2, article: l[1].article, lit: [code]))
        }
        return all
    }

    /// The same holiday in many countries is one event that lights them all.
    nonisolated static func holidays(_ j: JSON, home: String?) -> [Event] {
        let same = ["st. stephen's day": "Boxing Day", "second day of christmas": "Boxing Day", "christmas holiday": "Christmas Day"]
        var by: [String: (name: String, day: Date, codes: [String])] = [:]
        for h in j.list where h["types"].list.contains(where: { $0.string == "Public" }) && h["global"].bool != false {
            guard let raw = h["name"].string, let day = h["date"].date, let code = h["countryCode"].string, WorldPlaces.all[code] != nil else { continue }
            let name = same[raw.lowercased()] ?? raw
            // Moved to a Monday here and there: the first day counts.
            var one = by[name] ?? (name, day, [])
            if day < one.day { one = (name, day, one.codes) }
            if !one.codes.contains(code) { one.codes.append(code) }
            by[name] = one
        }
        return by.values.compactMap { h in
            let main = home.flatMap { h.codes.contains($0) ? $0 : nil } ?? h.codes.max { (WorldPlaces.count[$0] ?? 0, $1) < (WorldPlaces.count[$1] ?? 0, $0) }
            guard let main, let at = WorldPlaces.all[main] else { return nil }
            return Event(id: "holiday " + h.name, kind: .holidays, name: h.name, detail: h.codes.count == 1 ? WorldPlaces.name(main) : "in \(h.codes.count) countries", from: h.day, to: h.day.addingTimeInterval(86400), lat: at.lat, lon: at.lon,
                         size: h.codes.count >= 20 ? 3 : h.codes.count >= 4 ? 2 : 1, article: h.name, lit: h.codes)
        }
    }

    private nonisolated static func stamp(_ d: Date, _ days: Double) -> String { "\"\(Dates.day(d.addingTimeInterval(days * 86400)))T00:00:00Z\"^^xsd:dateTime" }
    private nonisolated static func protestQuery(_ now: Date) -> String {
        "SELECT ?e ?eLabel ?s ?coord ?article WHERE { VALUES ?k { wd:Q273120 wd:Q49776 wd:Q124757 wd:Q45382 wd:Q686984 } ?e wdt:P31 ?k ; wdt:P580 ?s ; wikibase:sitelinks ?n . FILTER(?n >= 3 && ?s >= \(stamp(now, -120)) && ?s <= \(stamp(now, 1))) FILTER NOT EXISTS { ?e wdt:P582 ?x } OPTIONAL { ?e wdt:P625 ?a } OPTIONAL { ?e wdt:P17/wdt:P36/wdt:P625 ?b } BIND(COALESCE(?a, ?b) AS ?coord) OPTIONAL { ?article schema:about ?e ; schema:isPartOf <https://en.wikipedia.org/> } SERVICE wikibase:label { bd:serviceParam wikibase:language \"en\" } } LIMIT 60"
    }
    private nonisolated static func sportQuery(_ now: Date) -> String {
        "SELECT ?e ?eLabel ?s ?f ?coord ?n ?article WHERE { { SELECT DISTINCT ?e ?s ?f ?n WHERE { ?e wdt:P582 ?f . hint:Prior hint:rangeSafe true . FILTER(?f >= \(stamp(now, -1)) && ?f <= \(stamp(now, 60))) ?e wdt:P580 ?s ; wikibase:sitelinks ?n . FILTER(?n >= 5 && ?s >= \(stamp(now, -40))) ?e wdt:P641 ?sport . } LIMIT 80 } OPTIONAL { ?e wdt:P276/wdt:P625 ?a } OPTIONAL { ?e wdt:P17/wdt:P36/wdt:P625 ?b } BIND(COALESCE(?a, ?b) AS ?coord) OPTIONAL { ?article schema:about ?e ; schema:isPartOf <https://en.wikipedia.org/> } SERVICE wikibase:label { bd:serviceParam wikibase:language \"en\" } }"
    }

    /// "Point(26.5 58.1)"
    private nonisolated static func point(_ j: JSON) -> (lon: Double, lat: Double)? {
        guard let s = j["value"].string, s.hasPrefix("Point(") else { return nil }
        let p = s.dropFirst(6).dropLast().split(separator: " ").compactMap { Double($0) }
        return p.count == 2 && abs(p[0]) <= 180 && abs(p[1]) <= 90 ? (p[0], p[1]) : nil
    }
    /// Wikidata gives days at midnight in Greenwich. A day is a day, wherever you are.
    private nonisolated static func date(_ j: JSON) -> Date? { j["value"].string.flatMap { Dates.read(String($0.prefix(10))) } }

    nonisolated static func protests(_ rows: [JSON]) -> [Event] {
        var had: Set<String> = []
        return rows.compactMap { b in
            guard let id = b["e"]["value"].string, let name = b["eLabel"]["value"].string, name.range(of: "^Q[0-9]+$", options: .regularExpression) == nil, let from = date(b["s"]), let at = point(b["coord"]), had.insert(id).inserted else { return nil }
            return Event(id: id, kind: .protests, name: name, from: from, to: .distantFuture, lat: at.lat, lon: at.lon, size: 2, article: article(b), link: id)
        }
    }

    nonisolated static func sports(_ rows: [JSON]) -> [Event] {
        var had: Set<String> = []
        return rows.compactMap { b in
            guard let id = b["e"]["value"].string, let name = b["eLabel"]["value"].string, name.range(of: "^Q[0-9]+$", options: .regularExpression) == nil, let from = date(b["s"]), let last = date(b["f"]), last >= from, let at = point(b["coord"]), had.insert(id).inserted else { return nil }
            return Event(id: id, kind: .competitions, name: name, from: from, to: last.addingTimeInterval(86400), lat: at.lat, lon: at.lon, size: (b["n"]["value"].int ?? 0) >= 9 ? 2 : 1, article: article(b), link: id)
        }
    }
    private nonisolated static func article(_ b: JSON) -> String {
        (b["article"]["value"].string?.components(separatedBy: "/wiki/").last?.removingPercentEncoding ?? "").replacingOccurrences(of: "_", with: " ")
    }

    /// "Nipah virus infection-India"
    nonisolated static func outbreaks(_ j: JSON, now: Date) -> [Event] {
        j["value"].list.compactMap { v in
            guard let id = v["Id"].string, let title = v["Title"].string, let day = v["PublicationDate"].date, now.timeIntervalSince(day) < 30 * 86400 else { return nil }
            let parts = title.replacingOccurrences(of: "–", with: "-").components(separatedBy: "-").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count > 1, let code = parts.reversed().lazy.compactMap({ WorldPlaces.code($0) }).first, let at = WorldPlaces.all[code] else { return nil }
            return Event(id: id, kind: .outbreaks, name: parts[0], detail: WorldPlaces.name(code), from: day, to: .distantFuture, lat: at.lat, lon: at.lon, size: 1, link: "https://www.who.int/emergencies/disease-outbreak-news/item" + (v["ItemDefaultUrl"].string ?? ""), lit: [code])
        }
    }

    nonisolated static func launches(_ j: JSON) -> [Event] {
        j["results"].list.compactMap { l in
            guard let id = l["id"].string, let from = l["net"].date, let name = l["name"].string, let lat = l["pad"]["latitude"].number, let lon = l["pad"]["longitude"].number, abs(lat) <= 90, abs(lon) <= 180,
                  ["SEC", "MIN", "HR", "DAY"].contains(l["net_precision"]["abbrev"].string ?? "") else { return nil }
            let n = name.components(separatedBy: " | ")
            return Event(id: id, kind: .launches, name: n.last ?? name, detail: n.count > 1 ? n[0] : "", from: from, to: from.addingTimeInterval(1800), lat: lat, lon: lon, size: name.contains("Starlink") ? 1 : 2, link: "https://nextspaceflight.com/launches/")
        }
    }

    override func fill() {
        let c = Calendar.current, today = c.startOfDay(for: Date())
        func one(_ k: Kind, _ name: String, _ detail: String, _ from: Double, _ days: Double, _ lat: Double, _ lon: Double, _ size: Int, _ lit: [String] = []) -> Event {
            Event(id: name, kind: k, name: name, detail: detail, from: today.addingTimeInterval(from * 86400), to: today.addingTimeInterval((from + days) * 86400), lat: lat, lon: lon, size: size, lit: lit)
        }
        events = [
            one(.holidays, "Midsummer", "in 6 countries", 0, 1, 62, 15, 3, ["SE", "FI", "NO", "DK", "EE", "LV"]),
            one(.festivals, "Lantern Festival", "", -1, 4, 18.8, 99, 3), one(.festivals, "Desert Arts Week", "", -2, 8, 40.8, -119.2, 2),
            one(.elections, "General election", "Uruguay", 1, 1, -34.9, -56.2, 3, ["UY"]), one(.competitions, "World Rowing Championships", "", -3, 8, -33.9, 151, 2),
            one(.competitions, "City Marathon", "", 0, 1, 35.7, 139.7, 2), one(.summits, "Ocean summit", "", 0, 3, 38.7, -9.1, 2),
            one(.awards, "Film Festival", "", -4, 10, 43.6, 7, 3), one(.fairs, "World Expo", "", -20, 120, 44.7, 20.4, 3),
            one(.launches, "Weather satellite", "Ariane 64", 0.8, 0.1, 5.2, -52.8, 2), one(.religion, "Festival of lights", "", 1, 1, 25.3, 83, 2),
            one(.sky, "Perseid meteors", "", 0, 2, 45, 60, 1), one(.festivals, "Jazz Nights", "", 0, 3, 30, -90, 1),
            one(.competitions, "Ski World Cup", "", 9, 4, 46.3, 7.5, 2), one(.fairs, "Game Fair", "", 12, 4, 51, 7, 3), one(.festivals, "Summer Carnival", "", 6, 5, -22.9, -43.2, 3),
            one(.elections, "Parliamentary election", "Kenya", 20, 1, -1.3, 36.8, 3, ["KE"]), one(.awards, "Music Awards", "", 15, 1, 34, -118.3, 3), one(.competitions, "Grand Prix", "", 17, 3, 1.3, 103.9, 2),
        ]
    }
}

// MARK: - Countries

/// Countries by code: where they are, which dots of the map they have, and what time it is on each.
enum WorldPlaces {
    struct Spot: Sendable { let lon: Double, lat: Double, capital: (lon: Double, lat: Double) }

    static let all: [String: Spot] = {
        var d: [String: Spot] = [:]
        for row in placeData.split(separator: ";") {
            let p = row.split(separator: ",").map(String.init), n = p.dropFirst().compactMap { Double($0) }
            if n.count == 4 { d[p[0]] = Spot(lon: n[0], lat: n[1], capital: (n[2], n[3])) }
        }
        return d
    }()

    private static let bytes: [UInt8] = Data(base64Encoded: dotData).flatMap { try? ($0 as NSData).decompressed(using: .zlib) as Data }.map { [UInt8]($0) } ?? []
    private static let codes = dotCountries.split(separator: ",").map(String.init)
    /// The country of each dot, in the order of `WorldMap.dots`.
    static let countries: [String] = bytes.prefix(bytes.count / 2).map { Int($0) < codes.count ? codes[Int($0)] : "" }
    static let count: [String: Int] = countries.reduce(into: [:]) { $0[$1, default: 0] += 1 }
    static let zones: [TimeZone?] = {
        let names = dotZones.split(separator: ",").map { TimeZone(identifier: String($0)) }
        return bytes.suffix(bytes.count / 2).map { Int($0) < names.count ? names[Int($0)] : nil }
    }()

    static func name(_ code: String) -> String { Locale(identifier: "en").localizedString(forRegionCode: code) ?? code }

    private static let names: [String: String] = {
        var d: [String: String] = [:]
        for c in all.keys { d[name(c).lowercased()] = c }
        for (n, c) in ["palestine": "PS", "state of palestine": "PS", "democratic republic of the congo": "CD", "dr congo": "CD", "republic of the congo": "CG", "congo": "CG", "ivory coast": "CI", "myanmar": "MM", "turkey": "TR", "türkiye": "TR", "czech republic": "CZ",
                       "syria": "SY", "russia": "RU", "south korea": "KR", "republic of korea": "KR", "north korea": "KP", "iran": "IR", "laos": "LA", "vietnam": "VN", "viet nam": "VN", "cape verde": "CV", "swaziland": "SZ", "east timor": "TL", "the gambia": "GM", "the bahamas": "BS",
                       "bosnia and herzegovina": "BA", "são tomé and príncipe": "ST", "micronesia": "FM", "federated states of micronesia": "FM", "hong kong": "HK", "taiwan": "TW", "united states of america": "US", "united kingdom": "GB", "saint kitts and nevis": "KN", "saint lucia": "LC", "saint vincent and the grenadines": "VC", "trinidad and tobago": "TT", "antigua and barbuda": "AG"] where all[c] != nil { d[n] = c }
        return d
    }()
    static func code(_ name: String) -> String? { names[name.lowercased().trimmingCharacters(in: .whitespaces)] }

    // MARK: New Year

    /// While a new year goes around the world: the dots it has reached, and the last big city among them.
    static func newYear(_ now: Date) -> (year: Int, dots: [Int], city: String)? {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let p = utc.dateComponents([.year, .month, .day, .hour], from: now)
        guard let y = p.year, let h = p.hour, p.month == 12 && p.day == 31 && h >= 10 || p.month == 1 && p.day == 1 && h < 12 else { return nil }
        let year = p.month == 12 ? y + 1 : y
        guard let start = utc.date(from: DateComponents(year: year, month: 1, day: 1)) else { return nil }
        // Midnight comes earlier the further east the clock is.
        func there(_ z: TimeZone) -> Bool { now >= start.addingTimeInterval(-Double(z.secondsFromGMT(for: start))) }
        let cities = [("Kiritimati", "Pacific/Kiritimati"), ("Auckland", "Pacific/Auckland"), ("Sydney", "Australia/Sydney"), ("Tokyo", "Asia/Tokyo"), ("Beijing", "Asia/Shanghai"), ("Bangkok", "Asia/Bangkok"), ("Dhaka", "Asia/Dhaka"), ("Delhi", "Asia/Kolkata"), ("Karachi", "Asia/Karachi"), ("Dubai", "Asia/Dubai"), ("Istanbul", "Europe/Istanbul"), ("Cairo", "Africa/Cairo"), ("Paris", "Europe/Paris"), ("London", "Europe/London"), ("the Azores", "Atlantic/Azores"), ("Rio de Janeiro", "America/Sao_Paulo"), ("Santo Domingo", "America/Santo_Domingo"), ("New York", "America/New_York"), ("Mexico City", "America/Mexico_City"), ("Denver", "America/Denver"), ("Los Angeles", "America/Los_Angeles"), ("Anchorage", "America/Anchorage"), ("Honolulu", "Pacific/Honolulu")]
        guard let city = cities.last(where: { TimeZone(identifier: $0.1).map(there) == true })?.0 else { return nil }
        return (year, zones.indices.filter { zones[$0].map(there) == true }, city)
    }
}
