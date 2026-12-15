import Foundation

struct LibraryDocument: Codable, Equatable {
    var games: [Game] = []
    var sessions: [PlaySession] = []
    var runtimePath: String?
    var winePath: String?

    func playtime(for gameID: UUID, excluding sessionID: UUID? = nil) -> TimeInterval {
        sessions.reduce(0) { total, session in
            guard session.gameID == gameID, session.id != sessionID else { return total }
            return total + session.seconds
        }
    }

    mutating func record(_ session: PlaySession) {
        if let existing = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[existing] = session
        } else {
            sessions.append(session)
        }
    }
}

struct LibraryStorage {
    let directory: URL

    static func applicationStorage() -> LibraryStorage {
        if let path = ProcessInfo.processInfo.environment["YUMEPORT_DATA_DIRECTORY"], !path.isEmpty {
            return LibraryStorage(directory: URL(fileURLWithPath: path, isDirectory: true))
        }
        let base = URL.applicationSupportDirectory
        return LibraryStorage(directory: base.appendingPathComponent("YumePort", isDirectory: true))
    }

    private var documentURL: URL {
        directory.appendingPathComponent("library.json")
    }

    func load() throws -> LibraryDocument {
        do {
            let data = try Data(contentsOf: documentURL)
            let decoder = JSONDecoder()
            struct Index: Decodable {
                struct Entry: Decodable { let backend: String? }
                let games: [Entry]
            }
            let entries = try decoder.decode(Index.self, from: data).games
            var document = try decoder.decode(LibraryDocument.self, from: data)
            // Keep an exact local copy before saving a library from a multi-engine build.
            if entries.contains(where: { $0.backend != nil }) {
                let backup = directory.appendingPathComponent("library-before-krkr-only.json")
                if !FileManager.default.fileExists(atPath: backup.path) {
                    try data.write(to: backup, options: .withoutOverwriting)
                }
                document.games = zip(document.games, entries).compactMap { game, entry in
                    entry.backend == nil || entry.backend == "kirikiri" || (game.isWindowsGame && !game.isDemo) ? game : nil
                }
            }
            return document
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return LibraryDocument()
        }
    }

    func save(_ document: LibraryDocument) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(document).write(to: documentURL, options: .atomic)
    }
}
