import Foundation

struct PassportFile {
    enum Issue: Error, Equatable {
        case newerVersion, unreadable, fileChanged, notLoaded
    }

    private struct Header: Decodable {
        let version: Int
    }

    let url: URL
    private var loaded = false
    private var original: Data?

    init(url: URL) {
        self.url = url
    }

    mutating func load() throws -> Passport {
        loaded = false
        let data = try read()
        var passport = Passport()
        if let data {
            let decoder = JSONDecoder()
            guard let header = try? decoder.decode(Header.self, from: data) else { throw Issue.unreadable }
            guard header.version <= Passport.version else { throw Issue.newerVersion }
            guard header.version == Passport.version,
                  let saved = try? decoder.decode(Passport.self, from: data),
                  saved.beijing?.isValid != false else { throw Issue.unreadable }
            passport = saved
        }
        original = data
        loaded = true
        return passport
    }

    mutating func save(_ passport: Passport) throws {
        guard loaded else { throw Issue.notLoaded }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(passport)
        guard try read() == original else { throw Issue.fileChanged }
        guard data != original else { return }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: url, options: .atomic)
        #endif
        original = data
    }

    private func read() throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }
}
