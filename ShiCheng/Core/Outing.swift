import Foundation

struct Outing: Codable, Equatable, Sendable {
    let trailID: String
    let stopIDs: [String]
    let pace: Pace
    let budget: Int
    let buffer: Int
    var preferFinish: Bool? = nil

    private static func upcoming(in trail: Trail, journey: Journey) -> [Stop] {
        let unvisited = trail.stops.filter { journey.visits[$0.id] == nil }
        let start = unvisited.firstIndex { $0.id == journey.currentID } ?? 0
        return Array(unvisited.dropFirst(start))
    }

    static func suggest(in trail: Trail, journey: Journey, budget: Int, buffer: Int,
                        preferFinish: Bool = false) -> Self? {
        guard (15...240).contains(budget), [0, 15].contains(buffer), budget > buffer else { return nil }
        let upcoming = upcoming(in: trail, journey: journey)
        let route = preferFinish ? Array(upcoming.reversed()) : upcoming
        var best: Self?
        for pace in Pace.allCases.reversed() {
            var minutes = 0
            var ids: [String] = []
            for stop in route {
                minutes += pace.minutes(at: stop)
                if minutes > budget - buffer { break }
                ids.append(stop.id)
            }
            if ids.count > (best?.stopIDs.count ?? 0) {
                if preferFinish { ids.reverse() }
                best = Self(trailID: trail.id, stopIDs: ids, pace: pace, budget: budget, buffer: buffer,
                            preferFinish: preferFinish ? true : nil)
            }
        }
        return best
    }

    func valid(for trail: Trail) -> Bool {
        guard trailID == trail.id, !stopIDs.isEmpty, (15...240).contains(budget),
              [0, 15].contains(buffer), buffer < budget,
              trail.stops.filter({ stopIDs.contains($0.id) }).map(\.id) == stopIDs else { return false }
        return minutes(in: trail) <= budget - buffer
    }

    func stops(in trail: Trail, excluding journey: Journey = Journey()) -> [Stop] {
        guard trail.id == trailID else { return [] }
        return trail.stops.filter { stopIDs.contains($0.id) && journey.visits[$0.id] == nil }
    }

    func minutes(in trail: Trail, excluding journey: Journey = Journey()) -> Int {
        stops(in: trail, excluding: journey).reduce(0) { $0 + pace.minutes(at: $1) }
    }

    func budgetLeft(in trail: Trail, journey: Journey) -> Int {
        max(15, budget - minutes(in: trail) + minutes(in: trail, excluding: journey))
    }

    func isLast(_ id: String, in trail: Trail, journey: Journey) -> Bool {
        stops(in: trail, excluding: journey).map(\.id) == [id]
    }
}

struct RoutePlaces: Identifiable, Sendable {
    let trail: Trail
    let places: [Spot]

    var id: String { trail.id }
}

extension Guidebook {
    func directory(in cityID: String, query: String, category: Category?) -> [RoutePlaces] {
        routes(in: cityID).compactMap { route in
            let places = route.search(query, category: category)
            return places.isEmpty ? nil : RoutePlaces(trail: route, places: places)
        }
    }

    func favorites(in passport: Passport) -> [RoutePlaces] {
        trails.compactMap { route in
            let places = passport[route].favorites(in: route)
            return places.isEmpty ? nil : RoutePlaces(trail: route, places: places)
        }
    }
}

extension Passport {
    func completed(in trails: [Trail]) -> Int {
        trails.filter { self[$0].isComplete($0) }.count
    }
}
