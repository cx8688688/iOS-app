import Foundation

enum WalkMode: String, CaseIterable, Codable, Sendable {
    case stroll, clues

    var title: String { self == .stroll ? "随心逛" : "找线索" }
}

enum Pace: String, CaseIterable, Codable, Sendable {
    case quick, easy, slow

    var title: String {
        switch self {
        case .quick: "轻快"
        case .easy: "从容"
        case .slow: "细逛"
        }
    }

    func minutes(at stop: Stop) -> Int {
        switch self {
        case .quick: max(5, (stop.minutes * 2 + 7) / 15 * 5)
        case .easy: stop.minutes
        case .slow: max(5, (stop.minutes * 4 + 7) / 15 * 5)
        }
    }

    func minutes(in trail: Trail) -> Int {
        trail.stops.reduce(0) { $0 + minutes(at: $1) }
    }
}

enum Response: Codable, Equatable, Sendable {
    case choice(String)
    case skipped
    case revealed

    var value: String? {
        if case .choice(let id) = self { return id }
        return nil
    }
}

struct Visit: Codable, Equatable, Sendable {
    let date: Date
    var note: String = ""
    static let noteLimit = 280
}

struct Journey: Codable, Equatable, Sendable {
    private(set) var currentID: String?
    private(set) var saved: [String] = []
    private(set) var responses: [String: Response] = [:]
    private(set) var visits: [String: Visit] = [:]
    private(set) var outing: Outing?
    var pace: Pace = .easy
    var mode: WalkMode = .stroll

    func current(in trail: Trail) -> Stop {
        trail.stop(currentID) ?? next(in: trail) ?? trail.first
    }

    func next(in trail: Trail, after id: String? = nil) -> Stop? {
        let start = trail.stops.firstIndex { $0.id == id }.map { $0 + 1 } ?? 0
        let ordered = trail.stops.dropFirst(start) + trail.stops.prefix(start)
        let focus = activeOuting(in: trail)
        return ordered.first { visits[$0.id] == nil && $0.id != id && (focus?.stopIDs.contains($0.id) ?? true) }
    }

    func visited(in trail: Trail) -> [Stop] {
        trail.stops.filter { visits[$0.id] != nil }
            .sorted { (visits[$0.id]?.date ?? .distantPast) < (visits[$1.id]?.date ?? .distantPast) }
    }

    func isComplete(_ trail: Trail) -> Bool {
        trail.stops.allSatisfy { visits[$0.id] != nil }
    }

    func minutesLeft(in trail: Trail) -> Int {
        trail.stops.reduce(0) { $0 + (visits[$1.id] == nil ? pace.minutes(at: $1) : 0) }
    }

    func favorites(in trail: Trail) -> [Spot] {
        saved.compactMap { id in trail.spots.first { $0.id == id } }
    }

    func taste(at stop: Stop) -> Spot? {
        stop.tastes.first { $0.id == responses[stop.id]?.value }
    }

    func frame(at stop: Stop) -> Question.Option? {
        stop.frames?.first { $0.id == responses[stop.id]?.value }
    }

    func memory(at stop: Stop) -> String {
        if let frame = frame(at: stop) { return "我的镜头 · \(frame.label)" }
        if let taste = taste(at: stop) { return "想尝一口\(taste.name)" }
        if let question = stop.question {
            let response = responses[stop.id]
            if response == .revealed || response?.value == question.answer {
                return question.explanation
            }
        }
        return stop.site.caption
    }

    mutating func select(_ id: String, in trail: Trail) {
        guard trail.stop(id) != nil else { return }
        if outing?.stopIDs.contains(id) == false { outing = nil }
        currentID = id
    }

    func activeOuting(in trail: Trail) -> Outing? {
        guard let outing, outing.pace == pace, outing.valid(for: trail),
              currentID.map(outing.stopIDs.contains) == true,
              outing.stopIDs.contains(where: { visits[$0] == nil }) else { return nil }
        return outing
    }

    func previousStop(before stop: Stop, in trail: Trail) -> Stop? {
        let stops: [Stop]
        if let plan = activeOuting(in: trail), plan.stopIDs.contains(stop.id) {
            stops = plan.stops(in: trail)
        } else {
            stops = trail.stops
        }
        guard let index = stops.firstIndex(where: { $0.id == stop.id }), index > 0 else { return nil }
        return stops[index - 1]
    }

    mutating func apply(_ suggestion: Outing, in trail: Trail) {
        guard suggestion.valid(for: trail),
              suggestion == Outing.suggest(in: trail, journey: self,
                                           budget: suggestion.budget, buffer: suggestion.buffer,
                                           preferFinish: suggestion.preferFinish == true) else { return }
        outing = suggestion
        currentID = suggestion.stopIDs.first
        pace = suggestion.pace
    }

    mutating func useFullRoute(pace: Pace) {
        outing = nil
        self.pace = pace
    }

    mutating func toggleSaved(_ id: String, in trail: Trail) {
        guard trail.spots.contains(where: { $0.id == id }) else { return }
        if saved.contains(id) {
            saved.removeAll { $0 == id }
        } else {
            saved.insert(id, at: 0)
        }
    }

    mutating func respond(_ response: Response?, at id: String, in trail: Trail) {
        guard let stop = trail.stop(id) else { return }
        switch response {
        case .choice(let choice):
            guard stop.question?.options.contains(where: { $0.id == choice }) == true
                    || stop.frames?.contains(where: { $0.id == choice }) == true
                    || stop.tastes.contains(where: { $0.id == choice }) else { return }
        case .revealed:
            guard stop.question != nil else { return }
        case .skipped:
            guard stop.question != nil || !stop.tastes.isEmpty else { return }
        case nil: break
        }
        responses[id] = response
    }

    @discardableResult
    mutating func checkIn(_ id: String, in trail: Trail, at date: Date) -> Bool {
        guard trail.stop(id) != nil, visits[id] == nil else { return false }
        visits[id] = Visit(date: date)
        if activeOuting(in: trail) == nil || outing?.stopIDs.contains(id) == false { outing = nil }
        currentID = next(in: trail, after: id)?.id ?? id
        return true
    }

    @discardableResult
    mutating func saveNote(_ text: String, at id: String) -> Bool {
        guard text.count <= Visit.noteLimit, visits[id] != nil else { return false }
        visits[id]?.note = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return true
    }

    mutating func undoCheckIn(_ id: String) {
        guard visits.removeValue(forKey: id) != nil else { return }
        if outing?.stopIDs.contains(id) == false { outing = nil }
        currentID = id
    }
}

struct Passport: Codable, Equatable, Sendable {
    static let version = 1
    let version: Int
    private(set) var trailID: String?
    private(set) var journeys: [String: Journey]
    var beijing: CityTrip?

    init() {
        version = Self.version
        journeys = [:]
    }

    func selected(in book: Guidebook) -> Trail {
        if let route = book.trail(trailID) { return route }
        if journeys[book.first.id] != nil && journeys[book.featured.id] == nil { return book.first }
        return book.featured
    }

    mutating func select(_ trailID: String, in book: Guidebook) {
        guard book.trail(trailID) != nil else { return }
        self.trailID = trailID
    }

    subscript(_ trail: Trail) -> Journey {
        get { journeys[trail.id] ?? Journey() }
        set { journeys[trail.id] = newValue }
    }
}
