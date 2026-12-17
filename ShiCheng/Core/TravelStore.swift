import Foundation
import Observation

@MainActor
@Observable
final class TravelStore {
    enum NoteIssue: Error {
        case invalidEntry
    }

    enum StorageState: Equatable {
        case ready
        case unsaved
        case changedElsewhere
        case temporary
    }

    let guide: Guidebook
    let city: CityGuide
    private(set) var passport: Passport
    private(set) var storage: StorageState
    @ObservationIgnored private var file: PassportFile?

    init(guide: Guidebook, url: URL?, city: CityGuide? = nil) throws {
        self.guide = guide
        self.city = try city ?? CityGuide.bundled(trails: guide)
        if let url {
            var file = PassportFile(url: url)
            passport = try file.load()
            self.file = file
            storage = .ready
        } else {
            passport = Passport()
            storage = .temporary
        }
    }

    var trail: Trail { passport.selected(in: guide) }
    var journey: Journey { passport[trail] }
    var stop: Stop { journey.current(in: trail) }

    var trip: CityTrip { passport.beijing ?? CityTrip() }

    func updateTrip(_ change: (inout CityTrip) -> Void) {
        var draft = trip
        change(&draft)
        guard draft != trip, draft.isValid else { return }
        let used = draft.days.values.flatMap { $0 } + draft.favorites + Array(draft.visits.keys)
        guard used.allSatisfy({ city.place($0) != nil }) else { return }
        passport.beijing = draft
        save()
    }

    func selectTrail(_ id: String) {
        guard guide.trail(id) != nil, id != trail.id else { return }
        passport.select(id, in: guide)
        save()
    }

    func change(_ update: (inout Journey, Trail) -> Void) {
        var draft = journey
        update(&draft, trail)
        commit(draft, on: trail)
    }

    private func commit(_ draft: Journey, on route: Trail) {
        guard draft != passport[route] || route.id != trail.id else { return }
        if route.id != passport.trailID { passport.select(route.id, in: guide) }
        passport[route] = draft
        save()
    }

    func start(_ plan: Outing) {
        guard let target = guide.trail(plan.trailID) else { return }
        var draft = passport[target]
        draft.apply(plan, in: target)
        guard draft.activeOuting(in: target) == plan else { return }
        commit(draft, on: target)
    }

    func toggleFavorite(_ spot: Spot, on route: Trail) {
        guard let route = guide.trail(route.id),
              route.spots.contains(where: { $0.id == spot.id }) else { return }
        if passport.trailID == nil { passport.select(trail.id, in: guide) }
        passport[route].toggleSaved(spot.id, in: route)
        save()
    }

    func visitPlace(_ spot: Spot, on route: Trail? = nil) {
        guard let target = guide.resolve(route?.id, relativeTo: trail),
              let stop = target.stop(for: spot) else { return }
        var draft = passport[target]
        draft.select(stop.id, in: target)
        if stop.tastes.contains(where: { $0.id == spot.id }) {
            draft.respond(.choice(spot.id), at: stop.id, in: target)
        }
        commit(draft, on: target)
    }

    func commitNote(_ text: String, at id: String) throws {
        var candidate = passport
        guard candidate[trail].saveNote(text, at: id) else { throw NoteIssue.invalidEntry }
        try file?.save(candidate)
        passport = candidate
        if file != nil { storage = .ready }
    }

    func save() {
        guard file != nil else { return }
        do {
            try file?.save(passport)
            storage = .ready
        } catch PassportFile.Issue.fileChanged {
            storage = .changedElsewhere
        } catch {
            storage = .unsaved
        }
    }
}
