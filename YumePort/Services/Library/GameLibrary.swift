import Foundation
import Observation

enum LibraryFailure: LocalizedError {
    case missingGameFolder
    case invalidGameFolder
    case missingGameEntry
    case invalidRuntime
    case gameAlreadyRunning
    case invalidCover
    case chooseWindowsExecutable
    case missingHitodeRuntime
    case gameEntryAlreadyImported

    var errorDescription: String? {
        switch self {
        case .missingGameFolder:
            AppLanguage.text("The game folder could not be found. Check that the drive is connected and the folder has not moved.")
        case .invalidGameFolder:
            AppLanguage.text("Choose a game folder, an XP3 archive, startup.tjs, or a Windows executable.")
        case .missingGameEntry:
            AppLanguage.text("The selected game entry could not be found. Check the game folder for missing files.")
        case .invalidRuntime:
            AppLanguage.text("Choose an executable macOS KiriKiri runtime.")
        case .gameAlreadyRunning:
            AppLanguage.text("A game is already running.")
        case .invalidCover:
            AppLanguage.text("The selected file could not be opened as a cover image.")
        case .chooseWindowsExecutable:
            AppLanguage.text("This folder has several Windows executables. Choose the one that starts the game.")
        case .missingHitodeRuntime:
            AppLanguage.text("Set up the Hitode runner and its Wine distribution in Settings to play Windows games.")
        case .gameEntryAlreadyImported:
            AppLanguage.text("This game entry already belongs to another library item.")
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
    @ObservationIgnored private let launcher = RuntimeProcess()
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
        let visible = document.games.filter { $0.archivedFromLibrary != true }
        return visible.isEmpty ? Game.demos : visible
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

    var lastHitodeRuntimeLog: URL? { readableFile(at: logURL(for: .hitode)) }

    var saveBackupStorage: URL { storage.directory }

    func setHitodeRuntime(runner: URL, wine: URL) throws {
        var changed = document
        changed.hitodeRuntime = try HitodeRuntimeSelection(runner: runner, wine: wine)
        try replaceDocument(changed)
    }

    func updateHitodeSettings(_ settings: HitodeGameSettings, for game: Game) throws {
        try HitodeLauncher.validate(settings)
        try editGame(game) { $0.hitodeSettings = settings }
    }

    func setSaveFolder(_ folder: URL, for game: Game) throws {
        let valid = try GameSaveBackups.validateFolder(folder, storageDirectory: storage.directory, gameFolder: game.folderURL,
                                                       managedGameData: managedSaveRoot(for: game))
        try editGame(game) { $0.saveFolderPath = valid.path }
    }

    func managedSaveRoot(for game: Game) -> URL? {
        guard game.launchBackend == .hitode else { return nil }
        return hitodeDirectory(for: game).appendingPathComponent("Prefix", isDirectory: true)
    }

    func toggleFavorite(_ game: Game) throws {
        try editGame(game) { $0.favorite = $0.favorite != true }
    }

    func removeFromLibrary(_ game: Game) throws {
        guard activeSession?.gameID != game.id else { throw LibraryFailure.gameAlreadyRunning }
        try editGame(game) { $0.archivedFromLibrary = true }
    }

    func lastPlayed(for game: Game) -> Date? {
        if let activeSession, activeSession.gameID == game.id { return activeSession.startedAt }
        return document.sessions.lazy.filter { $0.gameID == game.id }.map(\.startedAt).max()
    }

    func hitodeReport(for game: Game) -> URL? {
        readableFile(at: hitodeDirectory(for: game).appendingPathComponent("Report.json"))
    }

    func importedEntries() -> Set<URL> {
        Set(document.games.compactMap { game in
            guard game.archivedFromLibrary != true, let folder = game.folderURL else { return nil }
            if let name = game.entryName {
                return folder.appendingPathComponent(name).standardizedFileURL.resolvingSymlinksInPath()
            }
            return (try? launchEntry(for: game, in: regularFiles(in: folder)))?
                .standardizedFileURL.resolvingSymlinksInPath()
        })
    }

    @discardableResult
    func add(location: URL) throws -> Game {
        let item = location.standardizedFileURL.resolvingSymlinksInPath()
        let values = try item.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey])
        let isDirectory = values.isDirectory == true
        let isWindowsFile = item.pathExtension.lowercased() == "exe"
        guard isDirectory || (values.isRegularFile == true && (isWindowsFile || KRKRLauncher.isLaunchEntry(item))) else {
            throw LibraryFailure.invalidGameFolder
        }

        let folder = isDirectory ? item : item.deletingLastPathComponent()
        let files = try regularFiles(in: folder)
        let inferredKiriKiri = KRKRLauncher.launchEntry(in: files)
        let backend: GameBackend
        let entry: URL
        if isWindowsFile && !isDirectory {
            try HitodeLauncher.validateLaunchEntry(item)
            entry = item
            backend = .hitode
        } else if !isDirectory {
            entry = item
            backend = .kirikiri
        } else if let inferredKiriKiri {
            entry = inferredKiriKiri
            backend = .kirikiri
        } else {
            let candidates = files.filter(HitodeLauncher.isLaunchEntry)
            guard candidates.count <= 1 else { throw LibraryFailure.chooseWindowsExecutable }
            guard let candidate = candidates.first else { throw LibraryFailure.invalidGameFolder }
            entry = candidate
            backend = .hitode
        }

        if let index = document.games.firstIndex(where: {
            $0.folderPath == folder.path && $0.launchBackend == backend &&
                ($0.entryName ?? inferredKiriKiri?.lastPathComponent) == entry.lastPathComponent
        }) {
            var changed = document
            changed.games[index].archivedFromLibrary = nil
            if let cover = GameCover.find(in: files) { changed.games[index].coverName = cover }
            if changed != document { try replaceDocument(changed) }
            return document.games[index]
        }

        let title = isDirectory || entry == inferredKiriKiri
            ? folder.lastPathComponent : entry.deletingPathExtension().lastPathComponent
        let entryName = isDirectory && backend == .kirikiri ? nil : entry.lastPathComponent
        let game = Game(id: UUID(), title: title, folderPath: folder.path, coverName: GameCover.find(in: files),
                        demoArtwork: nil, demoSeconds: nil, entryName: entryName,
                        backend: backend == .hitode ? backend : nil)
        var changed = document
        changed.games.append(game)
        try replaceDocument(changed)
        return game
    }

    func relink(_ game: Game, to selectedFolder: URL) throws {
        guard activeSession?.gameID != game.id else { throw LibraryFailure.gameAlreadyRunning }
        let folder = selectedFolder.standardizedFileURL.resolvingSymlinksInPath()
        let files = try regularFiles(in: folder)
        let entry = try launchEntry(for: game, in: files)
        let inferred = KRKRLauncher.launchEntry(in: files)
        guard !document.games.contains(where: {
            $0.id != game.id && $0.folderPath == folder.path && $0.launchBackend == game.launchBackend &&
                ($0.entryName ?? inferred?.lastPathComponent) == entry.lastPathComponent
        }) else {
            throw LibraryFailure.gameEntryAlreadyImported
        }
        try editGame(game) {
            $0.folderPath = folder.path
            $0.coverName = GameCover.find(in: files)
            if let path = $0.saveFolderPath {
                let previous = game.folderPath.map { $0 + "/" }
                if let previous, path.hasPrefix(previous) {
                    let replacement = folder.appendingPathComponent(String(path.dropFirst(previous.count)))
                    $0.saveFolderPath = replacement.path
                }
            }
        }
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

    func setVNDBMetadata(_ metadata: VNDBMetadata?, coverData: Data? = nil, for game: Game) throws {
        guard let current = document.games.first(where: { $0.id == game.id }) else { return }
        let previous = current.vndb?.cachedCoverPath
        let directory = storage.directory.appendingPathComponent("VNDBCovers", isDirectory: true)
        var linked = metadata
        var newCover: URL?
        if let coverData, linked != nil {
            let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: temporary) }
            try coverData.write(to: temporary, options: .atomic)
            let destination = directory.appendingPathComponent("\(UUID().uuidString).jpg")
            try GameCover.save(temporary, to: destination)
            linked?.cachedCoverPath = destination.path
            newCover = destination
        } else if linked?.id == current.vndb?.id,
                  let image = linked?.image, image.sexual < 1, image.thumbnail == current.vndb?.image?.thumbnail,
                  let previous, FileManager.default.isReadableFile(atPath: previous) {
            linked?.cachedCoverPath = previous
        } else {
            linked?.cachedCoverPath = nil
        }

        do {
            try editGame(current) { $0.vndb = linked }
        } catch {
            if let newCover { try? FileManager.default.removeItem(at: newCover) }
            throw error
        }
        if let previous, previous != linked?.cachedCoverPath {
            let oldCover = URL(fileURLWithPath: previous).standardizedFileURL
            if oldCover.deletingLastPathComponent() == directory.standardizedFileURL {
                try? FileManager.default.removeItem(at: oldCover)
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

    func play(_ selection: Game) throws {
        guard activeSession == nil else { throw LibraryFailure.gameAlreadyRunning }
        guard let game = document.games.first(where: { $0.id == selection.id && $0.archivedFromLibrary != true }) else {
            throw LibraryFailure.missingGameEntry
        }
        let folder = try gameFolder(for: game)
        let entry = try launchEntry(for: game, in: regularFiles(in: folder))

        let session = ActivePlaySession(gameID: game.id)
        let executable: URL
        let arguments: [String]
        let coverCapture: URL?
        switch game.launchBackend {
        case .kirikiri:
            guard let runtimeURL else { throw LibraryFailure.invalidRuntime }
            executable = runtimeURL
            coverCapture = runtimeURL == builtInRuntimeURL && game.coverURL == nil
                ? FileManager.default.temporaryDirectory.appendingPathComponent("YumePort-Cover-\(session.id).png")
                : nil
            arguments = KRKRLauncher.arguments(for: entry, in: folder, coverCapture: coverCapture)
        case .hitode:
            guard HitodeRuntimeSelection.supportsHost else { throw HitodeFailure.appleSiliconRequired }
            guard let runtime = document.hitodeRuntime else { throw LibraryFailure.missingHitodeRuntime }
            executable = runtime.runnerURL
            coverCapture = nil
            let directory = hitodeDirectory(for: game)
            let data = directory.appendingPathComponent("Data", isDirectory: true)
            let report = directory.appendingPathComponent("Report.json")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            arguments = try HitodeLauncher.arguments(for: entry, runtime: runtime, settings: game.hitodeSettings ?? .init(),
                                                     dataDirectory: data, report: report)
            if FileManager.default.fileExists(atPath: report.path) {
                try FileManager.default.removeItem(at: report)
            }
        }

        try launcher.launch(executable: executable, gameFolder: folder, arguments: arguments,
                            logURL: logURL(for: game.launchBackend)) { [weak self] exit in
            defer {
                if let coverCapture { try? FileManager.default.removeItem(at: coverCapture) }
            }
            guard let self else { return }
            self.activeSession = nil
            let elapsed = exit.uptime - session.startUptime
            self.saveSession(session.record(seconds: elapsed))
            if exit.status != 0 {
                self.errorMessage = game.launchBackend == .hitode
                    ? AppLanguage.text("The Hitode runner exited with status \(exit.status). See the Windows runtime log in Settings.")
                    : AppLanguage.text("The KiriKiri runtime exited with status \(exit.status). See the runtime log in Settings.")
            } else if let coverCapture,
                      FileManager.default.isReadableFile(atPath: coverCapture.path),
                      let currentGame = self.document.games.first(where: { $0.id == game.id }),
                      currentGame.coverURL == nil {
                try? self.setCover(coverCapture, for: currentGame)
            }
        }
        activeSession = session
    }

    private func logURL(for backend: GameBackend) -> URL {
        switch backend {
        case .kirikiri: runtimeLog
        case .hitode: storage.directory.appendingPathComponent("Logs", isDirectory: true).appendingPathComponent("Hitode.log")
        }
    }

    private func hitodeDirectory(for game: Game) -> URL {
        storage.directory.appendingPathComponent("Windows Games", isDirectory: true)
            .appendingPathComponent(game.id.uuidString, isDirectory: true)
    }

    private func readableFile(at url: URL) -> URL? {
        FileManager.default.isReadableFile(atPath: url.path) ? url : nil
    }

    private func launchEntry(for game: Game, in files: [URL]) throws -> URL {
        let entry: URL?
        if let name = game.entryName {
            entry = files.first { $0.lastPathComponent == name }
        } else {
            entry = KRKRLauncher.launchEntry(in: files)
        }
        guard let entry else { throw LibraryFailure.missingGameEntry }
        if game.launchBackend == .hitode { try HitodeLauncher.validateLaunchEntry(entry) }
        return entry
    }

    private func editGame(_ game: Game, change: (inout Game) -> Void) throws {
        guard let index = document.games.firstIndex(where: { $0.id == game.id }) else { return }
        var changed = document
        change(&changed.games[index])
        if changed != document { try replaceDocument(changed) }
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
