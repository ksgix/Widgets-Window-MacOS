#if DEBUG
// Answers in the form each service of version 2.1 describes, and proof that a widget wakes only what it shows.
import CryptoKit
import SwiftUI

@MainActor
enum ReaderChecks {
    /// World events: the list, each source's form, and what's chosen from them.
    private static func world(_ ok: (String, Bool) -> Void) {
        func json(_ s: String) -> JSON { JSON(try? JSONSerialization.jsonObject(with: Data(s.utf8))) }
        func day(_ s: String) -> Date { Dates.read(s)! }
        let now = day("2026-12-26").addingTimeInterval(12 * 3600), all = Set(WorldFeed.Kind.allCases)

        // Days that are worked out, against the real ones
        let cal = WorldCalendar(), rules = Dictionary(cal.rules.map { ($0.name, $0) }) { a, _ in a }
        let real: [(String, String)] = [
            ("Burning Man", "2022 0828-0905;2023 0827-0904;2024 0825-0902;2025 0824-0901;2026 0830-0907;2027 0829-0906"),
            ("Oktoberfest", "2022 0917-1003;2023 0916-1003;2024 0921-1006;2025 0920-1005;2026 0919-1004;2027 0918-1003"),
            ("La Tomatina", "2022 0831;2023 0830;2024 0828;2025 0827;2026 0826"),
            ("Rio Carnival", "2023 0217-0222;2024 0209-0214;2025 0228-0305;2026 0213-0218"),
            ("Mardi Gras", "2022 0301;2023 0221;2024 0213;2025 0304;2026 0217;2027 0209"),
            ("Coachella", "2016 0415-0424;2017 0414-0423;2018 0413-0422;2019 0412-0421;2022 0415-0424;2023 0414-0423;2024 0412-0421;2025 0411-0420;2026 0410-0419;2027 0409-0418"),
            ("Tomorrowland", "2023 0721-0730;2024 0719-0728;2025 0718-0727;2026 0717-0726"),
            ("Roskilde Festival", "2022 0625-0702;2023 0624-0701;2024 0629-0706;2025 0628-0705;2026 0627-0704;2027 0626-0703"),
            ("Fuji Rock Festival", "2022 0729-0731;2023 0728-0730;2024 0726-0728;2025 0725-0727;2026 0724-0726"),
            ("Edinburgh Festival Fringe", "2022 0805-0829;2023 0804-0828;2024 0802-0826;2025 0801-0825;2026 0807-0831;2027 0806-0830"),
            ("Up Helly Aa", "2023 0131;2024 0130;2025 0128;2026 0127;2027 0126"),
            ("Albuquerque Balloon Fiesta", "2022 1001-1009;2023 1007-1015;2024 1005-1013;2025 1004-1012;2026 1003-1011"),
            ("Montreux Jazz Festival", "2022 0701-0716;2023 0630-0715;2024 0705-0720;2025 0704-0719;2026 0703-0718;2027 0702-0717"),
            ("Boston Marathon", "2022 0418;2023 0417;2024 0415;2025 0421;2026 0420"),
            ("Chicago Marathon", "2022 1009;2023 1008;2024 1013;2025 1012;2026 1011;2027 1010"),
            ("New York City Marathon", "2022 1106;2023 1105;2024 1103;2025 1102;2026 1101"),
            ("Tokyo Marathon", "2023 0305;2024 0303;2025 0302;2026 0301;2027 0307"),
            ("Kentucky Derby", "2022 0507;2023 0506;2024 0504;2025 0503;2026 0502"),
            ("Indianapolis 500", "2022 0529;2023 0528;2024 0526;2025 0525;2026 0524;2027 0530"),
            ("Super Bowl", "2022 0213;2023 0212;2024 0211;2025 0209;2026 0208;2027 0214"),
            ("Masters Tournament", "2022 0407-0410;2023 0406-0409;2024 0411-0414;2025 0410-0413;2026 0409-0412;2027 0408-0411"),
            ("Wimbledon", "2022 0627-0710;2023 0703-0716;2024 0701-0714;2025 0630-0713;2026 0629-0712;2027 0628-0711"),
            ("French Open", "2022 0522-0605;2023 0528-0611;2024 0526-0609;2025 0525-0608;2026 0524-0607;2027 0523-0606"),
            ("US Open", "2025 0824-0907;2026 0830-0913;2027 0829-0912"),
            ("Australian Open", "2024 0114-0128;2025 0112-0126;2026 0118-0201;2027 0117-0131"),
            ("World Economic Forum", "2023 0116-0120;2024 0115-0119;2025 0120-0124;2026 0119-0123;2027 0118-0122"),
            ("Munich Security Conference", "2022 0218-0220;2023 0217-0219;2024 0216-0218;2025 0214-0216;2026 0213-0215;2027 0212-0214"),
            ("UN General Assembly debate opens", "2021 0921;2022 0920;2023 0919;2024 0924;2025 0923;2026 0922"),
            ("San Diego Comic-Con", "2022 0721-0724;2023 0720-0723;2024 0725-0728;2025 0724-0727;2026 0723-0726;2027 0722-0725"),
            ("Diwali", "2015 1111;2016 1030;2017 1019;2018 1107;2019 1027;2020 1114;2021 1104;2022 1024;2023 1112;2024 1031;2025 1020;2026 1108;2027 1029"),
            ("Holi", "2015 0306;2016 0324;2017 0313;2018 0302;2019 0321;2020 0310;2021 0329;2022 0318;2023 0308;2024 0325;2025 0314;2026 0304;2027 0322"),
            ("Easter", "2024 0331;2025 0420;2026 0405;2027 0328"),
            ("Orthodox Easter", "2024 0505;2025 0420;2026 0412;2027 0502"),
            ("Passover", "2027 0422-0428"),
            ("Rosh Hashanah", "2027 1002-1003"),
            ("Yom Kippur", "2027 1011"),
            ("Lunar New Year", "2024 0210;2025 0129;2026 0217;2027 0206"),
            ("Ramadan", "2027 0208-0308"),
            ("Eid al-Fitr", "2027 0309-0311"),
            ("Eid al-Adha", "2027 0516-0519"),
        ]
        for (name, years) in real {
            var wrong: [String] = []
            for y in years.components(separatedBy: ";") {
                let p = y.components(separatedBy: " "), year = Int(p[0])!, two = p[1].components(separatedBy: "-").map { d in cal.day(year, Int(d.prefix(2))!, Int(d.suffix(2))!) }
                let made = rules[name]?.days(year) ?? [], end = Calendar.current.date(byAdding: .day, value: 1, to: two[two.count - 1])!
                if made.count != 1 || made[0].from != two[0] || made[0].to != end { wrong.append("\(y) is \(made.map { "\($0.from) to \($0.to)" })") }
            }
            ok("\(name) on the real days: \(wrong.joined(separator: ", "))", wrong.isEmpty)
        }
        // On and on: something of every rule in any year, and always in the right one
        for year in [2028, 2031, 2040, 2055] {
            for r in cal.rules { let d = r.days(year); ok("\(r.name) in \(year)", (1...2).contains(d.count) && d.allSatisfy { $0.to > $0.from && Calendar.current.component(.year, from: $0.from) == year }) }
        }
        let list = cal.events(now), later = cal.events(day("2034-06-01"))
        ok("it goes on after 2027", later.count > 80 && later.contains { $0.name == "Burning Man" && $0.from == day("2034-08-27") } && later.contains { $0.name == "Easter" && $0.from == day("2035-03-25") })
        ok("what's over is gone", list.allSatisfy { $0.to > now } && later.allSatisfy { $0.to > day("2034-06-01") } && Set(list.map(\.id)).count == list.count)
        let dark = cal.eclipses
        ok("eclipses have their paths", dark.count == 20 && dark.allSatisfy { ($0.shape?.areas.first?.rings.first?.spots.count ?? 0) > 5 } && dark.contains { $0.article == "Solar eclipse of August 2, 2027" && $0.from == day("2027-08-02") })

        // Wars
        let flags = "{{flag|Myanmar}}<br>{{flag|India}}"
        let wiki = "==List==\n===Major wars (10,000)===\n{|\n|-\n! Start\n|-\n| 1948\n|{{Tree list}}\n* [[Myanmar conflict|Myanmar civil war]] ([[Myanmar civil war (2021–present)|since 2021]])<ref name=\"a\">x</ref>\n** [[Rohingya conflict]]\n| \(flags)\n|}\n===Minor wars (1,000)===\n{|\n|-\n| 2002\n|\n* [[War in the Sahel|War in the Sahel]]\n** [[Mali War|Insurgency in Mali]]\n| {{flag|Algeria}}<br>{{flag|Mali}}\n|}\n===Conflicts (100)===\n|-\n| 1999\n* [[Small]]\n| {{flag|Chad}}"
        let wars = WorldFeed.wars(wiki)
        ok("wars", wars.map(\.name) == ["Myanmar civil war", "War in the Sahel"] && wars.map(\.size) == [3, 2])
        ok("a war is where its name says", wars.map(\.lit) == [["MM"], ["ML"]] && wars.first?.when(now) == "since 1948")
        let east = WorldFeed.wars("===Major wars===\n|-\n| 2014\n|\n* [[Russo-Ukrainian war]] ([[x|since 2022]])\n** [[Attacks in Russia]]\n| {{flag|Ukraine}}<br>{{flag|Russia}}\n===Minor wars===\n|}")
        ok("the war in Ukraine is in Ukraine", east.map(\.lit) == [["UA"]])
        ok("no list, no wars", WorldFeed.wars("").isEmpty && WorldFeed.wars("===Major wars").isEmpty)

        // Elections
        let votes = WorldFeed.elections("==January==\n* 16 January: [[Elections in Nigeria|Nigeria]], [[2027 Nigerian general election|President, Senate]]<ref>1</ref>\n==October==\n* 25 October:\n** [[Elections in Serbia|Serbia]], [[2026 Serbian parliamentary election|Parliament]]\n* [[List of elections in 2026]]", year: 2027)
        ok("elections", votes.map(\.name) == ["Nigerian general election", "Serbian parliamentary election"] && votes.map(\.lit) == [["NG"], ["RS"]] && votes.first?.from == day("2027-01-16") && votes.last?.from == day("2027-10-25"))

        // Holidays
        func holiday(_ n: String, _ c: String, _ d: String, _ type: String = "Public") -> String { "{\"date\":\"\(d)\",\"name\":\"\(n)\",\"countryCode\":\"\(c)\",\"global\":true,\"types\":[\"\(type)\"]}" }
        let off = WorldFeed.holidays(json("[" + [holiday("New Year's Day", "PT", "2027-01-01"), holiday("New Year's Day", "BR", "2027-01-01"), holiday("New Year's Day", "JP", "2027-01-02"), holiday("New Year's Day", "FR", "2027-01-01"), holiday("St. Stephen's Day", "PL", "2026-12-26"), holiday("Boxing Day", "GB", "2026-12-28"), holiday("Bank day", "DE", "2026-12-31", "Bank")].joined(separator: ",") + "]"), home: "PT")
        let ny = off.first { $0.name == "New Year's Day" }
        ok("one holiday, many countries", off.count == 1 && ny.map { Set($0.lit) } == ["PT", "BR", "JP", "FR"] && ny?.detail == "in 4 countries" && ny?.from == day("2027-01-01"))
        ok("a holiday stands where you are", ny?.lat == WorldPlaces.all["PT"]?.lat)

        // The rest
        let row = json(#"[{"e":{"value":"http://www.wikidata.org/entity/Q1"},"eLabel":{"value":"2027 European Figure Skating Championships"},"s":{"value":"2027-01-18T00:00:00Z"},"f":{"value":"2027-01-24T00:00:00Z"},"coord":{"value":"Point(6.6 46.5)"},"n":{"value":"9"},"sport":{"value":"x"},"kindLabel":{"value":"figure skating competition"},"article":{"value":"https://en.wikipedia.org/wiki/2027_European_Figure"}},{"e":{"value":"Q2"},"eLabel":{"value":"Q2"},"s":{"value":"2027-01-18T00:00:00Z"},"f":{"value":"2027-01-24T00:00:00Z"},"coord":{"value":"Point(6.6 46.5)"}}]"#).list
        let skating = WorldFeed.dated(row, now)
        ok("championships", skating.count == 1 && skating[0].kind == .competitions && skating[0].lat == 46.5 && skating[0].from == day("2027-01-18") && skating[0].to == day("2027-01-25") && skating[0].article == "2027 European Figure" && skating[0].size == 2)
        ok("what Wikidata calls it", WorldFeed.kind("film award ceremony edition", sport: false) == .awards && WorldFeed.kind("United Nations Climate Change Conference", sport: false) == .summits && WorldFeed.kind("specialized exhibition", sport: false) == .fairs && WorldFeed.kind("Summer Olympic Games edition", sport: true) == .competitions)
        ok("what doesn't belong", WorldFeed.kind("television series", sport: false) == nil && WorldFeed.kind("general election", sport: false) == nil && WorldFeed.kind("sports season", sport: true) == .competitions && WorldFeed.kind("sports season", sport: false) == nil && WorldFeed.kind("legislative term", sport: false) == nil && WorldFeed.kind("", sport: false) == nil)
        ok("the first day of a fair", WorldFeed.firstDay("| next_event = {{Start date and age|df=y|2027|8|23}}") == day("2027-08-23") && WorldFeed.firstDay("| next_event = June 1 to 4, 2027") == day("2027-06-01") && WorldFeed.firstDay("| next_event = 1 March – 4 March 2027") == day("2027-03-01") && WorldFeed.firstDay("| next_event = March 15–21, 2027") == day("2027-03-15"))
        ok("no day, no fair", WorldFeed.firstDay("| next_event = 2027") == nil && WorldFeed.firstDay("| next_event = TBA") == nil && WorldFeed.firstDay("| next_event = June 2027") == nil)
        let page = WorldFeed.fairs(json(#"{"query":{"redirects":[],"pages":[{"title":"Consumer Electronics Show","revisions":[{"slots":{"main":{"content":"{{Infobox\n| next_event = {{start date and age|p=y|2027|1|05}}\n}}"}}}]},{"title":"IFA Berlin","revisions":[{"slots":{"main":{"content":"| next_event = \n| participants = 2027"}}}]}]}}"#))
        ok("fairs", page.count == 1 && page[0].name == "CES" && page[0].from == day("2027-01-05") && page[0].when(now).hasPrefix("from around "))
        let race = WorldFeed.racing(json(#"{"MRData":{"RaceTable":{"Races":[{"raceName":"Monaco Grand Prix","date":"2027-06-06","Circuit":{"Location":{"lat":"43.73","long":"7.42"}}}]}}}"#))
        ok("Formula 1", race.count == 1 && race[0].from == day("2027-06-04") && race[0].to == day("2027-06-07"))
        ok("protests", WorldFeed.protests(row).count == 1 && WorldFeed.protests(row)[0].when(now) == "since " + WorldFeed.Event.day(day("2027-01-18")))
        let ill = WorldFeed.outbreaks(json(#"{"value":[{"Id":"1","Title":"Nipah virus infection-India","PublicationDate":"2026-12-19T11:09:43Z","ItemDefaultUrl":"/2026-DON634"},{"Id":"2","Title":"Ebola disease- Democratic Republic of the Congo","PublicationDate":"2026-12-18T11:09:43Z"},{"Id":"3","Title":"Yellow fever - WHO African Region","PublicationDate":"2026-12-18T11:09:43Z"},{"Id":"4","Title":"Mpox-Germany","PublicationDate":"2026-09-18T11:09:43Z"}]}"#), now: now)
        ok("outbreaks", ill.map(\.lit) == [["IN"], ["CD"]] && ill[0].name == "Nipah virus infection" && ill[0].link.hasSuffix("/2026-DON634"))
        let up = WorldFeed.launches(json(#"{"results":[{"id":"a","name":"Falcon 9 | Starlink Group 1","net":"2026-12-27T03:30:00Z","net_precision":{"abbrev":"MIN"},"pad":{"latitude":28.5,"longitude":-80.5}},{"id":"b","name":"Late | One","net":"2027-03-01T00:00:00Z","net_precision":{"abbrev":"M"},"pad":{"latitude":28.5,"longitude":-80.5}}]}"#))
        ok("launches", up.count == 1 && up[0].name == "Starlink Group 1" && up[0].detail == "Falcon 9" && up[0].size == 1)

        // Choosing
        let mixed = WorldFeed.together([.calendar: list, .wars: wars, .elections: votes, .spans: skating, .fairs: page, .holidays: off, .protests: WorldFeed.protests(row)])
        let on = WorldFeed.pick(mixed, soon: false, kinds: all, now: now), next = WorldFeed.pick(mixed, soon: true, kinds: all, now: now)
        ok("what's on now", on.contains { $0.kind == .wars } && !on.contains { $0.name == "CES" } && on.allSatisfy { $0.about.isEmpty })
        ok("what's next", next.count > 8 && next.contains { $0.name == "CES" } && next.contains { $0.name == "World Economic Forum" } && !next.contains { $0.kind == .wars } && !next.contains { $0.name == "Burning Man" })
        ok("something of every kind first", Set(next.prefix(6).map(\.kind)).count == 6 && next.count <= 40)
        ok("a kind that's off is off", WorldFeed.pick(mixed, soon: true, kinds: [.fairs], now: now).allSatisfy { $0.kind == .fairs } && WorldFeed.pick(mixed, soon: false, kinds: [], now: now).isEmpty)
        let forum = list.first { $0.name == "World Economic Forum" }
        ok("a countdown", forum?.when(now) == "in 23 days" && forum?.when(day("2027-01-17")) == "tomorrow" && forum?.when(day("2027-01-22")) == "last day" && forum?.when(day("2027-01-19")) == "until " + WorldFeed.Event.day(day("2027-01-22")))

        // Countries and the new year
        ok("every dot has a country and a clock", WorldPlaces.countries.count == WorldMap.dots.count && WorldPlaces.zones.count == WorldMap.dots.count && !WorldPlaces.countries.contains("") && !WorldPlaces.zones.contains { $0 == nil })
        ok("country names", WorldPlaces.code("Democratic Republic of the Congo") == "CD" && WorldPlaces.code("Turkey") == "TR" && WorldPlaces.code("Portugal") == "PT" && WorldPlaces.code("Atlantis") == nil && WorldPlaces.all.count > 200)
        func at(_ s: String) -> (year: Int, dots: [Int], city: String)? { WorldPlaces.newYear(Dates.read(s)!) }
        let tokyo = at("2026-12-31T15:00:00Z"), york = at("2027-01-01T05:00:00Z")
        ok("midnight goes around the world", tokyo?.city == "Tokyo" && tokyo?.year == 2027 && york?.city == "New York" && (tokyo?.dots.count ?? 0) > 50 && (york?.dots.count ?? 0) > 1000 && (york?.dots.count ?? 0) < WorldMap.dots.count)
        ok("on other days it rests", at("2026-12-26T12:00:00Z") == nil && at("2026-12-31T09:00:00Z") == nil && at("2027-01-01T12:30:00Z") == nil)
        for k in WorldFeed.Kind.allCases { ok("\(k) has a symbol", NSImage(systemSymbolName: k.symbol, accessibilityDescription: nil) != nil) }
        for g in WorldFeed.Group.allCases { ok("\(g) has a symbol", NSImage(systemSymbolName: g.symbol, accessibilityDescription: nil) != nil) }
    }

    /// Fires, storms and the rest, in the form each source has.
    private static func disasters(_ ok: (String, Bool) -> Void) {
        func json(_ s: String) -> JSON { JSON(try? JSONSerialization.jsonObject(with: Data(s.utf8))) }
        let now = Date()
        func item(_ kind: String, _ id: Int, _ lat: Double, _ lon: Double, _ level: String, _ size: String, _ more: String = "", now: Bool = true) -> String {
            "<item><title>t</title><link>http://www.gdacs.org/report.aspx?eventid=\(id)</link><gdacs:iscurrent>\(now)</gdacs:iscurrent><gdacs:datemodified>Tue, 22 Dec 2026 20:50:01 GMT</gdacs:datemodified><geo:Point><geo:lat>\(lat)</geo:lat><geo:long>\(lon)</geo:long></geo:Point><gdacs:eventtype>\(kind)</gdacs:eventtype><gdacs:alertlevel>\(level)</gdacs:alertlevel><gdacs:eventid>\(id)</gdacs:eventid><gdacs:severity unit=\"x\" value=\"\(size)\">Tropical Storm (maximum wind speed of 130 km/h)</gdacs:severity>\(more)</item>"
        }
        let items: [String] = [
            item("TC", 1, -11.6, -148, "Green", "129.6", "<gdacs:eventname>ZITA-26</gdacs:eventname>"),
            item("FL", 2, -4.4, 15.2, "Orange", "0", "<gdacs:population unit=\"Population Affected\" value=\"21\">21 deaths</gdacs:population><gdacs:country>Congo</gdacs:country>"),
            item("WF", 3, 9.5, 32.6, "Green", "7744", "<gdacs:country>South Sudan</gdacs:country>"),
            item("WF", 4, 9.9, 32.9, "Green", "119738"),
            item("WF", 5, 1, 1, "Red", "9000", now: false),
            item("DR", 6, 1, 1, "Orange", "1"),
            item("EQ", 7, 1, 1, "Red", "7"),
        ]
        let rss = "<rss xmlns:gdacs=\"http://www.gdacs.org\" xmlns:geo=\"http://www.w3.org/2003/01/geo/wgs84_pos#\"><channel>" + items.joined() + "</channel></rss>"
        let gd = DisasterFeed.gdacs(Data(rss.utf8)), zita = gd.first { $0.kind == .storms }, flood = gd.first { $0.kind == .floods }, burning = gd.filter { $0.kind == .fires }
        ok("gdacs storm", zita?.title == "Tropical storm Zita" && zita?.detail == "130 km/h winds" && zita?.level == 1)
        ok("gdacs place, page and time", zita?.lon == -148.0 && zita?.link.hasPrefix("https://www.gdacs.org/") == true && zita?.date == Dates.read("2026-12-22T20:50:01Z"))
        ok("gdacs flood", flood?.title == "Flood, Congo" && flood?.detail == "21 deaths" && flood?.level == 2)
        ok("fires side by side are one, the larger", gd.count == 3 && burning.map(\.id) == ["WF4"] && burning[0].detail.hasPrefix("1") && burning[0].detail.hasSuffix("km² burned"))
        var many: [DisasterFeed.Event] = []
        for i in 0..<60 {
            let lat = Double(i / 12) * 10, lon = Double(i % 12) * 10
            many.append(DisasterFeed.Event(id: "\(i)", kind: .fires, title: "", detail: "", date: now, lat: lat, lon: lon, level: i == 59 ? 3 : 1, force: Double(i) / 100))
        }
        ok("the worst fifteen fires", DisasterFeed.spread(many).count == 15 && DisasterFeed.spread(many).first?.id == "59")
        let vo = DisasterFeed.volcanoes(json(#"{"events":[{"id":"EONET_1","title":"Yasur Volcano, Vanuatu","sources":[{"id":"SIVolcano","url":"https://volcano.si.edu/volcano.cfm?vn=257100"}],"geometry":[{"date":"2026-11-30T00:00:00Z","type":"Point","coordinates":[169.447,-19.532]}]},{"id":"x","geometry":[]}]}"#))
        ok("volcanoes", vo.count == 1 && vo[0].lat == -19.532 && vo[0].lon == 169.447 && vo[0].link.contains("257100"))
        let tw = DisasterFeed.tornadoes(json(#"{"features":[{"geometry":{"type":"Polygon","coordinates":[[[-98,35],[-97,35],[-97,36],[-98,36]]]},"properties":{"id":"a","areaDesc":"Cleveland, OK; McClain, OK","sent":"2026-12-22T15:00:00-06:00"}},{"geometry":null,"properties":{"id":"b"}}]}"#))
        ok("tornadoes", tw.count == 1 && tw[0].lat == 35.5 && tw[0].lon == -97.5 && tw[0].title == "Tornado warning, Cleveland, OK" && tw[0].level == 3)
        let eq = DisasterFeed.quakes(json(#"{"features":[{"id":"q","properties":{"mag":7.1,"place":"Kuril Islands","time":1766062485000,"url":"u"},"geometry":{"coordinates":[147.6,44.0,10]}},{"id":"r","properties":{"mag":4.6,"time":1766062485000},"geometry":{"coordinates":[1,1,1]}}]}"#))
        ok("strong earthquakes", eq.count == 1 && eq[0].level == 3 && eq[0].detail == "magnitude 7.1")
        func bulletin(_ sort: String) -> String { "<feed><id>f</id><title>TSUNAMI MESSAGE NUMBER 1</title><updated>2026-12-22T10:00:00Z</updated><entry><title>NEAR GUGUAN</title><geo:lat>17.34</geo:lat>\n<geo:long>146.1</geo:long><strong>Category:</strong> \(sort)<br/><strong>Affected Region: </strong>NEAR GUGUAN<br/></entry></feed>" }
        let noon = Dates.read("2026-12-22T12:00:00Z")!, alert = DisasterFeed.tsunami(bulletin("Warning"), now: noon)
        ok("a tsunami warning", alert?.level == 3 && alert?.title == "Tsunami warning, Near Guguan" && alert?.lat == 17.34 && alert?.lon == 146.1)
        ok("no tsunami, no alert", DisasterFeed.tsunami(bulletin("Information"), now: noon) == nil && DisasterFeed.tsunami(bulletin("Warning"), now: noon.addingTimeInterval(2 * 86400)) == nil && DisasterFeed.tsunami("", now: noon) == nil)
        let both = DisasterFeed.together([.gdacs: gd, .volcanoes: vo, .tornadoes: tw])
        let crowd = (0..<20).map { i in DisasterFeed.Event(id: "v\(i)", kind: .volcanoes, title: "", detail: "", date: now, lat: 0, lon: Double(i)) }
        ok("volcanoes aren't piled up", DisasterFeed.together([.volcanoes: crowd]).count < 6)
        ok("the most serious first", both.first?.kind == .tornadoes && both.count == 5 && both.last?.kind == .fires)
        let trip = DisasterFeed.tour(DisasterFeed.together([.gdacs: many + gd, .volcanoes: vo, .tornadoes: tw])).map(\.kind)
        ok("the ring visits the serious ones, then every kind", trip.count == 8 && trip.first == .tornadoes && Set(trip) == [.tornadoes, .floods, .fires, .storms, .volcanoes])
        // Droughts and the sun
        var dry = "<rss xmlns:gdacs=\"http://www.gdacs.org\" xmlns:geo=\"http://www.w3.org/2003/01/geo/wgs84_pos#\"><channel>"
        for day in ["Mon, 21 Dec 2026", "Fri, 21 Aug 2026"] {
            let more = "<gdacs:eventname>Central America-2026</gdacs:eventname><gdacs:episodeid>18</gdacs:episodeid><gdacs:todate>\(day) 00:00:00 GMT</gdacs:todate>"
            dry += item("DR", 80, 17.2, -93.7, "Orange", "433400", more, now: false)
        }
        dry += "</channel></rss>"
        let dr = DisasterFeed.gdacs(Data(dry.utf8), now: Dates.read("2026-12-23T00:00:00Z")!)
        ok("a drought from its last ten days", dr.count == 1 && dr[0].title == "Drought, Central America" && dr[0].detail.hasSuffix("km² affected") && dr[0].shape.contains("eventtype=DR"))
        ok("a drought isn't news", DisasterFeed.together([.gdacs: dr + gd]).last?.kind == .droughts && dr.first?.urgent == false)
        func sun(_ g: String, _ r: String, _ next: String) -> DisasterFeed.Event? {
            DisasterFeed.solar(json("{\"0\":{\"G\":{\"Scale\":\"\(g)\"},\"R\":{\"Scale\":\"\(r)\"},\"S\":{\"Scale\":\"0\"}},\"1\":{\"G\":{\"Scale\":\"0\"}},\"2\":{\"DateStamp\":\"2026-12-24\",\"G\":{\"Scale\":\"\(next)\"},\"R\":{\"Scale\":null}}}"))
        }
        ok("a quiet sun says nothing", sun("0", "0", "0") == nil && DisasterFeed.solar(json("[]")) == nil)
        ok("a solar storm", sun("4", "1", "0")?.title == "Solar storm, severe" && sun("4", "1", "0")?.level == 3 && sun("1", "3", "0")?.title == "Solar flare, strong")
        ok("a storm that's expected", sun("0", "0", "1")?.title.hasPrefix("Solar storm likely ") == true && sun("0", "0", "1")?.level == 1)
        // Up close
        let coasts = Atlas.coasts.reduce(0) { $0 + $1.spots.count }, tile = CGSize(width: 600, height: 300)
        let onEarth = Atlas.coasts.allSatisfy { l in l.west >= -180 && l.east <= 180 && l.south >= -90 && l.north <= 90 }
        ok("coasts and borders unpack", Atlas.coasts.count == 1353 && coasts == 35406 && Atlas.borders.count == 391 && onEarth)
        ok("rubbish isn't a map", Atlas.unpack("hello").isEmpty && Atlas.unpack("").isEmpty)
        let lisbon = Atlas.Place(lon: -9.14, lat: 38.72, span: 10), there = Atlas.Camera(lisbon, part: 1, in: tile), seen = there.at(Atlas.Spot(lon: -9.14, lat: 38.72), in: tile), edge = there.at(Atlas.Spot(lon: -4.14, lat: 38.72), in: tile)
        ok("the camera arrives", abs(seen.x - 300) < 0.01 && abs(seen.y - 138) < 0.01 && abs(edge.x - 600) < 0.01)
        ok("it starts with the whole world", Atlas.Camera(lisbon, part: 0, in: tile) == Atlas.Camera() && Atlas.Camera().at(CGPoint(x: 5, y: 7)) == CGPoint(x: 5, y: 7))
        let coast = Atlas.path(Atlas.coasts, closed: true, there, in: tile).boundingRect
        ok("only what's in view is drawn", !coast.isEmpty && coast.minX >= -91 && coast.maxX <= 691 && coast.minY >= -76 && coast.maxY <= 376)
        ok("the open sea is empty", Atlas.path(Atlas.coasts, closed: true, Atlas.Camera(Atlas.Place(lon: -130, lat: -35, span: 8), part: 1, in: tile), in: tile).isEmpty)
        let fiji = Atlas.path(Atlas.coasts, closed: true, Atlas.Camera(Atlas.Place(lon: 179.9, lat: -17.5, span: 12), part: 1, in: tile), in: tile).boundingRect
        ok("land on both sides of the date line", fiji.minX < 300 && fiji.maxX > 300)
        let sh = DisasterFeed.shape(json(#"{"features":[{"geometry":{"type":"Polygon","coordinates":[[[178,-10],[-178,-10],[-178,-14],[178,-10]]]},"properties":{"Class":"Poly_Red","polygonlabel":"120 km/h"}},{"geometry":{"type":"Polygon","coordinates":[[[170,-10],[175,-10],[175,-14],[170,-10]]]},"properties":{"Class":"Poly_Green","polygonlabel":"60 km/h"}},{"geometry":{"type":"Polygon","coordinates":[[[1,1],[2,2],[3,1],[1,1]]]},"properties":{"Class":"Poly_Green","key":"1222"}},{"geometry":{"type":"Polygon","coordinates":[[[1,1],[2,2],[3,1],[1,1]]]},"properties":{"Class":"Poly_Global"}},{"geometry":{"type":"Polygon","coordinates":[[[1,1],[2,2],[3,1],[1,1]]]},"properties":{"Class":"Poly_Cones"}},{"geometry":{"type":"LineString","coordinates":[[1,1],[2,2]]},"properties":{"Class":"Line_Line_0","forecast":true}},{"geometry":{"type":"LineString","coordinates":[[0,0],[1,1]]},"properties":{"Class":"Line_Line_1","forecast":false}}]}"#))
        ok("a storm's winds and track", sh.areas.map(\.wind) == [1, 3] && sh.areas.last?.label == "120 km/h" && sh.track.count == 1 && sh.ahead.count == 1)
        ok("a storm over the date line stays whole", sh.areas.last?.rings.first?.west == 178 && sh.areas.last?.rings.first?.east == 182)
        ok("no shape, no trouble", DisasterFeed.shape(json("[]")).isEmpty && DisasterFeed.Shape().place(near: 0, tall: 0.5) == nil)
        let high = DisasterFeed.Shape(track: [Atlas.Line([Atlas.Spot(lon: 178, lat: -10), Atlas.Spot(lon: 182, lat: 10)])]).place(near: -179, tall: 0.5)
        ok("the camera fits all of it, also when it's higher than wide", high?.lat == 0.0 && high?.lon == -180.0 && high?.span == 40.0)
        ok("a tornado warning has its outline", tw.first?.known?.areas.first?.rings.first?.spots.count == 4)
        for k in DisasterFeed.Kind.allCases { ok("\(k) has a symbol", NSImage(systemSymbolName: k.symbol, accessibilityDescription: nil) != nil) }
    }

    static func run(_ ok: (String, Bool) -> Void) {
        func json(_ s: String) -> JSON { JSON(try? JSONSerialization.jsonObject(with: Data(s.utf8))) }
        let c = Calendar.current, now = Date(), today = c.startOfDay(for: now), name = Dates.day(today), iso = ISO8601DateFormatter()

        // Tasks
        let th = TaskFeed.things("a1\t2026-12-9\tBuy milk\nb2\t\tCall\tAna\nbroken\n")
        ok("things", th.count == 2 && th[0].due == Dates.read("2026-12-09") && th[1].title == "Call Ana" && th[1].due == nil)
        let of = TaskFeed.omnifocus(#"[{"id":"x","name":"Plan","due":1765843200,"flagged":true},{"id":"y","name":"Rest","due":null,"flagged":false}]"#)
        ok("omnifocus", of.count == 2 && of[0].priority == 5 && of[0].due != nil && of[1].due == nil)
        let ji = TaskFeed.jira(json(#"{"issues":[{"id":"1","key":"HA-7","fields":{"summary":"Fix","duedate":"2026-12-18","priority":{"name":"High"}}}]}"#), "https://x.atlassian.net")
        ok("jira", ji.first?.title == "HA-7 Fix" && ji.first?.priority == 5 && ji.first?.link == "https://x.atlassian.net/browse/HA-7")
        let gl = TaskFeed.gitlab(json(#"[{"id":5,"title":"MR","web_url":"u"}]"#), json(#"[{"id":5,"title":"Bug","due_date":"2026-12-20"}]"#))
        ok("gitlab tasks", gl.map(\.id) == ["pull5", "issue5"] && gl[1].due != nil)
        let nc = TaskFeed.NotionColumns(json(#"{"id":"db","properties":{"Name":{"type":"title"},"Due":{"type":"date"},"Priority":{"type":"select"},"State":{"type":"status","status":{"options":[{"id":"1","name":"To do"},{"id":"2","name":"Done"}],"groups":[{"option_ids":["1"]},{"option_ids":["2"]}]}}}}"#))
        ok("notion columns", nc?.title == "Name" && nc?.date == "Due" && nc?.done == "State" && nc?.finished == ["Done"])
        if let nc {
            let no = TaskFeed.notion(json(#"{"results":[{"id":"p","url":"u","properties":{"Name":{"title":[{"plain_text":"Write "},{"plain_text":"it"}]},"Due":{"date":{"start":"2026-12-18"}},"Priority":{"select":{"name":"High"}}}}]}"#), nc)
            ok("notion", no.first?.title == "Write it" && no.first?.priority == 5 && no.first?.allDay == true)
        }
        ok("notion address", TaskFeed.notionID("https://www.notion.so/me/Tasks-0123456789abcdef0123456789abcdef?v=1") == "0123456789abcdef0123456789abcdef" && TaskFeed.notionID("https://x.y") == nil)
        ok("a title can't become code", TaskFeed.quoted("a\"; evil(); \"").contains(#"\""#))

        disasters(ok)

        world(ok)

        // This Mac's apps
        let ma = MailFeed.read("3\n11\ttrue\t120\tAna\tm1\tHello\tthere\n12\tfalse\t60\tTeo\tm2\tHi\n", now: now)
        ok("mail", ma.unread == 3 && ma.letters.map(\.from) == ["Teo", "Ana"] && ma.letters[0].isNew && ma.letters[1].subject == "Hello there")
        let an = NotesFeed.apple("n1\t60\tSoup\tSoup two leeks\nn2\t5\tTrip\t\n", now: now)
        ok("notes", an.map(\.title) == ["Trip", "Soup"] && an[1].text == "two leeks")
        ok("notes from one minute keep their order", (0..<60).allSatisfy { NotesFeed.apple("a\t9\tOld\nb\t2\tNew\n", now: Date(timeIntervalSince1970: Double($0))).map(\.title) == ["New", "Old"] })
        ok("markdown", NotesFeed.preview("---\ntags: x\n---\n# Head\nSee [[Page|the page]] and [a link](http://x) **now**") == "Head See the page and a link now")
        ok("markdown to-dos", NotesFeed.todos("- [ ] One\n- [x] Two\n  * [ ] **Three**\n- [ ] ").map(\.text) == ["One", "Three"])

        // Kagi News
        let kg = json(#"{"timestamp":1797503324,"clusters":[{"cluster_number":1,"title":"Shell & peace","emoji":"🕊️","category":"Peace","unique_domains":52,"short_summary":"It fell [bbc.co.uk#1][a.com#2]. They said so [b.com#1].\n\nMore.","primary_image":{"url":"https://p/i.jpg"}},{"title":"No number","emoji":"","primary_image":null},{"cluster_number":3}]}"#)
        let issue = json(#"{"createdAt":"2026-12-17T12:00:11.178Z","dateSlug":"2026-12-17.1"}"#), ks = NewsFeed.stories(kg, "usa_|_texas", issue: issue)
        ok("kagi news", ks.count == 2 && ks[0].title == "Shell & peace" && ks[0].emoji == "🕊️" && ks[0].points == 52 && ks[0].picture == "https://p/i.jpg" && ks[0].about == "It fell. They said so.")
        ok("kagi news links", ks[0].link == "https://news.kagi.com/usa_%7C_texas/2026121711/story" && ks[1].link == "https://news.kagi.com/usa_%7C_texas" && ks[1].picture == nil && ks[1].emoji == nil)
        ok("kagi news links when it's another day's", NewsFeed.stories(kg, "world", issue: json(#"{"createdAt":"2026-12-18T12:00:11Z","dateSlug":"2026-12-18.1"}"#))[0].link == "https://news.kagi.com/world" && NewsFeed.stories(kg, "world", issue: JSON(nil))[0].link == "https://news.kagi.com/world" && NewsFeed.stories(JSON(nil), "x", issue: issue).isEmpty)
        let kt = [(name: "World", file: "world"), (name: "South Africa", file: "south_africa"), (name: "Africa", file: "africa"), (name: "USA | Texas", file: "usa_|_texas"), (name: "Linux & OSS", file: "linux_oss")]
        ok("kagi news topics", ["texas", "AFRICA", "linux", " world", "oss", "nowhere", ""].map { NewsFeed.topic($0, kt)?.file } == ["usa_|_texas", "africa", "linux_oss", "world", "linux_oss", nil, nil])
        let no = Catalog.spec("news")!.options
        func nk(_ o: [String: String]) -> String { NewsFeed.key(Options(o, no)) }
        ok("news keys", nk([:]) == NewsFeed.known[0].value && nk(["from": "own", "url": "a.b/c"]) == "a.b/c" && nk(["from": "kagi"]) == "kagi|World" && nk(["from": "kagi", "topic": "more", "topics": "a, b,c,d,e"]) == "kagi|a,b,c,d")
        func asked(_ o: [String: String]) -> [String] { no.filter { $0.asked(Options(o, no), among: no) }.map(\.id) }
        ok("topics are only asked for kagi news", asked(["topic": "more"]) == ["from"] && asked(["from": "kagi"]) == ["from", "topic"] && asked(["from": "kagi", "topic": "more"]) == ["from", "topic", "topics"])

        // Desk
        ok("sums", Sums.work("12,5 × 3") == 37.5 && Sums.work("(2+3)÷4") == 1.25 && Sums.work("2+") == nil && Sums.write(0.1 + 0.2) == "0.3" && Sums.work("1÷0") == nil)
        ok("water starts again each day", WaterTile.glasses("2026-12-16 4", today: "2026-12-16") == 4 && WaterTile.glasses("2026-12-15 4", today: "2026-12-16") == 0)
        let rings = Rings(hits: [.init(time: 10, x: 120, size: 13)])
        func high(_ x: CGFloat, _ t: Double) -> CGFloat { rings.at(t, width: 200, most: 17).height(x) }
        let across = stride(from: CGFloat(0), through: 200, by: 4)
        ok("water is calm before a drop and long after", across.allSatisfy { high($0, 9.9) == 0 && high($0, 10.01 + Rings.lasts) == 0 && abs(high($0, 9.98 + Rings.lasts)) < 0.1 })
        ok("a drop makes waves that run outwards", across.contains { abs(high($0, 10.1)) > 4 } && abs(high(30, 10.1)) < 0.5 && across.filter { $0 < 60 }.contains { abs(high($0, 10.8)) > 1.5 })
        ok("waves stay in the tank", stride(from: 10.0, to: 13.2, by: 0.04).allSatisfy { t in across.allSatisfy { abs(high($0, t)) <= 17 } })
        let tg = TogglFeed(key: "", sample: false)
        tg.read(json("[{\"start\":\"\(iso.string(from: today.addingTimeInterval(1)))\",\"duration\":600,\"project_name\":\"P\"},{\"start\":\"\(iso.string(from: now))\",\"duration\":-1,\"description\":\"Now\",\"project_name\":\"P\"}]"))
        ok("toggl", tg.week.last == 600 && tg.running?.what == "Now" && tg.projects.first?.seconds == 600)
        ok("anki", AnkiFeed.read(json(#"{"1":{"name":"A","new_count":1,"learn_count":2,"review_count":3},"2":{"name":"B","new_count":0,"learn_count":0,"review_count":0}}"#)).map(\.left) == [6])
        ok("quotes", QuoteFeed.zen(json(#"[{"q":"Hi ","a":"Ana"},{"q":"Too many requests","a":"zenquotes.io"}]"#)) == [.init(text: "Hi", by: "Ana")] && QuoteFeed.readwise(json(#"{"highlights":[{"text":"T","author":"A","title":"B"}]}"#)).first?.from == "B")

        // Books, films and shows
        ok("open library", BookFeed.read(json(#"{"reading_log_entries":[{"work":{"key":"/works/1","title":"T","author_names":["A"],"cover_id":12}}]}"#)).first?.cover == "https://covers.openlibrary.org/b/id/12-M.jpg")
        let fi = FilmFeed.read(Data(#"<rss><channel><title>x</title><item><title>A list</title><guid>l</guid></item><item><guid>g</guid><letterboxd:filmTitle>Salt</letterboxd:filmTitle><letterboxd:memberRating>4.5</letterboxd:memberRating><letterboxd:memberLike>Yes</letterboxd:memberLike><letterboxd:watchedDate>2026-12-01</letterboxd:watchedDate><description><![CDATA[<img src="https://a.b/p.jpg"/>]]></description></item></channel></rss>"#.utf8))
        ok("letterboxd", fi.count == 1 && fi[0].stars == 4.5 && fi[0].liked && fi[0].poster == "https://a.b/p.jpg")
        let px = WatchingFeed.plex(json(#"{"MediaContainer":{"Metadata":[{"ratingKey":"1","title":"Low water","grandparentTitle":"Ferry","parentIndex":2,"index":4,"duration":3600000,"viewOffset":1800000,"thumb":"/t"}]}}"#), "http://a", "T")
        ok("plex", px.first?.episode == "S2 E4, Low water" && px.first?.part == 0.5 && px.first?.left == 30 && px.first?.poster == "http://a/t?X-Plex-Token=T")
        ok("jellyfin", WatchingFeed.jellyfin(json(#"{"Items":[{"Id":"1","Name":"Salt","RunTimeTicks":36000000000,"UserData":{"PlayedPercentage":25}}]}"#), "http://a").first.map { $0.left == 45 && $0.episode.isEmpty } == true)
        ok("tvmaze", EpisodeFeed.read(json(#"{"id":1,"name":"N","status":"Running","_embedded":{"nextepisode":{"season":1,"number":8,"name":"Storm","airstamp":"2026-12-20T20:00:00+00:00"}}}"#)).map { $0.episode == "S1 E8, Storm" && $0.next != nil && !$0.ended } == true)
        ok("podcasts", PodcastFeed.read(json(#"{"results":[{"kind":"podcast"},{"kind":"podcast-episode","trackId":1,"trackName":"T","collectionName":"C","releaseDate":"2026-12-15T05:00:00Z","trackTimeMillis":1800000}]}"#)).map(\.minutes) == [30])

        // Social
        let yt = VideoFeed.read(Data(#"<feed xmlns:yt="y" xmlns:media="m"><title>Ch</title><entry><id>yt:video:abcdefghijk</id><yt:videoId>abcdefghijk</yt:videoId><title>One &amp; two</title><link rel="alternate" href="https://www.youtube.com/shorts/abcdefghijk"/><author><name>Ch</name></author><published>2026-12-15T10:00:00+00:00</published></entry></feed>"#.utf8))
        ok("youtube", yt.first?.title == "One & two" && yt.first?.channel == "Ch" && yt.first?.short == true)
        let tw = TwitchFeed(key: "", sample: false)
        tw.read(json("{\"data\":[{\"user_login\":\"b\",\"user_name\":\"B\",\"title\":\"T\",\"game_name\":\"G\",\"viewer_count\":7,\"started_at\":\"\(iso.string(from: today))\"}]}"), names: ["a", "b"])
        ok("twitch", tw.people.first?.name == "B" && tw.people.first?.viewers == 7 && tw.people.first?.since != nil)
        let mt = BlueskyFeed(key: "mastodon|@a@b.c", sample: false)
        mt.read(json(#"{"id":"1","username":"a","display_name":"","followers_count":9,"statuses_count":3,"url":"https://b.c/@a"}"#), server: "b.c")
        ok("mastodon", mt.name == "a@b.c" && mt.followers == 9 && mt.page == "https://b.c/@a")
        ok("lemmy", LemmyFeed.read(json(#"{"posts":[{"post":{"id":1,"name":"T","url":"https://www.a.b/x","ap_id":"https://l/1"},"counts":{"score":5,"comments":2}},{"post":{"id":2,"name":"N","nsfw":true}}]}"#)).map(\.source) == ["a.b"])
        let di = DiscordFeed(key: "", sample: false)
        di.read(json(#"{"name":"S","presence_count":4,"members":[{"id":"0","username":"a","status":"idle"},{"id":"1","username":"b","status":"online","channel_id":"9","game":{"name":"G"}}]}"#))
        ok("discord", di.online == 4 && di.members.map(\.name) == ["b", "a"] && di.members[0].voice && di.members[0].game == "G")
        let so = StackFeed(key: "", sample: false)
        so.read(json(#"{"items":[{"display_name":"A &amp; B","reputation":10,"reputation_change_week":-2,"badge_counts":{"gold":1,"silver":2,"bronze":3}}]}"#))
        ok("stack overflow", so.name == "A & B" && so.points == 10 && so.week == -2 && so.badges.bronze == 3)

        trading(ok, json)
        work(ok, json)
        travel(ok, json, now)

        // Withings
        let a = today.addingTimeInterval(-3600).timeIntervalSince1970, b = today.addingTimeInterval(6 * 3600).timeIntervalSince1970
        let wi = Health.withings(sleep: json("{\"series\":[{\"startdate\":\(Int(a)),\"enddate\":\(Int(b)),\"data\":{\"total_sleep_time\":21600,\"sleep_score\":80}}]}"), moved: json("{\"activities\":[{\"date\":\"\(name)\",\"steps\":4321}]}"),
                                 trained: json("{\"series\":[{\"id\":7,\"category\":2,\"startdate\":\(Int(b)),\"enddate\":\(Int(b) + 1800),\"data\":{\"distance\":5000,\"calories\":300,\"hr_average\":150}}]}"))
        ok("withings", wi.nights.first?.asleep == 21600 && wi.nights.first?.score == 80 && wi.day.steps == 4321 && wi.workouts.first?.symbol == "figure.run" && wi.workouts.first?.distance == 5000)
        ok("weight", Health.weight(json(#"{"measuregrps":[{"date":200,"measures":[{"type":1,"value":72400,"unit":-3}]},{"date":100,"measures":[{"type":1,"value":731,"unit":-1}]},{"date":50,"measures":[{"type":6,"value":1,"unit":0}]}]}"#)).map(\.kg) .map { ($0 * 10).rounded() } == [731, 724])

        light(ok)
    }

    private static func trading(_ ok: (String, Bool) -> Void, _ json: (String) -> JSON) {
        // Kraken's and Binance's own published examples.
        ok("kraken's signature", Sign.kraken(path: "/0/private/AddOrder", nonce: "1616492376594", body: "nonce=1616492376594&ordertype=limit&pair=XBTUSD&price=37500&type=buy&volume=1.25", secret: "kQH5HW/8p1uGOVjbgWA7FunAmGO8lsSUXNsu3eow76sz84Q18fWxnyRzBHCd3pd5nE9qa99HAZtuZuj6F1huXg==")
            == "4/dpxb3iT4tp/ZCVEwSnEsLxx0bqyhLpdfOpc6fn7OR8+UClSV5n9E6aSS8MPtnRfp32bAb0nmbRn6H8ndwLUQ==")
        ok("binance's signature", Sign.hex("symbol=LTCBTC&side=BUY&type=LIMIT&timeInForce=GTC&quantity=1&price=0.1&recvWindow=5000&timestamp=1499827319559", "NhqPtmdSJYdKjVHjA7PZj4Mge3R5YNiP1e3UZjInClVN65XAbvqqM6A7H5fATj0j") == "c8db56825ae71d6d79447849e617115f4a920fa2acdcab2b053c4b2838bd6b71")
        // Keys made here and now, in every form Coinbase hands them out, and what pasting does to them.
        func web(_ s: Substring) -> Data { let t = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/"); return Data(base64Encoded: t + String(repeating: "=", count: (4 - t.count % 4) % 4)) ?? Data() }
        let p = P256.Signing.PrivateKey(), pem = p.pemRepresentation, e = Curve25519.Signing.PrivateKey()
        for (how, s) in [("", pem), (" in one line", pem.replacingOccurrences(of: "\n", with: "\\n")), (" without line breaks", pem.replacingOccurrences(of: "\n", with: ""))] {
            let t = Sign.coinbase(key: "k", secret: s, request: "GET a/b")?.split(separator: ".") ?? []
            ok("coinbase's key\(how)", t.count == 3 && (try? P256.Signing.ECDSASignature(rawRepresentation: web(t[2]))).map { p.publicKey.isValidSignature($0, for: Data((t[0] + "." + t[1]).utf8)) } == true)
        }
        let t = Sign.coinbase(key: "k", secret: (e.rawRepresentation + e.publicKey.rawRepresentation).base64EncodedString(), request: "GET a/b")?.split(separator: ".") ?? []
        ok("coinbase's other key", t.count == 3 && e.publicKey.isValidSignature(web(t[2]), for: Data((t[0] + "." + t[1]).utf8)) && JSON(try? JSONSerialization.jsonObject(with: web(t[1])))["uri"].string == "GET a/b")
        ok("no key, no signature", Sign.coinbase(key: "k", secret: "nonsense!", request: "") == nil && Sign.kraken(path: "", nonce: "", body: "", secret: "%") == nil)

        let t2 = Broker.trading212(json(#"{"totalValue":1100,"currency":"EUR","cash":{"availableToTrade":100},"investments":{"unrealizedProfitLoss":50}}"#), json(#"[{"instrument":{"ticker":"AAPL_US_EQ","name":"Apple"},"walletImpact":{"currentValue":110,"totalCost":100}},{"instrument":{"ticker":"VUSA","name":"V"},"walletImpact":{"currentValue":890,"totalCost":0}}]"#))
        ok("trading 212", t2.total == 1100 && t2.money == "EUR" && t2.holdings.map(\.name) == ["VUSA", "AAPL"] && (t2.holdings[1].change ?? 0).rounded() == 10 && t2.holdings[0].change == nil && Int((t2.percent ?? 0) * 100) == 476)
        let ca0 = Broker.capital(json(#"{"accounts":[{"accountId":"1","preferred":true,"balance":{"balance":5},"currency":"USD"},{"accountId":"2","preferred":false,"balance":{"balance":110,"deposit":100,"profitLoss":10,"available":80},"currency":"EUR"}]}"#), "2")
        let ca1 = Broker.capital(ca0, json(#"{"positions":[{"position":{"contractSize":1,"dealId":"a","size":10,"leverage":20,"upl":-1,"direction":"BUY","level":20,"currency":"USD"},"market":{"instrumentName":"Natural Gas","epic":"NATURALGAS"}},{"position":{"contractSize":1,"dealId":"b","size":2,"leverage":1,"upl":5,"direction":"SELL","level":10,"currency":"EUR"},"market":{"instrumentName":"Apple","epic":"AAPL"}},{"position":{"size":1},"market":{}}]}"#), json(#"{"EUR":"1","USD":"2"}"#))
        ok("capital.com's balance", ca1.total == 110 && ca1.money == "EUR" && ca1.cash == 80 && ca1.percent == 10)
        ok("capital.com's trades", ca1.holdings.map(\.id) == ["b", "a"] && ca1.holdings.map(\.value) == [20, 5] && ca1.holdings.map(\.change) == [25, -10] && ca1.holdings.map(\.about) == ["Short, Apple", "Long 20×, Natural Gas"])
        ok("capital.com without an account", Broker.capital(Broker.capital(json("{}"), ""), json("{}"), JSON(nil)).holdings.isEmpty)
        let po = Catalog.tradeWidgets.first { $0.id == "portfolio" }?.options ?? [], pk = { (o: [String: String]) in Catalog.portfolioKey(Options(o, po)) }
        ok("capital.com's live and demo are read apart", pk(["from": "capital"]) == "capital" && pk(["from": "capital", "side": "demo"]) == "capital|demo" && pk(["from": "capital", "side": "live"]) == "capital")
        ok("only capital.com has a demo switch", pk(["from": "alpaca", "side": "demo"]) == "alpaca" && po.first { $0.id == "side" }?.when?.values == ["capital"])
        let al = Broker.alpaca(json(#"{"equity":"1010","last_equity":"1000","cash":"10","currency":"USD"}"#), json(#"[{"symbol":"SPY","market_value":"1000","change_today":"0.01"}]"#), json(#"{"equity":[0,990,1000]}"#))
        ok("alpaca", al.change == 10 && al.percent == 1 && al.holdings.first?.change == 1 && al.past == [990, 1000])
        let cb = Broker.coinbase(json(#"{"breakdown":{"portfolio_balances":{"total_balance":{"value":"300","currency":"USD"},"total_cash_equivalent_balance":{"value":"100"}},"spot_positions":[{"asset":"BTC","total_balance_fiat":200,"is_cash":false,"cost_basis":{"value":"160"}},{"asset":"USD","total_balance_fiat":100,"is_cash":true}]}}"#))
        ok("coinbase", cb.total == 300 && cb.cash == 100 && cb.holdings.count == 1 && cb.holdings[0].change == 25)
        ok("kraken", Broker.kraken(json(#"{"XXBT":"0.5","XBT.F":"0.5","ZUSD":"10","ETH.S":"2","ZETA":"3","SOL":"0"}"#)) == ["BTC": 1, "USD": 10, "ETH": 2, "ZETA": 3])
        ok("binance", Broker.binance(json(#"{"balances":[{"asset":"BTC","free":"1","locked":"0.5"},{"asset":"LDBTC","free":"1","locked":"0"},{"asset":"LDO","free":"2","locked":"0"}]}"#)) == ["BTC": 2.5, "LDO": 2])
        let wo = Broker.worth(["BTC": 2, "USDT": 50, "ODD": 1], ["BTC": (100, 25, "Bitcoin")], ["USDT"])
        ok("coins have a worth", wo.total == 250 && wo.cash == 50 && wo.change == 40 && wo.holdings.map(\.about) == ["Bitcoin"])
        let by = Broker.bybit(json(#"{"result":{"list":[{"totalEquity":"90","coin":[{"coin":"USDT","usdValue":"40"},{"coin":"ETH","usdValue":"50"}]}]}}"#))
        ok("bybit", by.total == 90 && by.cash == 40 && by.holdings.map(\.name) == ["ETH"])
        let ib = Broker.interactive(Data(#"<FlexQueryResponse><FlexStatements><FlexStatement accountId="U1" toDate="20261215"><AccountInformation currency="EUR"/><EquitySummaryInBase><EquitySummaryByReportDateInBase reportDate="20261212" total="1000" cash="5"/><EquitySummaryByReportDateInBase reportDate="20261215" total="1010" cash="10"/></EquitySummaryInBase><OpenPositions><OpenPosition symbol="VWCE" description="VANGUARD" positionValue="500" fifoPnlUnrealized="100" fxRateToBase="2" levelOfDetail="SUMMARY"/><OpenPosition symbol="VWCE" positionValue="500" levelOfDetail="LOT"/></OpenPositions></FlexStatement></FlexStatements></FlexQueryResponse>"#.utf8))
        ok("interactive brokers", ib?.total == 1010 && ib?.change == 10 && ib?.money == "EUR" && ib?.holdings.count == 1 && ib?.holdings.first?.value == 1000 && ib?.holdings.first?.change == 25 && ib?.past == [1000, 1010] && ib?.date != nil)
        ok("a report that isn't ready", Broker.interactive(Data("<FlexStatementResponse><Status>Warn</Status><ErrorCode>1019</ErrorCode></FlexStatementResponse>".utf8)) == nil && (Broker.flexProblem(["ErrorCode": "1012"]) as? Problem)?.account == .ibkr)

        let ca = CandleFeed.read(json("[[200,1,5,2,4,9],[100,1,3,3,2,9]]"))
        ok("candles", ca.map(\.id) == [100, 200] && ca[1].up && !ca[0].up)
        ok("market map", MapFeed.read(json(#"[{"id":"usdt","symbol":"usdt","market_cap":9,"current_price":1.0,"price_change_percentage_24h":0.01},{"id":"b","symbol":"btc","market_cap":8,"current_price":5,"price_change_percentage_24h":-2}]"#)).map(\.symbol) == ["BTC"])
        let box = CGRect(x: 0, y: 0, width: 300, height: 200), values = [50.0, 20, 10, 8, 5, 4, 2, 1], tiles = mosaic(values, in: box)
        ok("the map fills its space", tiles.count == 8 && abs(tiles.map { $0.width * $0.height }.reduce(0, +) - 60000) < 1 && tiles.allSatisfy { box.insetBy(dx: -0.01, dy: -0.01).contains($0) } && zip(tiles, values).allSatisfy { abs($0.width * $0.height - $1 * 600) < 1 })
        let mo = MoodFeed(key: "", sample: false)
        mo.read(json(#"{"data":[{"value":"61","value_classification":"Greed"},{"value":"40"}]}"#))
        ok("fear and greed", mo.past == [40, 61] && mo.word == "Greed")
    }

    private static func work(_ ok: (String, Bool) -> Void, _ json: (String) -> JSON) {
        ok("slack's marks", SlackFeed.plain("<@U12|ana> &amp; <@U1> see <https://x.y|this> in <#C1|general>, <https://a.b>") == "@ana & @you see this in #general, https://a.b")
        ok("slack", SlackFeed.read(json(#"{"messages":{"matches":[{"ts":"1765843200.0001","username":"ana","text":"hi","permalink":"u","type":"im","channel":{"id":"D","name":"U9"}}]}}"#)).first?.place == "Direct message")
        ok("github runs", BuildFeed.github(json(#"{"workflow_runs":[{"id":1,"display_title":"T","name":"CI","head_branch":"main","status":"completed","conclusion":"failure","created_at":"2026-12-15T05:00:00Z"},{"id":2,"display_title":"U","status":"in_progress","conclusion":null,"created_at":"2026-12-15T05:00:00Z"}]}"#), "a/b").map(\.state) == [.bad, .busy])
        ok("gitlab runs", BuildFeed.gitlab(json(#"[{"id":1,"ref":"main","status":"success","created_at":"2026-12-15T05:00:00.000Z"}]"#), "g/p").first.map { $0.state == .good && $0.about == "p, main" } == true)
        ok("vercel", DeployFeed.read(json(#"{"deployments":[{"uid":"d","name":"site","url":"x.vercel.app","created":1765843200000,"state":"READY","target":"production","meta":{"githubCommitMessage":"Fix\nmore"}}]}"#)).first.map { $0.name == "Fix" && $0.state == .good && $0.about == "site, production" } == true)
        ok("sentry", SentryFeed.read(json(#"[{"id":"1","title":"E","count":"12","userCount":3,"lastSeen":"2026-12-15T05:00:00Z","project":{"name":"P"},"stats":{"24h":[[1,2],[2,5]]}}]"#)).first.map { $0.count == 12 && $0.past == [2, 5] } == true)
        let v = VisitorFeed(key: "", sample: false)
        v.read(json(#"{"results":[{"dimensions":["2026-12-14"],"metrics":[5,9]}],"meta":{"time_labels":["2026-12-13","2026-12-14"]}}"#))
        ok("plausible", v.days == [0, 5] && v.views == 9)
        ok("docker", DockerFeed.read(json(#"[{"Id":"1","Names":["/b"],"Image":"x","State":"exited","Status":"Exited"},{"Id":"2","Names":["/a"],"Image":"pg@sha256:1","State":"running","Status":"Up","Ports":[{"PublicPort":5432},{"PublicPort":5432},{"PrivatePort":1}]}]"#)).map { "\($0.name)\($0.ports)\($0.image)" } == ["a[5432]pg", "b[]x"])
        ok("hue", HueFeed.read(json(#"{"1":{"name":"Desk","type":"Room","lights":["1"],"state":{"any_on":true},"action":{"bri":127,"ct":300,"colormode":"ct"}},"2":{"name":"Empty","type":"Room","lights":[]},"3":{"name":"TV","type":"Entertainment","lights":["1"]}}"#)).map { "\($0.name) \($0.isOn) \($0.level)" } == ["Desk true 0.5"])
    }

    private static func travel(_ ok: (String, Bool) -> Void, _ json: (String) -> JSON, _ now: Date) {
        let f = FlightFeed(key: "LH400", sample: false)
        f.read(route: json(#"{"response":{"flightroute":{"callsign_icao":"DLH400","airline":{"name":"Lufthansa"},"origin":{"iata_code":"FRA","municipality":"F","latitude":50.03,"longitude":8.57},"destination":{"iata_code":"JFK","municipality":"N","latitude":40.64,"longitude":-73.78}}}}"#))
        ok("flight route", f.from?.code == "FRA" && f.to?.code == "JFK" && f.airline == "Lufthansa")
        let p = Plane.read(json(#"{"ac":[{"hex":"a","flight":"DLH400 ","lat":50,"lon":-20,"alt_baro":35000,"gs":480,"track":280},{"hex":"b","lat":1,"lon":2,"alt_baro":"ground"},{"hex":"c"}]}"#))
        ok("planes", p.count == 2 && p[0].call == "DLH400" && Int(p[0].height) == 10668 && p[1].lands)
        ok("the globe", abs(Globe.km((50.03, 8.57), (40.64, -73.78)) - 6190) < 30 && Globe.way((50.03, 8.57), (40.64, -73.78)).allSatisfy { $0.lat > 40 && $0.lat < 56 } && Globe.way((1, 1), (1, 1)).count == 2)
        let iso = ISO8601DateFormatter(), plan = iso.string(from: now.addingTimeInterval(300)), real = iso.string(from: now.addingTimeInterval(480))
        let d = DepartureFeed.read(json("{\"stopTimes\":[{\"tripId\":\"t\",\"routeShortName\":\"S1\",\"headsign\":\"Lakeside\",\"mode\":\"TRAM\",\"realTime\":true,\"cancelled\":false,\"place\":{\"scheduledDeparture\":\"\(plan)\",\"departure\":\"\(real)\",\"track\":\"4\"}}]}"))
        ok("departures", d.first.map { $0.late == 3 && $0.track == "4" && $0.line == "S1" && $0.live && !$0.off } == true)
    }

    /// What isn't on a page, or wasn't chosen, is never made, asked or kept.
    private static func light(_ ok: (String, Bool) -> Void) {
        let feeds = Feeds(sample: true), a = feeds.get(MoodFeed.self), b = feeds.get(MapFeed.self)
        feeds.keep([ObjectIdentifier(a)])
        ok("lets go of what nobody shows", feeds.count == 1 && feeds.get(MoodFeed.self) === a && feeds.get(MapFeed.self) !== b)

        for s in Catalog.all {
            var tries: [[String: String]] = [[:]]
            for o in s.options { if case .choice(let v) = o.form { tries += v.prefix(12).map { [o.id: $0.value] } } }
            for t in tries {
                let stores = Stores(sample: true), c = WidgetContext(id: "check", options: Options(t, s.options), at: GridRect(x: 0, y: 0, w: s.size.w, h: s.size.h), stores: stores)
                let awake = s.sources(c), made = stores.feeds.count
                _ = s.view(c)
                ok("\(s.id) \(t) shows only what it keeps awake", stores.feeds.count == made)
                ok("\(s.id) \(t) makes only what it shows", made <= awake.count)
                ok("\(s.id) \(t) asks for at most one account", s.services(c.options).count <= 1)
            }
        }
    }
}
#endif
