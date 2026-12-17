import Combine
import Foundation

struct WellbeingJournal: Codable, Equatable {
    private(set) var version = 1
    private(set) var checkIns: [CheckIn] = []
    private(set) var assessments: [FitnessCheck] = []
    private var lifestyle: [LifestyleCheck]?
    var lifestyleChecks: [LifestyleCheck] { lifestyle ?? [] }

    enum Failure: Error { case invalid, unavailable }

    func validate() throws {
        let days = lifestyleChecks.map(\.day)
        guard (version == 1 && lifestyle == nil) || (version == 2 && lifestyle != nil),
              lifestyleChecks.allSatisfy(\.valid), days == days.sorted(by: >), Set(days).count == days.count,
              checkIns.allSatisfy({ $0.day.date != nil && $0.isValid }),
              assessments.allSatisfy({ $0.day.date != nil && $0.estimate != nil }),
              Set(checkIns.map(\.day)).count == checkIns.count,
              Set(assessments.map(\.day)).count == assessments.count,
              checkIns.map(\.day) == checkIns.map(\.day).sorted(by: >),
              assessments.map(\.day) == assessments.map(\.day).sorted(by: >)
        else { throw Failure.invalid }
    }

    mutating func put(_ entry: CheckIn) {
        removeCheckIn(on: entry.day)
        checkIns.append(entry)
        checkIns.sort { $0.day > $1.day }
    }

    mutating func put(_ entry: FitnessCheck) {
        removeAssessment(on: entry.day)
        assessments.append(entry)
        assessments.sort { $0.day > $1.day }
    }

    mutating func put(_ entry: LifestyleCheck) {
        version = 2
        lifestyle = (lifestyleChecks.filter { $0.day != entry.day } + [entry]).sorted { $0.day > $1.day }
    }

    mutating func removeLifestyle(on day: LocalDay) {
        lifestyle?.removeAll { $0.day == day }
    }

    mutating func removeCheckIn(on day: LocalDay) {
        checkIns.removeAll { $0.day == day }
    }

    mutating func removeAssessment(on day: LocalDay) {
        assessments.removeAll { $0.day == day }
    }
}

@MainActor
final class WellbeingStore: ObservableObject {
    @Published private(set) var journal = WellbeingJournal()
    @Published private(set) var ready = false
    @Published private(set) var busy = false
    @Published private(set) var loadFailed = false
    private let folder: URL

    init(folder: URL = URL.applicationSupportDirectory.appending(path: "VigorWellbeing", directoryHint: .isDirectory)) {
        self.folder = folder
    }

    func open() async {
        guard !busy, !ready else { return }
        busy = true
        defer { busy = false }
        do {
            journal = try await Self.read(from: folder)
            loadFailed = false
            ready = true
        } catch {
            loadFailed = true
        }
    }

    func update(_ edit: (inout WellbeingJournal) -> Void) async throws {
        guard ready, !busy else { throw WellbeingJournal.Failure.unavailable }
        busy = true
        defer { busy = false }
        var next = journal
        edit(&next)
        try await Self.write(next, in: folder)
        journal = next
    }

    private nonisolated static func read(from folder: URL) async throws -> WellbeingJournal {
        let data: Data
        do {
            data = try Data(contentsOf: folder.appending(path: "journal.json"))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return WellbeingJournal()
        }
        let journal = try JSONDecoder().decode(WellbeingJournal.self, from: data)
        try journal.validate()
        return journal
    }

    private nonisolated static func write(_ journal: WellbeingJournal, in directory: URL) async throws {
        try journal.validate()
        let data = try JSONEncoder().encode(journal)
        var folder = directory
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete]
        )
        var properties = URLResourceValues()
        properties.isExcludedFromBackup = true
        try folder.setResourceValues(properties)
        try data.write(to: folder.appending(path: "journal.json"), options: [.atomic, .completeFileProtection])
    }
}
