import Foundation

struct DayTotals: Identifiable, Equatable {
    let day: Day
    let kg: Double?
    let kcal: Int?
    var id: Day { day }
}

struct Trends {
    let days: [DayTotals]
    let previousWeek: [Double]
    var recentWeek: [Double] { days.suffix(7).compactMap(\.kg) }

    init(_ diary: Diary, through day: Day, count: Int) {
        let weights = Dictionary(uniqueKeysWithValues: diary.weights.map { ($0.day, $0.kg) })
        previousWeek = day.adding(-7).trailing(7).compactMap { weights[$0] }
        let intake = Dictionary(grouping: diary.meals, by: \.day)
        days = day.trailing(count).map {
            DayTotals(day: $0, kg: weights[$0], kcal: intake[$0].map { Nutrients($0).kcal })
        }
    }

    var weightDays: [DayTotals] { days.filter { $0.kg != nil } }
    var mealDays: [DayTotals] { days.filter { $0.kcal != nil } }

    var weightChange: Double? {
        let records = weightDays
        guard records.count >= 2, let first = records.first?.kg, let last = records.last?.kg else { return nil }
        return last - first
    }

    var meanWeight: Double? {
        let values = days.compactMap(\.kg)
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    var weeklyChange: Double? {
        let recent = recentWeek
        guard days.count >= 7, recent.count >= 2, previousWeek.count >= 2 else { return nil }
        let delta = recent.reduce(0, +) / Double(recent.count) - previousWeek.reduce(0, +) / Double(previousWeek.count)
        return (delta * 10).rounded() / 10
    }

    var meanIntake: Int? {
        let values = days.compactMap(\.kcal)
        return values.isEmpty ? nil : Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
    }
}
