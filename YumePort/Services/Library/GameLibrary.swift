import Foundation
import Observation

enum LibraryFailure: LocalizedError {
    case missingGameFolder
    case invalidGameFolder
    case missingGameEntry
    case invalidRuntime
    case gameAlreadyRunning
    case invalidCover

    var errorDescription: String? {
        switch self {
        case .missingGameFolder:
            AppLanguage.text("The game folder could not be found. Check that the drive is connected and the folder has not moved.")
        case .invalidGameFolder:
            AppLanguage.text("Choose a game folder, an XP3 archive, or startup.tjs.")
        case .missingGameEntry:
            AppLanguage.text("The selected game entry could not be found. Check the game folder for missing files.")
        case .invalidRuntime:
            AppLanguage.text("Choose an executable macOS KiriKiri runtime.")
        case .gameAlreadyRunning:
            AppLanguage.text("A game is already running.")
        case .invalidCover:
            AppLanguage.text("The selected file could not be opened as a cover image.")
        }
    }
}

@MainActor
@Observable
final class GameLibrary {
    private(set) var document = LibraryDocument()
    private(set) var activeSession: ActivePlaySession?
    var errorMessage: String?

    @ObservationIgnored private let storage: LibraryStorage
    @ObservationIgnored private let launcher = KRKRLauncher()
    private var canWrite = true

    init(storage: LibraryStorage = .applicationStorage()) {
        self.storage = storage
        do {
            document = try storage.load()
        } catch {
            canWrite = false
            errorMessage = AppLanguage.text("The local library could not be read. The saved data was left intact.")
        }
    }

    var games: [Game] {
        document.games.isEmpty ? Game.demos : document.games
    }

    var runtimeURL: URL? {
        if let path = document.runtimePath,
           FileManager.default.isExecutableFile(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        if let builtInRuntimeURL { return builtInRuntimeURL }
        for name in ["krkrsdl3", "krkrsdl2"] {
            if let bundled = Bundle.main.url(forAuxiliaryExecutable: name),
               FileManager.default.isExecutableFile(atPath: bundled.path) { return bundled }
            let installed = storage.directory.appendingPathComponent("Runtimes", isDirectory: true)
                .appendingPathComponent(name, isDirectory: true).appendingPathComponent(name)
            if FileManager.default.isExecutableFile(atPath: installed.path) { return installed }
        }
        return nil
    }

    var builtInRuntimeURL: URL? {
        let helper = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/KiriKiriRuntime.app", isDirectory: true)
        guard let executable = Bundle(url: helper)?.executableURL,
              FileManager.default.isExecutableFile(atPath: executable.path) else { return nil }
        return URL(fileURLWithPath: executable.path)
    }

    func useBuiltInRuntime() throws {
        guard document.runtimePath != nil else { return }
        var changed = document
        changed.runtimePath = nil
        try replaceDocument(changed)
    }

    private var runtimeLog: URL {
        storage.directory.appendingPathComponent("Logs", isDirectory: true).appendingPathComponent("KRKR.log")
    }

    var lastRuntimeLog: URL? {
        FileManager.default.fileExists(atPath: runtimeLog.path) ? runtimeLog : nil
    }

    @discardableResult
    func add(location: URL) throws -> Game {
        let item = location.standardizedFileURL.resolvingSymlinksInPath()
        let values = try item.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey])
        let isDirectory = values.isDirectory == true
        guard isDirectory || (values.isRegularFile == true && KRKRLauncher.isLaunchEntry(item)) else {
            throw LibraryFailure.invalidGameFolder
        }
        let folder = isDirectory ? item : item.deletingLastPathComponent()
        let files = try regularFiles(in: folder)
        let inferredEntry = KRKRLauncher.launchEntry(in: files)
        guard let entry = isDirectory ? inferredEntry : item else {
            throw LibraryFailure.invalidGameFolder
        }
        if let index = document.games.firstIndex(where: {
            $0.folderPath == folder.path && ($0.entryName ?? inferredEntry?.lastPathComponent) == entry.lastPathComponent
        }) {
            let existing = document.games[index]
            if let cover = GameCover.find(in: files), existing.coverName != cover {
                var changed = document
                changed.games[index].coverName = cover
                try replaceDocument(changed)
            }
            return document.games[index]
        }

        let title = isDirectory || entry == inferredEntry ? folder.lastPathComponent : entry.deletingPathExtension().lastPathComponent
        let game = Game(id: UUID(), title: title, folderPath: folder.path, coverName: GameCover.find(in: files),
                        demoArtwork: nil, demoSeconds: nil, entryName: isDirectory ? nil : entry.lastPathComponent)
        var changed = document
        changed.games.append(game)
        try replaceDocument(changed)
        return game
    }

    func setCover(_ image: URL, for game: Game) throws {
        guard let index = document.games.firstIndex(where: { $0.id == game.id }) else { return }
        let directory = storage.directory.appendingPathComponent("Covers", isDirectory: true)
        let destination = directory.appendingPathComponent("\(UUID().uuidString).jpg")
        let previousPath = document.games[index].customCoverPath
        try GameCover.save(image, to: destination)

        do {
            var changed = document
            changed.games[index].customCoverPath = destination.path
            try replaceDocument(changed)
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }

        if let previousPath {
            let previous = URL(fileURLWithPath: previousPath).standardizedFileURL
            if previous.deletingLastPathComponent().path == directory.standardizedFileURL.path {
                try? FileManager.default.removeItem(at: previous)
            }
        }
    }

    func updateDetails(for game: Game, title: String, notes: String) throws {
        guard let index = document.games.firstIndex(where: { $0.id == game.id }) else { return }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var changed = document
        changed.games[index].customTitle = name.isEmpty ? nil : name
        changed.games[index].notes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes
        guard changed.games[index] != document.games[index] else { return }
        try replaceDocument(changed)
    }

    func setRuntime(_ selection: URL) throws {
        let executable = Bundle(url: selection)?.executableURL ?? selection
        let path = executable.standardizedFileURL.path
        guard FileManager.default.isExecutableFile(atPath: path),
              (try? executable.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == false else {
            throw LibraryFailure.invalidRuntime
        }
        var changed = document
        changed.runtimePath = path
        try replaceDocument(changed)
    }

    func gameFolder(for game: Game) throws -> URL {
        guard let url = game.folderURL,
              (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
            throw LibraryFailure.missingGameFolder
        }
        return url
    }

    func play(_ game: Game) throws {
        let folder = try gameFolder(for: game)
        guard let runtimeURL else { throw LibraryFailure.invalidRuntime }
        guard activeSession == nil else { throw LibraryFailure.gameAlreadyRunning }
        let files = try regularFiles(in: folder)
        let entry: URL?
        if let name = game.entryName {
            entry = files.first { $0.lastPathComponent == name }
        } else {
            entry = KRKRLauncher.launchEntry(in: files)
        }
        guard let entry else { throw LibraryFailure.missingGameEntry }

        let session = ActivePlaySession(gameID: game.id)
        let coverCapture = runtimeURL == builtInRuntimeURL && game.coverURL == nil
            ? FileManager.default.temporaryDirectory.appendingPathComponent("YumePort-Cover-\(session.id).png")
            : nil
        try launcher.launch(executable: runtimeURL, gameFolder: folder, entry: entry, logURL: runtimeLog,
                            coverCapture: coverCapture) { [weak self] exit in
            defer {
                if let coverCapture { try? FileManager.default.removeItem(at: coverCapture) }
            }
            guard let self else { return }
            self.activeSession = nil
            let elapsed = exit.uptime - session.startUptime
            self.saveSession(session.record(seconds: elapsed))
            if exit.status != 0 {
                self.errorMessage = AppLanguage.text("The KiriKiri runtime exited with status \(exit.status). See the runtime log in Settings.")
            } else if let coverCapture,
                      FileManager.default.isReadableFile(atPath: coverCapture.path),
                      let currentGame = self.document.games.first(where: { $0.id == game.id }),
                      currentGame.coverURL == nil {
                try? self.setCover(coverCapture, for: currentGame)
            }
        }
        activeSession = session
    }

    func secondsPlayed(for game: Game) -> TimeInterval {
        if let demoSeconds = game.demoSeconds { return TimeInterval(demoSeconds) }
        if let activeSession, activeSession.gameID == game.id {
            return document.playtime(for: game.id, excluding: activeSession.id) + activeSession.elapsed
        }
        return document.playtime(for: game.id)
    }

    func checkpointPlaytime() {
        guard let activeSession else { return }
        saveSession(activeSession.record(seconds: activeSession.elapsed))
    }

    private func saveSession(_ session: PlaySession) {
        var changed = document
        changed.record(session)
        do {
            try replaceDocument(changed)
        } catch {
            document = changed
            errorMessage = error.localizedDescription
        }
    }

    private func regularFiles(in folder: URL) throws -> [URL] {
        let entries = try FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
        return try entries.filter { try $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true }
    }

    private func replaceDocument(_ changed: LibraryDocument) throws {
        guard canWrite else {
            throw CocoaError(.fileWriteNoPermission)
        }
        try storage.save(changed)
        document = changed
    }
}
