import Foundation

struct CityTrip: Codable, Equatable, Sendable {
    static let range = 1...7

    static var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? value.timeZone
        return value
    }

    private(set) var start: Date?
    private(set) var current = 1
    private(set) var days: [Int: [String]] = [:]
    private(set) var favorites: [String] = []
    private(set) var visits: [String: Date] = [:]
    private(set) var reviewed: Set<String> = []

    var isValid: Bool {
        let ids = days.values.flatMap { $0 }
        return Self.range.contains(current) && days.keys.allSatisfy(Self.range.contains)
            && Set(ids).count == ids.count && reviewed.isSubset(of: Set(ids))
            && Set(favorites).count == favorites.count
    }

    var count: Int { days.values.reduce(0) { $0 + $1.count } }
    var currentIDs: [String] { days[current] ?? [] }

    func day(of id: String) -> Int? {
        days.first { $0.value.contains(id) }?.key
    }

    func date(_ day: Int) -> Date? {
        guard let start, Self.range.contains(day) else { return nil }
        return Self.calendar.date(byAdding: .day, value: day - 1, to: start)
    }

    static func label(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        let weekday = ["日", "一", "二", "三", "四", "五", "六"][(parts.weekday ?? 1) - 1]
        return "\(parts.year ?? 0) 年 \(parts.month ?? 0) 月 \(parts.day ?? 0) 日 · 周\(weekday)"
    }

    mutating func setStart(_ date: Date?) {
        let updated = date.map { Self.calendar.startOfDay(for: $0) }
        guard updated != start else { return }
        start = updated
        reviewed.removeAll()
    }

    mutating func select(_ day: Int) {
        guard Self.range.contains(day) else { return }
        current = day
    }

    mutating func toggleFavorite(_ id: String) {
        if favorites.contains(id) { favorites.removeAll { $0 == id } }
        else { favorites.insert(id, at: 0) }
    }

    mutating func toggleVisit(_ id: String, at date: Date = Date()) {
        visits[id] = visits[id] == nil ? date : nil
    }

    mutating func toggleReview(_ id: String) {
        guard day(of: id) != nil else { return }
        if !reviewed.insert(id).inserted { reviewed.remove(id) }
    }

    @discardableResult
    mutating func append(_ ids: [String], to day: Int) -> Int {
        guard Self.range.contains(day) else { return 0 }
        var used = Set(days.values.flatMap { $0 })
        let added = ids.filter { !$0.isEmpty && used.insert($0).inserted }
        guard !added.isEmpty else { return 0 }
        days[day, default: []].append(contentsOf: added)
        current = day
        return added.count
    }

    mutating func remove(_ id: String) {
        guard let old = day(of: id) else { return }
        days[old]?.removeAll { $0 == id }
        reviewed.remove(id)
    }

    mutating func move(_ id: String, to otherDay: Int) {
        guard let old = day(of: id), Self.range.contains(otherDay), old != otherDay else { return }
        remove(id)
        append([id], to: otherDay)
    }

    func replacements(for item: Destination, in book: CityGuide) -> [Destination] {
        guard day(of: item.id) != nil else { return [] }
        let options: [String]
        if let advice = item.ticket {
            options = [advice.alternative] + advice.nearby.filter { $0 != advice.alternative }
        } else {
            options = book.areas.first { $0.name == item.district }?.picks ?? []
        }
        return book.items(options.filter { day(of: $0) == nil })
    }

    @discardableResult
    mutating func replace(_ id: String, with other: String, in book: CityGuide) -> Bool {
        guard let item = book.place(id), let day = day(of: id),
              let index = days[day]?.firstIndex(of: id),
              replacements(for: item, in: book).contains(where: { $0.id == other }) else { return false }
        days[day]?[index] = other
        reviewed.remove(id)
        return true
    }

    mutating func shift(_ id: String, by step: Int) {
        guard step == 1 || step == -1, let index = currentIDs.firstIndex(of: id),
              currentIDs.indices.contains(index + step) else { return }
        days[current]?.swapAt(index, index + step)
    }

    func summary(in book: CityGuide) -> String {
        var lines = ["拾城 · 北京行程"]
        for day in Self.range {
            let stops = book.items(days[day] ?? [])
            guard !stops.isEmpty else { continue }
            let when = date(day).map { "  " + Self.label($0) } ?? ""
            lines.append("\n第 \(day) 天\(when)")
            for (index, item) in stops.enumerated() {
                if index > 0, let leg = book.transfer(from: stops[index - 1], to: item) {
                    lines.append("途中 · " + leg.tip)
                }
                lines.append("\(index + 1). \(item.name)（\(item.district) · 约 \(item.duration)）")
                if let notice = item.notice, notice.affects(date(day)) {
                    lines.append(notice.detail)
                }
                if let advice = item.ticket {
                    let info = [advice.mode, advice.channel, advice.bookingWindow, advice.closureNote]
                    lines.append(info.compactMap { $0 }.joined(separator: " · "))
                } else {
                    lines.append(item.mode + " · 请先核对开放和入场要求")
                }
            }
        }
        lines.append("\n停留时间为估算，未计交通和排队。门票请在官方渠道另行确认。")
        return lines.joined(separator: "\n")
    }

    func caution(in book: CityGuide) -> String? {
        let stops = book.items(currentIDs)
        let minutes = stops.reduce(0) { $0 + $1.minutes }
        if minutes > 420 && stops.count > 1 { return "仅游览就超过 7 小时，建议移一站到另一天。" }
        if stops.count > 1, stops.contains(where: { $0.minutes >= 360 }) { return "大型乐园或远郊长线适合留一整天，其他地点可移到另一天。" }
        for (from, to) in zip(stops, stops.dropFirst()) where from.district != to.district {
            if book.transfer(from: from, to: to)?.mode != .walking {
                return "这天会跨区，先查两站之间的实际车程。"
            }
        }
        return nil
    }

    struct BookingCheck: Identifiable {
        let item: Destination
        let day: Int
        let release: Date?
        let conflict: Bool
        let message: String
        var id: String { item.id }
    }

    func bookingChecks(in book: CityGuide, now: Date = Date()) -> [BookingCheck] {
        guard start != nil else { return [] }
        var checks: [BookingCheck] = []
        let today = Self.calendar.startOfDay(for: now)
        for day in Self.range {
            guard let visit = date(day), visit >= today else { continue }
            for item in book.items(days[day] ?? []) where !reviewed.contains(item.id) {
                if let check = bookingCheck(item, on: day, now: now) { checks.append(check) }
            }
        }
        return checks.sorted { lhs, rhs in
            if lhs.conflict != rhs.conflict { return lhs.conflict }
            if lhs.conflict && lhs.day != rhs.day { return lhs.day < rhs.day }
            let first = lhs.release ?? .distantFuture
            let second = rhs.release ?? .distantFuture
            if first != second { return first < second }
            return (lhs.item.ticket?.time ?? "") < (rhs.item.ticket?.time ?? "")
        }
    }

    func reminder(_ item: Destination, on day: Int, now: Date = Date()) -> String? {
        if date(day) == nil, let update = item.notice, update.affects(nil) { return update.title }
        return bookingCheck(item, on: day, now: now)?.message
    }

    static func bookingNote(_ item: Destination, visit: Date, now: Date = Date()) -> String {
        let date = calendar.startOfDay(for: visit)
        guard date >= calendar.startOfDay(for: now) else { return "参观日已过，请重新选一天。" }
        return check(item, date: date, day: 1, now: now)?.message ?? "请向场馆核实开放和预约要求。"
    }

    private func bookingCheck(_ item: Destination, on day: Int, now: Date) -> BookingCheck? {
        guard let date = date(day) else { return nil }
        return Self.check(item, date: date, day: day, now: now)
    }

    private static func check(_ item: Destination, date: Date, day: Int, now: Date) -> BookingCheck? {
        let calendar = Self.calendar
        let today = calendar.startOfDay(for: now)
        let weekday = calendar.component(.weekday, from: date)
        let advice = item.ticket
        var notes: [String] = []
        let affected = item.notice?.affects(date) == true
        if affected, let update = item.notice { notes.append(update.title) }
        let weekly = advice?.closed.map { abs($0) + 1 == weekday } ?? false
        if weekly, let warning = advice?.closureNote {
            notes.append(warning + "，节假日及调休另查")
        }
        var release: Date?
        if let lead = advice?.lead, date >= today {
            release = calendar.date(byAdding: .day, value: -lead, to: date)
        }
        let restriction = date == today ? advice?.sameDay : nil
        if let restriction {
            notes.append(restriction)
        } else if let release {
            let clock = advice?.time.map { " " + $0 } ?? ""
            if release < today {
                notes.append("已到参考预约期，请查余票")
            } else {
                notes.append(Self.label(release) + clock + " 起查票")
            }
        } else if item.has("需预约"), date >= today {
            notes.append("放票时间请向场馆核实")
        }
        guard !notes.isEmpty else { return nil }
        return BookingCheck(item: item, day: day, release: release, conflict: affected || weekly || restriction != nil, message: notes.joined(separator: "。"))
    }
}
