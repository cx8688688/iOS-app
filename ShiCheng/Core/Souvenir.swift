import Foundation

struct Invitation: Equatable, Sendable {
    struct Leg: Equatable, Identifiable, Sendable {
        let id: String
        let title: String
        let minutes: Int
        let image: String
        let caption: String
    }

    let city: String
    let title: String
    let theme: String
    let cover: String
    let legs: [Leg]
    var minutes: Int { legs.reduce(0) { $0 + $1.minutes } }

    init(trail: Trail, pace: Pace, outing: Outing?) {
        city = trail.city
        title = trail.title
        theme = trail.theme.title
        cover = trail.cover
        let plan = outing.flatMap { $0.valid(for: trail) && $0.pace == pace ? $0 : nil }
        legs = (plan?.stops(in: trail) ?? trail.stops).map { stop in
            Leg(id: stop.id, title: stop.site.name, minutes: pace.minutes(at: stop),
                image: stop.site.image, caption: stop.site.caption)
        }
    }
}

struct Souvenir: Equatable, Sendable {
    let city: String
    let wordmark: String
    let title: String
    let badge: String
    let badgeName: String
    let cover: String
    let stops: [String]
    let tastes: [String]
    let line: String

    init?(trail: Trail, journey: Journey) {
        guard journey.isComplete(trail) else { return nil }
        city = trail.city
        wordmark = trail.wordmark.joined()
        title = trail.title
        badge = trail.badge
        badgeName = trail.badgeTitle
        cover = trail.cover
        stops = trail.stops.map(\.shortName)
        tastes = trail.stops.compactMap { journey.taste(at: $0)?.name }
        switch trail.theme {
        case .classic: line = "一座钟，两座塔，一段慢下来的下午"
        case .photo: line = "沿着光走，把一尾金鱼装进镜头"
        case .taste: line = "循着粽叶香，走到一碗热汤前"
        }
    }
}
