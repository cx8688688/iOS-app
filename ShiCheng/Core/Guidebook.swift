import Foundation

enum Category: String, CaseIterable, Decodable, Sendable {
    case landmark, street, food

    var title: String {
        switch self {
        case .landmark: "景点"
        case .street: "街巷"
        case .food: "美食"
        }
    }
}

struct Spot: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let category: Category
    let image: String
    let caption: String
    let story: String
    let keywords: [String]
    let source: URL

    func matches(_ query: String) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        let text = ([name, category.title, caption, story] + keywords).joined(separator: " ")
        return terms.allSatisfy {
            text.range(of: String($0), options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]) != nil
        }
    }
}

struct Question: Decodable, Sendable {
    struct Option: Decodable, Identifiable, Sendable {
        let id: String
        let label: String
    }

    let prompt: String
    let options: [Option]
    let answer: String
    let explanation: String

    var answerLabel: String {
        options.first { $0.id == answer }?.label ?? ""
    }
}

struct Stop: Decodable, Identifiable, Sendable {
    let site: Spot
    let shortName: String
    let district: String?
    let mapNames: [String]
    let arrival: String
    let backup: String
    let photoTip: String
    let minutes: Int
    let question: Question?
    let frames: [Question.Option]?
    let tastes: [Spot]

    var id: String { site.id }
    var spots: [Spot] { [site] + tastes }

    func mapQuery(in trail: Trail) -> String {
        trail.city + "市" + (district ?? trail.district) + " " + (mapNames.first ?? shortName)
    }

    func acceptsMapResult(_ name: String?, latitude: Double, longitude: Double, in trail: Trail) -> Bool {
        guard let name, latitude.isFinite, longitude.isFinite,
              abs(latitude - trail.latitude) < 0.035,
              abs(longitude - trail.longitude) < 0.04 else { return false }
        let normalized = name.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "（", with: "(")
            .replacingOccurrences(of: "）", with: ")")
        return mapNames.contains(normalized)
    }
}

enum Theme: String, CaseIterable, Decodable, Sendable {
    case classic, heritage, photo, taste

    var title: String {
        switch self {
        case .classic: "初见"
        case .heritage: "寻古"
        case .photo: "摄影"
        case .taste: "寻味"
        }
    }

    var symbol: String {
        switch self {
        case .classic: "location.north"
        case .heritage: "building.columns"
        case .photo: "camera"
        case .taste: "fork.knife"
        }
    }
}

struct Trail: Decodable, Identifiable, Sendable {
    let id: String
    let cityID: String
    let city: String
    let district: String
    let theme: Theme
    let wordmark: [String]
    let title: String
    let summary: String
    let brief: String?
    let tagline: String
    let cover: String
    let badge: String
    let badgeTitle: String
    fileprivate let center: [Double]
    let source: URL
    let stops: [Stop]

    var first: Stop { stops[0] }
    var latitude: Double { center[0] }
    var longitude: Double { center[1] }
    var duration: Int { stops.reduce(0) { $0 + $1.minutes } }
    var spots: [Spot] { stops.flatMap(\.spots) }
    var highlights: [Spot] {
        let featured = stops.first { !$0.tastes.isEmpty }?.spots ?? []
        if featured.isEmpty {
            let others = spots.filter { $0.image != cover }
            return Array((others + spots.filter { $0.image == cover }).prefix(2))
        }
        return Array((featured + spots.filter { spot in !featured.contains { $0.id == spot.id } }).prefix(2))
    }
    var fan: [String] {
        let photos = stops.map(\.site.image)
        let other = stops.flatMap(\.tastes).map(\.image)
        return Array((other.prefix(1) + photos.dropLast() + other.dropFirst() + photos.suffix(1)).prefix(5))
    }

    func stop(_ id: String?) -> Stop? {
        stops.first { $0.id == id }
    }

    func stop(for spot: Spot) -> Stop? {
        stops.first { $0.spots.contains { $0.id == spot.id } }
    }

    func search(_ query: String, category: Category?) -> [Spot] {
        spots.filter { (category == nil || $0.category == category) && $0.matches(query) }
    }
}

struct Guidebook: Decodable, Sendable {
    enum Issue: Error, Equatable {
        case missingResource, invalidBook, invalidRoute(String), invalidPlace(String), invalidQuestion(String)
    }

    let version: Int
    let featuredID: String?
    let trails: [Trail]

    var first: Trail { trails[0] }
    var featured: Trail { trail(featuredID) ?? first }

    var cityEntries: [Trail] {
        var seen = Set<String>()
        return ([featured] + trails).filter { seen.insert($0.cityID).inserted }
    }

    func trail(_ id: String?) -> Trail? {
        trails.first { $0.id == id }
    }

    func routes(in cityID: String) -> [Trail] {
        trails.filter { $0.cityID == cityID }
    }

    func resolve(_ id: String?, relativeTo active: Trail) -> Trail? {
        if let id { return trail(id) }
        return active
    }

    static func bundled() throws -> Self {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let file = bundle.url(forResource: "Guidebook", withExtension: "json") else {
            throw Issue.missingResource
        }
        return try decode(Data(contentsOf: file))
    }

    static func decode(_ data: Data) throws -> Self {
        let book = try JSONDecoder().decode(Self.self, from: data)
        try book.validate()
        return book
    }

    private func validate() throws {
        guard version == 1, !trails.isEmpty, featuredID == nil || trail(featuredID) != nil,
              Set(trails.map(\.id)).count == trails.count else { throw Issue.invalidBook }
        var cities: [String: String] = [:]
        for trail in trails {
            guard trail.center.count == 2,
                  (-90...90).contains(trail.latitude), (-180...180).contains(trail.longitude),
                  !trail.stops.isEmpty, !trail.wordmark.isEmpty,
                  filled([trail.id, trail.cityID, trail.city, trail.district, trail.title, trail.summary,
                          trail.tagline, trail.cover, trail.badge, trail.badgeTitle] + trail.wordmark),
                  trail.brief.map({ filled([$0]) }) ?? true,
                  cities[trail.cityID].map({ $0 == trail.city }) ?? true,
                  valid(trail.source), Set(trail.spots.map(\.id)).count == trail.spots.count else {
                throw Issue.invalidRoute(trail.id)
            }
            cities[trail.cityID] = trail.city
            for stop in trail.stops {
                guard (1...720).contains(stop.minutes), !stop.mapNames.isEmpty,
                      stop.district.map({ filled([$0]) }) ?? true,
                      filled([stop.shortName, stop.arrival, stop.backup, stop.photoTip] + stop.mapNames),
                      stop.tastes.allSatisfy({ $0.category == .food }),
                      stop.tastes.isEmpty || stop.question == nil else {
                    throw Issue.invalidPlace(stop.id)
                }
                for place in stop.spots {
                    guard filled([place.id, place.name, place.image, place.caption, place.story]),
                          valid(place.source) else { throw Issue.invalidPlace(place.id) }
                }
                if let frames = stop.frames {
                    guard trail.theme == .photo, stop.question == nil, stop.tastes.isEmpty,
                          frames.count == 2, Set(frames.map(\.id)).count == frames.count,
                          filled(frames.map(\.id) + frames.map(\.label)) else {
                        throw Issue.invalidPlace(stop.id)
                    }
                }
                if let q = stop.question {
                    guard q.options.count >= 2, Set(q.options.map(\.id)).count == q.options.count,
                          filled([q.prompt, q.answerLabel, q.explanation] + q.options.map(\.id) + q.options.map(\.label)) else {
                        throw Issue.invalidQuestion(stop.id)
                    }
                }
            }
        }
    }

    private func filled(_ strings: [String]) -> Bool {
        strings.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private func valid(_ url: URL) -> Bool {
        url.scheme == "https" && url.host != nil && url.user == nil && url.password == nil
    }
}
