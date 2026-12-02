import Foundation

enum GameBackend: String, Codable, Sendable {
    case kirikiri
    case hitode
}

struct Game: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let title: String
    var folderPath: String?
    var coverName: String?
    let demoArtwork: String?
    let demoSeconds: Int?
    let entryName: String?
    var customCoverPath: String?
    var customTitle: String?
    var notes: String?
    var backend: GameBackend?
    var hitodeSettings: HitodeGameSettings?
    var vndb: VNDBMetadata?
    var saveFolderPath: String?
    var favorite: Bool?
    var archivedFromLibrary: Bool?

    var launchBackend: GameBackend { backend ?? .kirikiri }

    var isDemo: Bool { folderPath == nil }
    var displayTitle: String { customTitle ?? title }
    var searchText: String {
        ([title, customTitle, notes, vndb?.title, vndb?.alternateTitle].compactMap { $0 } + (vndb?.aliases ?? []))
            .joined(separator: "\n")
    }

    var folderURL: URL? {
        folderPath.map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    var coverURL: URL? {
        if let customCoverPath, FileManager.default.isReadableFile(atPath: customCoverPath) {
            return URL(fileURLWithPath: customCoverPath)
        }
        if let path = vndb?.cachedCoverPath, FileManager.default.isReadableFile(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        guard let folderURL, let coverName else { return nil }
        let cover = folderURL.appendingPathComponent(coverName)
        return FileManager.default.isReadableFile(atPath: cover.path) ? cover : nil
    }

    static let demos: [Game] = [
        demo("Evening Tide", artwork: "EveningTide", seconds: 46_080),
        demo("Snowbound Tracks", artwork: "SnowboundTracks", seconds: 7_440),
        demo("Cedar Lane", artwork: "CedarLane", seconds: 12_960),
        demo("Rainy Canal", artwork: "RainyCanal", seconds: 0),
        demo("Harbor Lantern", artwork: "HarborLantern", seconds: 3_660)
    ]

    private static func demo(_ title: String, artwork: String, seconds: Int) -> Game {
        Game(id: UUID(), title: title, folderPath: nil, coverName: nil, demoArtwork: artwork, demoSeconds: seconds, entryName: nil)
    }
}
