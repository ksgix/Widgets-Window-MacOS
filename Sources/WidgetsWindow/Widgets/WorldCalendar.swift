// Days that can be worked out for any year: festivals and races with a rule, religious days, meteors and eclipses.
// Every rule here gave the real days in each past year it was tried on (see ReaderChecks). One that didn't was left out.
import Foundation

struct WorldCalendar {
    typealias Days = (from: Date, to: Date)
    struct Rule {
        let kind: WorldFeed.Kind, name: String, lat: Double, lon: Double, size: Int, article: String
        var lit: [String] = []
        let days: (Int) -> [Days]
    }

    private let c: Calendar
    init(_ zone: TimeZone = .current) { var c = Calendar(identifier: .gregorian); c.timeZone = zone; self.c = c }

    // MARK: Working days out

    func day(_ y: Int, _ m: Int, _ d: Int) -> Date { c.date(from: DateComponents(year: y, month: m, day: d)) ?? .distantPast }
    private func plus(_ d: Date, _ n: Int) -> Date { c.date(byAdding: .day, value: n, to: d) ?? d }
    /// The first such weekday on or after a day. Sunday is 1.
    private func on(_ y: Int, _ m: Int, _ d: Int, _ weekday: Int) -> Date { let s = day(y, m, d); return plus(s, (weekday - c.component(.weekday, from: s) + 7) % 7) }
    private func nth(_ y: Int, _ m: Int, _ weekday: Int, _ n: Int) -> Date { on(y, m, 1 + 7 * (n - 1), weekday) }
    private func last(_ y: Int, _ m: Int, _ weekday: Int) -> Date { let s = plus(m == 12 ? day(y + 1, 1, 1) : day(y, m + 1, 1), -7); return plus(s, (weekday - c.component(.weekday, from: s) + 7) % 7) }

    /// Western Easter, after Butcher.
    func easter(_ y: Int) -> Date {
        let a = y % 19, b = y / 100, k = y % 100, d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30, i = k / 4, l = (32 + 2 * e + 2 * i - h - k % 4) % 7, m = (a + 11 * h + 22 * l) / 451, n = h + l - 7 * m + 114
        return day(y, n / 31, n % 31 + 1)
    }
    /// Orthodox Easter, after Meeus. The Julian calendar is 13 days behind until 2100.
    func orthodox(_ y: Int) -> Date {
        let d = (19 * (y % 19) + 15) % 30, e = (2 * (y % 4) + 4 * (y % 7) - d + 34) % 7, n = d + e + 114
        return plus(day(y, n / 31, n % 31 + 1), 13)
    }

    /// The days of a year that are this month and day in another calendar. There can be none, or two.
    private func other(_ id: Calendar.Identifier, _ month: Int, _ d: Int, _ y: Int) -> [Date] {
        var o = Calendar(identifier: id)
        o.timeZone = c.timeZone
        return (0..<366).compactMap { n in
            let at = plus(day(y, 1, 1), n), p = o.dateComponents([.month, .day], from: at.addingTimeInterval(12 * 3600))
            return p.month == month && p.day == d && p.isLeapMonth != true && c.component(.year, from: at) == y ? at : nil
        }
    }

    /// When the moon is new (k whole) or full (k and a half), after Meeus, to a few minutes.
    static func moon(_ k: Double) -> Date {
        let t: Double = k / 1236.85, r: Double = .pi / 180, e: Double = 1 - 0.002516 * t
        let full: Bool = k - k.rounded(.down) > 0.25
        let sun: Double = (2.5534 + 29.1053567 * k) * r
        let moon: Double = (201.5643 + 385.81693528 * k) * r
        let node: Double = (160.7108 + 390.67050284 * k) * r
        let size: [Double] = full ? [-0.40614, 0.17302, 0.01614, 0.01043, 0.00734, -0.00515, 0.00209] : [-0.4072, 0.17241, 0.01608, 0.01039, 0.00739, -0.00514, 0.00208]
        let wave: [Double] = [sin(moon), e * sin(sun), sin(2 * moon), sin(2 * node), e * sin(moon - sun), e * sin(moon + sun), e * e * sin(2 * sun)]
        var j: Double = 2451550.09766 + 29.530588861 * k
        j += 0.00015437 * t * t
        for i in size.indices { j += size[i] * wave[i] }
        return Date(timeIntervalSince1970: (j - 2440587.5) * 86400 - 70)
    }

    /// The day in India on which a new or full moon falls between two dates, moved by one when it's before or after an hour.
    private func india(_ y: Int, _ a: (Int, Int), _ b: (Int, Int), full: Bool, _ move: (Double) -> Int) -> [Days] {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        guard let from = utc.date(from: DateComponents(year: y, month: a.0, day: a.1)), let to = utc.date(from: DateComponents(year: y, month: b.0, day: b.1)) else { return [] }
        var k = (Double(y - 2000) * 12.3685).rounded(.down) - 2 + (full ? 0.5 : 0)
        while Self.moon(k) < from { k += 1 }
        let at = Self.moon(k).addingTimeInterval(5.5 * 3600)
        guard Self.moon(k) < to else { return [] }
        let p = utc.dateComponents([.year, .month, .day, .hour, .minute], from: at)
        return one(plus(day(p.year ?? y, p.month ?? 1, p.day ?? 1), move(Double(p.hour ?? 0) + Double(p.minute ?? 0) / 60)))
    }

    private func one(_ d: Date) -> [Days] { [(d, plus(d, 1))] }
    /// Both days included.
    private func span(_ a: Date, _ b: Date) -> [Days] { [(a, plus(b, 1))] }
    private func fixed(_ m: Int, _ d: Int, _ m2: Int? = nil, _ d2: Int? = nil) -> (Int) -> [Days] { { y in span(day(y, m, d), day(y, m2 ?? m, d2 ?? d)) } }

    // MARK: The rules

    var rules: [Rule] {
        let sunday = 1, monday = 2, tuesday = 3, wednesday = 4, thursday = 5, friday = 6, saturday = 7
        var all: [Rule] = []
        func add(_ k: WorldFeed.Kind, _ name: String, _ lat: Double, _ lon: Double, _ size: Int, _ article: String = "", lit: [String] = [], days: @escaping (Int) -> [Days]) {
            all.append(Rule(kind: k, name: name, lat: lat, lon: lon, size: size, article: article.isEmpty ? name : article, lit: lit, days: days))
        }
        // Festivals
        add(.festivals, "Burning Man", 40.79, -119.2, 3) { y in span(plus(nth(y, 9, monday, 1), -8), nth(y, 9, monday, 1)) }
        add(.festivals, "Oktoberfest", 48.13, 11.55, 3) { y in span(on(y, 9, 15, saturday), max(nth(y, 10, sunday, 1), day(y, 10, 3))) }
        add(.festivals, "Rio Carnival", -22.91, -43.2, 3) { y in span(plus(easter(y), -51), plus(easter(y), -46)) }
        add(.festivals, "Mardi Gras", 29.95, -90.07, 2, "Mardi Gras in New Orleans") { y in one(plus(easter(y), -47)) }
        add(.festivals, "Coachella", 33.68, -116.23, 3) { y in span(on(y, 4, 9, friday), plus(on(y, 4, 9, friday), 9)) }
        add(.festivals, "Tomorrowland", 51.09, 4.38, 3, "Tomorrowland (festival)") { y in span(plus(last(y, 7, sunday), -9), last(y, 7, sunday)) }
        add(.festivals, "Roskilde Festival", 55.62, 12.08, 2) { y in span(plus(nth(y, 7, saturday, 1), -7), nth(y, 7, saturday, 1)) }
        add(.festivals, "Fuji Rock Festival", 36.8, 138.78, 2) { y in span(plus(last(y, 7, sunday), -2), last(y, 7, sunday)) }
        add(.festivals, "Edinburgh Festival Fringe", 55.95, -3.19, 2) { y in span(plus(last(y, 8, monday), -24), last(y, 8, monday)) }
        add(.festivals, "Montreux Jazz Festival", 46.44, 6.9, 2) { y in span(on(y, 6, 30, friday), plus(on(y, 6, 30, friday), 15)) }
        add(.festivals, "La Tomatina", 39.42, -0.79, 2) { y in one(last(y, 8, wednesday)) }
        add(.festivals, "Up Helly Aa", 60.15, -1.14, 1) { y in one(last(y, 1, tuesday)) }
        add(.festivals, "Albuquerque Balloon Fiesta", 35.2, -106.6, 1, "Albuquerque International Balloon Fiesta") { y in span(nth(y, 10, saturday, 1), plus(nth(y, 10, saturday, 1), 8)) }
        add(.festivals, "Songkran", 13.76, 100.5, 2, "Songkran (Thailand)", lit: ["TH"], days: fixed(4, 13, 4, 15))
        add(.festivals, "San Fermín", 42.82, -1.64, 2, days: fixed(7, 6, 7, 14))
        add(.festivals, "Gion Matsuri", 35, 135.77, 1, days: fixed(7, 1, 7, 31))
        add(.festivals, "Day of the Dead", 19.43, -99.13, 2, lit: ["MX"], days: fixed(11, 1, 11, 2))
        add(.festivals, "Falles", 39.47, -0.38, 1, days: fixed(3, 15, 3, 19))
        add(.festivals, "Naadam", 47.92, 106.9, 1, lit: ["MN"], days: fixed(7, 11, 7, 13))
        add(.festivals, "Inti Raymi", -13.52, -71.97, 1, days: fixed(6, 24))
        add(.festivals, "Sapporo Snow Festival", 43.06, 141.35, 2, days: fixed(2, 4, 2, 11))
        add(.festivals, "Saint Patrick's Day", 53.35, -6.26, 2, lit: ["IE"], days: fixed(3, 17))
        add(.festivals, "Lunar New Year", 39.9, 116.4, 3, "Chinese New Year", lit: ["CN", "TW", "SG", "MY", "KR", "VN"]) { y in other(.chinese, 1, 1, y).flatMap { one($0) } }
        // Celebrated by everyone
        add(.holidays, "New Year's Eve", 40.76, -73.99, 3, days: fixed(12, 31))
        // Awards, fairs and meetings
        add(.awards, "Nobel Prize ceremonies", 59.33, 18.06, 3, "Nobel Prize", days: fixed(12, 10))
        add(.fairs, "San Diego Comic-Con", 32.71, -117.16, 2) { y in span(on(y, 7, 20, thursday), plus(on(y, 7, 20, thursday), 3)) }
        add(.summits, "World Economic Forum", 46.8, 9.84, 3) { y in span(nth(y, 1, monday, 3), plus(nth(y, 1, monday, 3), 4)) }
        add(.summits, "Munich Security Conference", 48.14, 11.57, 2) { y in span(on(y, 2, 12, friday), plus(on(y, 2, 12, friday), 2)) }
        add(.summits, "UN General Assembly debate opens", 40.75, -73.97, 3, "General debate of the United Nations General Assembly") { y in one(on(y, 9, 19, tuesday)) }
        // Sport
        add(.competitions, "Australian Open", -37.82, 144.98, 3) { y in span(on(y, 1, 12, sunday), plus(on(y, 1, 12, sunday), 14)) }
        add(.competitions, "French Open", 48.85, 2.25, 3) { y in span(on(y, 5, 22, sunday), plus(on(y, 5, 22, sunday), 14)) }
        add(.competitions, "Wimbledon", 51.43, -0.21, 3, "Wimbledon Championships") { y in span(on(y, 6, 27, monday), plus(on(y, 6, 27, monday), 13)) }
        add(.competitions, "US Open", 40.75, -73.85, 3, "US Open (tennis)") { y in span(plus(nth(y, 9, monday, 1), -8), plus(nth(y, 9, monday, 1), 6)) }
        add(.competitions, "Super Bowl", 39.5, -98.35, 3, lit: ["US"]) { y in one(nth(y, 2, sunday, 2)) }
        add(.competitions, "Masters Tournament", 33.5, -82.02, 2) { y in span(plus(nth(y, 4, sunday, 2), -3), nth(y, 4, sunday, 2)) }
        add(.competitions, "Kentucky Derby", 38.2, -85.77, 2) { y in one(nth(y, 5, saturday, 1)) }
        add(.competitions, "Indianapolis 500", 39.8, -86.23, 2) { y in one(plus(last(y, 5, monday), -1)) }
        add(.competitions, "Tokyo Marathon", 35.69, 139.69, 2) { y in one(nth(y, 3, sunday, 1)) }
        add(.competitions, "Boston Marathon", 42.35, -71.08, 2) { y in one(nth(y, 4, monday, 3)) }
        add(.competitions, "Chicago Marathon", 41.88, -87.62, 2) { y in one(nth(y, 10, sunday, 2)) }
        add(.competitions, "New York City Marathon", 40.77, -73.97, 2) { y in one(nth(y, 11, sunday, 1)) }
        // Religious days
        add(.religion, "Epiphany", 41.9, 12.45, 1, "Epiphany (holiday)", days: fixed(1, 6))
        add(.religion, "Orthodox Christmas", 55.75, 37.62, 2, "Christmas", days: fixed(1, 7))
        add(.religion, "Easter", 41.9, 12.45, 3) { y in one(easter(y)) }
        add(.religion, "Orthodox Easter", 37.98, 23.73, 2, "Easter") { y in one(orthodox(y)) }
        add(.religion, "Ramadan", 21.42, 39.83, 3) { y in other(.islamicUmmAlQura, 9, 1, y).flatMap { a in (28...31).compactMap { n in other(.islamicUmmAlQura, 10, 1, c.component(.year, from: plus(a, n))).contains(plus(a, n)) ? (from: a, to: plus(a, n)) : nil } } }
        add(.religion, "Eid al-Fitr", 21.42, 39.83, 3) { y in other(.islamicUmmAlQura, 10, 1, y).flatMap { span($0, plus($0, 2)) } }
        add(.religion, "Eid al-Adha", 21.42, 39.83, 3) { y in other(.islamicUmmAlQura, 12, 10, y).flatMap { span($0, plus($0, 3)) } }
        add(.religion, "Passover", 31.78, 35.23, 2) { y in other(.hebrew, 8, 15, y).flatMap { span($0, plus($0, 6)) } }
        add(.religion, "Rosh Hashanah", 31.78, 35.23, 2) { y in other(.hebrew, 1, 1, y).flatMap { span($0, plus($0, 1)) } }
        add(.religion, "Yom Kippur", 31.78, 35.23, 2) { y in other(.hebrew, 1, 10, y).flatMap { one($0) } }
        add(.religion, "Hanukkah", 31.78, 35.23, 2) { y in other(.hebrew, 3, 25, y).flatMap { span($0, plus($0, 7)) } }
        add(.religion, "Holi", 27.58, 77.7, 2, lit: ["IN", "NP"]) { y in india(y, (2, 28), (3, 30), full: true) { $0 >= 16.67 ? 1 : 0 } }
        add(.religion, "Diwali", 25.32, 82.99, 3, lit: ["IN", "NP"]) { y in india(y, (10, 17), (11, 17), full: false) { $0 < 18.5 ? -1 : 0 } }
        // The nights with the most meteors
        let showers: [(String, (Int, Int), (Int, Int), Double, Double)] = [
            ("Quadrantid meteors", (1, 3), (1, 4), 52.0, 20.0), ("Lyrid meteors", (4, 21), (4, 22), 45, -100), ("Eta Aquariid meteors", (5, 5), (5, 6), -25, 133), ("Perseid meteors", (8, 12), (8, 13), 45, 5), ("Orionid meteors", (10, 20), (10, 21), 35, -110), ("Leonid meteors", (11, 17), (11, 18), 40, 100), ("Geminid meteors", (12, 13), (12, 14), 35, -20),
        ]
        for (name, a, b, lat, lon) in showers {
            add(.sky, name, lat, lon, 1, (name.components(separatedBy: " ").first ?? "") + "s", days: fixed(a.0, a.1, b.0, b.1))
        }
        return all
    }

    /// Everything that isn't over yet, until the end of next year.
    func events(_ now: Date) -> [WorldFeed.Event] {
        let year = c.component(.year, from: now)
        var all: [WorldFeed.Event] = []
        for r in rules {
            for y in (year - 1)...(year + 1) {
                for d in r.days(y) where d.to > now {
                    all.append(WorldFeed.Event(id: "\(r.name) \(y) \(all.count)", kind: r.kind, name: r.name, from: d.from, to: d.to, lat: r.lat, lon: r.lon, size: r.size, article: r.article, lit: r.lit))
                }
            }
        }
        return all + eclipses.filter { $0.to > now }
    }

    /// Solar eclipses that are total or a ring somewhere, with their paths from NASA, until 2039.
    var eclipses: [WorldFeed.Event] {
        let text = Data(base64Encoded: WorldPlaces.eclipseData).flatMap { try? ($0 as NSData).decompressed(using: .zlib) as Data }.map { String(decoding: $0, as: UTF8.self) } ?? ""
        return text.split(separator: ";").compactMap { row in
            let two = row.split(separator: ":"), head = two.first?.split(separator: ",").map(String.init) ?? []
            let date = head.first?.split(separator: "-").compactMap { Int($0) } ?? []
            guard two.count == 2, head.count == 4, date.count == 3, let lon = Double(head[2]), let lat = Double(head[3]) else { return nil }
            var ring: [Atlas.Spot] = two[1].split(separator: " ").compactMap { p in
                let n = p.split(separator: ",").compactMap { Double($0) }
                return n.count == 2 ? Atlas.Spot(lon: n[0], lat: n[1]) : nil
            }
            guard ring.count > 3 else { return nil }
            // Across the date line it goes on past 180.
            for i in 1..<ring.count { while ring[i].lon - ring[i - 1].lon > 180 { ring[i].lon -= 360 }; while ring[i].lon - ring[i - 1].lon < -180 { ring[i].lon += 360 } }
            ring.append(ring[0])
            let from = day(date[0], date[1], date[2]), total = head[1] == "T"
            return WorldFeed.Event(id: "eclipse " + head[0], kind: .sky, name: total ? "Total solar eclipse" : "Ring of fire: annular solar eclipse", from: from, to: plus(from, 1), lat: lat, lon: lon, size: total ? 3 : 2,
                                   article: "Solar eclipse of \(Self.months[date[1] - 1]) \(date[2]), \(date[0])", shape: DisasterFeed.Shape(areas: [.init(rings: [Atlas.Line(ring)], label: "")]))
        }
    }
    private static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
}
