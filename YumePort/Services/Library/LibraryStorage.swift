import Foundation

struct LibraryDocument: Codable, Equatable {
    var games: [Game] = []
    var sessions: [PlaySession] = []
    var runtimePath: String?
    var hitodeRuntime: HitodeRuntimeSelection?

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
            return try JSONDecoder().decode(LibraryDocument.self, from: Data(contentsOf: documentURL))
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
