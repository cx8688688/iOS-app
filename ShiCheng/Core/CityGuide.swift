import Foundation

struct VisitAdvice: Decodable, Sendable {
    let mode: String
    let price: String
    let channel: String?
    let how: String
    let tip: String
    let url: URL?
    let lead: Int?
    let time: String?
    let closed: Int?
    let sameDay: String?
    let alternative: String
    let nearby: [String]

    var free: Bool { mode.contains("免费") }
    var reserved: Bool { mode.contains("预约") }

    var bookingWindow: String? {
        guard let lead else { return nil }
        return "提前 \(lead) 天" + (time.map { " · " + $0 } ?? "")
    }

    var closureNote: String? {
        switch closed {
        case 1: "通常周一闭馆"
        case 2: "通常周二闭馆"
        case -1: "周一部分区域可能关闭"
        default: nil
        }
    }
}

struct ScenicListing: Decodable, Sendable {
    let name: String
    let grade: String
    let url: URL?
}

struct EntryNote: Decodable, Sendable {
    let mode: String
    let note: String
    let url: URL?
}

struct FreeVenue: Decodable, Sendable {
    let name: String
    let url: URL
}

struct ArrivalAdvice: Decodable, Sendable {
    let gate: String?
    let way: String
    let hours: String
    let url: URL
}

struct OpeningNotice: Decodable, Sendable {
    let title: String
    let detail: String
    let url: URL
    let start: String?
    let through: String?

    private static func key(_ date: Date) -> String {
        let day = CityTrip.calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
    }

    private static func valid(_ key: String) -> Bool {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = CityTrip.calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else {
            return false
        }
        return Self.key(date) == key
    }

    var validWindow: Bool {
        guard let start else { return through == nil }
        guard Self.valid(start) else { return false }
        guard let through else { return true }
        return through >= start && Self.valid(through)
    }

    func affects(_ visit: Date?) -> Bool {
        guard let start else { return false }
        guard let visit else { return true }
        let day = Self.key(visit)
        return day >= start && (through.map { day <= $0 } ?? true)
    }
}

struct PlaceDiscovery: Decodable, Sendable {
    let question: String
    let answer: String
    let url: URL
}

struct DistrictGuide: Decodable, Identifiable, Sendable {
    let name: String
    let headline: String
    let summary: String
    let tip: String
    let picks: [String]
    var id: String { name }
}

struct Transfer: Decodable, Sendable {
    enum Mode: String, Decodable, Sendable {
        case walking, transit, park
    }

    let from: String
    let to: String
    let mode: Mode
    let tip: String
    let origin: String?
    let destination: String?
}

struct Destination: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let district: String
    let kind: String
    let minutes: Int
    let tags: [String]
    let idea: String
    let aliases: String?
    let image: String?
    let walk: String?
    let source: URL
    let museum: URL?
    let listing: ScenicListing?
    let ticket: VisitAdvice?
    let address: String?
    let entry: EntryNote?
    let freeUnit: FreeVenue?
    let arrival: ArrivalAdvice?
    let notice: OpeningNotice?
    let discovery: PlaceDiscovery?

    var mode: String {
        if let ticket { return ticket.mode }
        if let unit = freeUnit { return unit.name == name ? "免费参观" : "展馆免费" }
        return entry?.mode ?? "先核实"
    }

    var mapQuery: String { "北京市\(district) \(name)" }
    var mapURL: URL? { Self.map(mapQuery) }

    var entranceURL: URL? {
        guard let gate = arrival?.gate else { return nil }
        return Self.map("北京市 " + gate)
    }

    private static func map(_ query: String) -> URL? {
        var link = URLComponents(string: "https://maps.apple.com/")
        link?.queryItems = [URLQueryItem(name: "q", value: query)]
        return link?.url
    }

    var duration: String { Self.duration(minutes) }

    static func duration(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) 分钟" }
        let tail = minutes % 60
        return "\(minutes / 60) 小时" + (tail == 0 ? "" : " \(tail) 分")
    }

    func has(_ filter: String) -> Bool {
        switch filter {
        case "有攻略": ticket != nil
        case "开放公告": notice != nil
        case "找一找": discovery != nil
        case "A级景区": listing != nil
        case "5A景区": listing?.grade == "5A"
        case "免费": mode.contains("免费")
        case "需预约": mode.contains("预约")
        case "两小时内": minutes <= 120
        case "博物馆": id.hasPrefix("m") || museum != nil || kind == filter
        default: tags.contains(filter) || kind == filter
        }
    }
}

struct ThemeChoice: Decodable, Identifiable, Sendable {
    let title: String
    let tip: String
    let ids: [String]
    var id: String { title }
}

struct CitySelection: Decodable, Identifiable, Sendable {
    let choices: [ThemeChoice]?
    let title: String
    let summary: String
    let image: String
    let ids: [String]
    var id: String { title }
}

struct VisitorTip: Decodable, Identifiable, Sendable {
    let title: String
    let first: String
    let second: String
    let label: String
    let url: URL
    var id: String { title }
}

struct CityGuide: Decodable, Sendable {
    enum Issue: Error, Equatable {
        case invalidGuide, invalidPlace(String), invalidSelection(String)
    }

    struct Sources: Decodable, Sendable {
        let scenic: URL
        let grades: URL
        let museums: URL
        let booking: URL
    }

    static let kinds = ["名胜古迹", "博物馆", "胡同街区", "京味美食", "乐园亲子", "长城山野", "公园花园", "城市地标", "艺术演出"]
    static let filters = ["有攻略", "免费", "需预约", "5A景区", "找一找", "亲子", "室内", "夜游", "摄影", "慢逛", "两小时内", "A级景区", "开放公告"]
    static let districts = ["东城区", "西城区", "朝阳区", "海淀区", "丰台区", "石景山区", "通州区", "昌平区", "顺义区", "大兴区", "房山区", "门头沟区", "怀柔区", "平谷区", "密云区", "延庆区"]

    let version: Int
    let checked: String
    let sources: Sources
    let places: [Destination]
    let areas: [DistrictGuide]
    let transfers: [Transfer]
    let themes: [CitySelection]
    let plans: [CitySelection]
    let tips: [VisitorTip]
    private var lookup: [String: Int] = [:]
    private var keywords: [String] = []

    private enum CodingKeys: CodingKey {
        case version, checked, sources, places, themes, plans, tips, areas, transfers
    }

    func bookingOrder(on visit: Date, now: Date = Date()) -> [Destination] {
        let calendar = CityTrip.calendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                           to: calendar.startOfDay(for: visit)).day ?? 0
        return places.filter { $0.ticket?.lead != nil }.sorted { a, b in
            let left = a.ticket?.lead ?? 0
            let right = b.ticket?.lead ?? 0
            if (left <= days) != (right <= days) { return left <= days }
            return left > right
        }
    }

    func place(_ id: String) -> Destination? {
        guard let index = lookup[id] else { return nil }
        return places[index]
    }

    func items(_ ids: [String]) -> [Destination] {
        ids.compactMap(place)
    }

    func transfer(from: Destination, to: Destination) -> Transfer? {
        transfers.first { $0.from == from.id && $0.to == to.id }
    }

    func directions(from: Destination, to: Destination, unified: Bool) -> URL? {
        guard from.id != to.id else { return nil }
        let leg = transfer(from: from, to: to)
        let mode = leg?.mode ?? .transit
        guard mode != .park else { return nil }
        let origin = leg?.origin.map { "北京市 " + $0 } ?? from.mapQuery
        let destination = leg?.destination.map { "北京市 " + $0 } ?? to.mapQuery
        var link = URLComponents(string: unified ? "https://maps.apple.com/directions" : "https://maps.apple.com/")
        link?.queryItems = [
            URLQueryItem(name: unified ? "source" : "saddr", value: origin),
            URLQueryItem(name: unified ? "destination" : "daddr", value: destination),
            URLQueryItem(name: unified ? "mode" : "dirflg",
                         value: unified ? mode.rawValue : (mode == .walking ? "w" : "r"))
        ]
        return link?.url
    }

    func search(_ query: String = "", kind: String? = nil, district: String? = nil,
                filters: Set<String> = []) -> [Destination] {
        let terms = Self.normal(query).split(whereSeparator: \.isWhitespace).map { token -> String in
            var term = String(token)
            if let end = ["怎么预约", "怎么去", "怎么走", "怎么买票", "买票", "门票", "预约", "攻略"].first(where: { term.count > $0.count && term.hasSuffix($0) }) {
                term.removeLast(end.count)
            }
            if term.hasPrefix("北京市"), term.count > 3 { term.removeFirst(3) }
            return term
        }
        var matches: [Destination] = []
        var preferred: [Destination] = []
        for (index, item) in places.enumerated() {
            guard district == nil || item.district == district,
                  kind.map(item.has) ?? true, filters.allSatisfy(item.has),
                  terms.allSatisfy({ keywords[index].contains($0) }) else { continue }
            if !terms.isEmpty, terms.allSatisfy({ item.name.lowercased().contains($0) }) {
                preferred.append(item)
            } else {
                matches.append(item)
            }
        }
        if let district, terms.isEmpty, kind == nil, filters.isEmpty,
           let area = areas.first(where: { $0.name == district }) {
            return items(area.picks) + matches.filter { !area.picks.contains($0.id) }
        }
        return preferred + matches
    }

    static func bundled(trails: Guidebook) throws -> Self {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let file = bundle.url(forResource: "Beijing", withExtension: "json") else {
            throw Guidebook.Issue.missingResource
        }
        return try decode(Data(contentsOf: file), trails: trails)
    }

    static func decode(_ data: Data, trails: Guidebook) throws -> Self {
        var guide = try JSONDecoder().decode(Self.self, from: data)
        try guide.prepare(trails)
        return guide
    }

    private static func normal(_ text: String) -> String {
        text.folding(options: [.widthInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")).lowercased()
    }

    private mutating func prepare(_ trails: Guidebook) throws {
        let ids = Set(places.map(\.id))
        let allLinks = [sources.scenic, sources.grades, sources.museums, sources.booking] + tips.map(\.url)
        guard version == 1, !checked.isEmpty, !places.isEmpty, ids.count == places.count,
              !themes.isEmpty, !plans.isEmpty, !tips.isEmpty,
              allLinks.allSatisfy(Self.safe), Set(tips.map(\.title)).count == tips.count else {
            throw Issue.invalidGuide
        }
        guard areas.map(\.name) == Self.districts else { throw Issue.invalidGuide }
        let districts = Dictionary(uniqueKeysWithValues: places.map { ($0.id, $0.district) })
        for area in areas {
            guard !area.headline.isEmpty, !area.summary.isEmpty, !area.tip.isEmpty,
                  !area.picks.isEmpty, Set(area.picks).count == area.picks.count,
                  area.picks.allSatisfy({ districts[$0] == area.name }) else {
                throw Issue.invalidSelection(area.name)
            }
        }
        var links: [String: Set<String>] = [:]
        for leg in transfers {
            guard leg.from != leg.to, ids.contains(leg.from), ids.contains(leg.to),
                  leg.origin?.isEmpty != true, leg.destination?.isEmpty != true, !leg.tip.isEmpty,
                  links[leg.from, default: []].insert(leg.to).inserted else {
                throw Issue.invalidSelection(leg.from)
            }
        }
        for theme in themes {
            guard let choices = theme.choices, !choices.isEmpty, Set(choices.map(\.title)).count == choices.count,
                  choices.allSatisfy({ !$0.title.isEmpty && !$0.tip.isEmpty && !$0.ids.isEmpty &&
                      Set($0.ids).count == $0.ids.count && Set($0.ids).isSubset(of: theme.ids) }) else {
                throw Issue.invalidSelection(theme.title)
            }
        }
        for plan in plans {
            for (from, to) in zip(plan.ids, plan.ids.dropFirst()) where links[from]?.contains(to) != true {
                throw Issue.invalidSelection(plan.title)
            }
        }
        let groups = themes + plans
        guard Set(groups.map(\.title)).count == groups.count else { throw Issue.invalidGuide }
        for group in groups {
            guard !group.title.isEmpty, !group.summary.isEmpty, !group.image.isEmpty,
                  !group.ids.isEmpty, Set(group.ids).count == group.ids.count,
                  Set(group.ids).isSubset(of: ids) else { throw Issue.invalidSelection(group.title) }
        }
        var listings = Set<String>()
        for (index, item) in places.enumerated() {
            if let listing = item.listing {
                guard !listing.name.isEmpty, listings.insert(listing.name).inserted,
                      listing.url.map(Self.safe) ?? true,
                      ["1A", "2A", "3A", "4A", "5A"].contains(listing.grade) else {
                    throw Issue.invalidPlace(item.id)
                }
            }
            guard !item.id.isEmpty, !item.name.isEmpty, !item.idea.isEmpty,
                  Self.districts.contains(item.district), Self.kinds.contains(item.kind),
                  (1...720).contains(item.minutes), item.tags.allSatisfy(Self.filters.contains),
                  Self.safe(item.source), item.museum.map(Self.safe) ?? true,
                  item.walk.map({ trails.trail($0)?.cityID == "beijing" }) ?? true else {
                throw Issue.invalidPlace(item.id)
            }
            guard item.ticket != nil || item.entry != nil || item.freeUnit != nil,
                  item.address?.isEmpty != true else { throw Issue.invalidPlace(item.id) }
            if let entry = item.entry {
                guard !entry.mode.isEmpty, !entry.note.isEmpty, entry.url.map(Self.safe) ?? true,
                      item.ticket == nil, item.freeUnit == nil else { throw Issue.invalidPlace(item.id) }
            }
            if let unit = item.freeUnit {
                guard !unit.name.isEmpty, Self.safe(unit.url) else { throw Issue.invalidPlace(item.id) }
            }
            if let clue = item.discovery {
                guard !clue.question.isEmpty, !clue.answer.isEmpty, Self.safe(clue.url) else {
                    throw Issue.invalidPlace(item.id)
                }
            }
            if let notice = item.notice {
                guard !notice.title.isEmpty, !notice.detail.isEmpty, Self.safe(notice.url), notice.validWindow else {
                    throw Issue.invalidPlace(item.id)
                }
            }
            if let arrival = item.arrival {
                guard !arrival.way.isEmpty, !arrival.hours.isEmpty, arrival.gate?.isEmpty != true,
                      Self.safe(arrival.url) else { throw Issue.invalidPlace(item.id) }
            }
            if let advice = item.ticket {
                guard !advice.mode.isEmpty, !advice.price.isEmpty, !advice.how.isEmpty, !advice.tip.isEmpty,
                      advice.url.map(Self.safe) ?? true, advice.lead.map({ (1...60).contains($0) }) ?? true,
                      advice.time.map({ $0.range(of: #"^([01]\d|2[0-3]):[0-5]\d$"#, options: .regularExpression) != nil && advice.lead != nil }) ?? true,
                      advice.closed.map({ [-1, 1, 2].contains($0) }) ?? true,
                      advice.sameDay.map({ advice.reserved && !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) ?? true,
                      ids.contains(advice.alternative), advice.alternative != item.id,
                      Set(advice.nearby).count == advice.nearby.count, !advice.nearby.contains(item.id),
                      Set(advice.nearby).isSubset(of: ids) else { throw Issue.invalidPlace(item.id) }
            }
            lookup[item.id] = index
            var words = [item.name, item.aliases ?? "", item.district, item.kind, item.idea] + item.tags
            words += [item.address ?? "", item.arrival?.gate ?? "", item.freeUnit?.name ?? "", item.mode]
            if let listing = item.listing {
                words += [listing.name, "A级景区", "北京" + listing.grade + "景区", listing.grade + "级景区"]
            }
            if item.kind == "京味美食", let food = item.ticket {
                words += [food.how, food.tip]
            }
            if let notice = item.notice { words += [notice.title, notice.detail, "开放公告"] }
            if let clue = item.discovery { words += [clue.question, clue.answer, "找一找"] }
            if !item.name.hasPrefix("北京") { words.append("北京" + item.name) }
            if let advice = item.ticket {
                words += [advice.channel ?? "", "攻略 门票 买票"]
            }
            if item.has("博物馆") { words.append("博物馆") }
            keywords.append(Self.normal(words.joined(separator: " ")))
        }
    }

    private static func safe(_ url: URL) -> Bool {
        url.scheme == "https" && url.host != nil && url.user == nil && url.password == nil && url.port == nil
    }
}
