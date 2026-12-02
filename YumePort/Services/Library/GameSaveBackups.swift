import Darwin
import Foundation

struct GameSaveBackup: Codable, Equatable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable {
        case manual
        case imported
        case beforeRestore
    }

    let id: UUID
    let date: Date
    let kind: Kind
}

enum GameSaveBackupFailure: LocalizedError {
    case invalidFolder
    case protectedFolder
    case unsupportedContents
    case containsGameFiles
    case missingBackup

    var errorDescription: String? {
        switch self {
        case .invalidFolder:
            AppLanguage.text("Choose an existing save folder.")
        case .protectedFolder:
            AppLanguage.text("Choose a dedicated folder that contains only save files.")
        case .unsupportedContents:
            AppLanguage.text("The save folder contains links or special files. Choose a folder with regular files and subfolders.")
        case .containsGameFiles:
            AppLanguage.text("This folder contains game launch files. Choose the dedicated save folder.")
        case .missingBackup:
            AppLanguage.text("This save backup is missing or damaged.")
        }
    }
}

actor GameSaveBackups {
    let gameID: UUID
    let storageDirectory: URL
    let gameFolder: URL?
    let managedGameData: URL?

    init(gameID: UUID, storageDirectory: URL, gameFolder: URL?, managedGameData: URL? = nil) {
        self.gameID = gameID
        self.storageDirectory = storageDirectory
        self.gameFolder = gameFolder
        self.managedGameData = managedGameData
    }

    private var backupDirectory: URL {
        storageDirectory.appendingPathComponent("Save Backups", isDirectory: true)
            .appendingPathComponent(gameID.uuidString, isDirectory: true)
    }

    static func validateFolder(_ folder: URL, storageDirectory: URL, gameFolder: URL? = nil,
                               managedGameData: URL? = nil) throws -> URL {
        guard folder.isFileURL else { throw GameSaveBackupFailure.invalidFolder }
        let selection = folder.standardizedFileURL
        let values = try? selection.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isVolumeKey])
        guard values?.isDirectory == true, values?.isSymbolicLink != true else {
            throw GameSaveBackupFailure.invalidFolder
        }
        let resolved = selection.resolvingSymlinksInPath()
        let storage = storageDirectory.standardizedFileURL.resolvingSymlinksInPath()
        let game = gameFolder?.standardizedFileURL.resolvingSymlinksInPath()
        let isManagedSave = managedGameData.map { containsManagedSave(resolved, in: $0, under: storage) } ?? false
        guard values?.isVolume != true, !isCommonFolder(resolved),
              !contains(resolved, storage), !contains(storage, resolved) || isManagedSave,
              game.map({ !contains(resolved, $0) }) ?? true else {
            throw GameSaveBackupFailure.protectedFolder
        }
        return resolved
    }

    func list() throws -> [GameSaveBackup] {
        let entries: [URL]
        do {
            entries = try FileManager.default.contentsOfDirectory(at: backupDirectory, includingPropertiesForKeys: nil,
                                                                 options: [.skipsHiddenFiles])
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return []
        }
        return try entries.compactMap { entry in
            guard let id = UUID(uuidString: entry.lastPathComponent) else { return nil }
            return try readBackup(id)
        }.sorted {
            if $0.date != $1.date { return $0.date > $1.date }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    @discardableResult
    func backup(from folder: URL) throws -> GameSaveBackup {
        try snapshot(from: checked(folder), kind: .manual)
    }

    @discardableResult
    func importFolder(_ folder: URL) throws -> GameSaveBackup {
        try snapshot(from: checked(folder), kind: .imported)
    }

    @discardableResult
    func restore(_ id: UUID, to folder: URL) throws -> GameSaveBackup {
        let destination = try checked(folder)
        _ = try readBackup(id)
        let source = folderForBackup(id).appendingPathComponent("Saves", isDirectory: true)
        let staging = destination.deletingLastPathComponent()
            .appendingPathComponent(".yumeport-restore-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: staging) }

        try copySaves(from: source, to: staging)
        let destinationAttributes = try FileManager.default.attributesOfItem(atPath: destination.path)
        if let permissions = destinationAttributes[.posixPermissions] {
            try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: staging.path)
        }
        let recovery = try snapshot(from: destination, kind: .beforeRestore)
        // The staged directory is on the save volume, so a failed exchange leaves the current files in place.
        let result = staging.withUnsafeFileSystemRepresentation { from in
            destination.withUnsafeFileSystemRepresentation { to in
                renamex_np(from, to, UInt32(RENAME_SWAP))
            }
        }
        if result != 0 {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        return recovery
    }

    private func checked(_ folder: URL) throws -> URL {
        try Self.validateFolder(folder, storageDirectory: storageDirectory, gameFolder: gameFolder,
                                managedGameData: managedGameData)
    }

    private static func contains(_ parent: URL, _ child: URL) -> Bool {
        let components = parent.pathComponents
        let candidate = child.pathComponents
        guard components.count <= candidate.count else { return false }
        return zip(components, candidate).allSatisfy { $0.compare($1, options: .caseInsensitive) == .orderedSame }
    }

    private static func isCommonFolder(_ directory: URL) -> Bool {
        let manager = FileManager.default
        let standardLocations: [FileManager.SearchPathDirectory] = [
            .desktopDirectory, .documentDirectory, .downloadsDirectory, .picturesDirectory, .musicDirectory,
            .moviesDirectory, .libraryDirectory, .applicationSupportDirectory, .sharedPublicDirectory
        ]
        let standard = standardLocations.flatMap { manager.urls(for: $0, in: .userDomainMask) }
        let systemPaths = ["/", "/Applications", "/Library", "/System", "/Users", "/Volumes", "/private", "/usr", "/tmp"]
        let roots = standard + [manager.homeDirectoryForCurrentUser] + systemPaths.map { URL(fileURLWithPath: $0) }
        return roots.contains { candidate in
            let root = candidate.standardizedFileURL.resolvingSymlinksInPath()
            return contains(directory, root) && contains(root, directory)
        }
    }

    private static func containsManagedSave(_ candidate: URL, in root: URL, under storage: URL) -> Bool {
        let prefix = root.standardizedFileURL.resolvingSymlinksInPath()
        guard contains(storage, prefix), !contains(prefix, storage), contains(prefix, candidate) else { return false }
        let relative = candidate.pathComponents.dropFirst(prefix.pathComponents.count).map { $0.lowercased() }
        guard relative.count >= 2, relative[0] == "drive_c", relative[1] != "windows" else { return false }
        let sharedFolders = ["users", "program files", "program files (x86)", "programdata"]
        if relative[1] == "users" { return relative.count >= 4 }
        if relative.count >= 3, ["program files", "program files (x86)"].contains(relative[1]),
           ["common files", "microsoft shared", "internet explorer", "windows media player", "windows nt"].contains(relative[2]) {
            return false
        }
        return relative.count >= 3 || !sharedFolders.contains(relative[1])
    }

    private func folderForBackup(_ id: UUID) -> URL {
        backupDirectory.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    private func readBackup(_ id: UUID) throws -> GameSaveBackup {
        let folder = folderForBackup(id)
        let manifest = folder.appendingPathComponent("Backup.json")
        let contents = folder.appendingPathComponent("Saves", isDirectory: true)
        let contentsValues = try? contents.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard let data = try? Data(contentsOf: manifest),
              let snapshot = try? JSONDecoder().decode(GameSaveBackup.self, from: data), snapshot.id == id,
              contentsValues?.isDirectory == true, contentsValues?.isSymbolicLink != true else {
            throw GameSaveBackupFailure.missingBackup
        }
        return snapshot
    }

    private func snapshot(from folder: URL, kind: GameSaveBackup.Kind) throws -> GameSaveBackup {
        let backup = GameSaveBackup(id: UUID(), date: .now, kind: kind)
        let staging = backupDirectory.appendingPathComponent(".\(backup.id.uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        try copySaves(from: folder, to: staging.appendingPathComponent("Saves", isDirectory: true))
        let manifest = staging.appendingPathComponent("Backup.json")
        try JSONEncoder().encode(backup).write(to: manifest, options: .atomic)
        try FileManager.default.moveItem(at: staging, to: folderForBackup(backup.id))
        return backup
    }

    private func copySaves(from source: URL, to destination: URL) throws {
        try verifyContents(of: source)
        try FileManager.default.copyItem(at: source, to: destination)
        try verifyContents(of: destination)
    }

    private func verifyContents(of root: URL) throws {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .isVolumeKey]
        let rootValues = try root.resourceValues(forKeys: keys)
        guard rootValues.isDirectory == true, rootValues.isSymbolicLink != true else {
            throw GameSaveBackupFailure.invalidFolder
        }
        var enumerationFailure: (any Error)?
        guard let entries = FileManager.default.enumerator(at: root, includingPropertiesForKeys: Array(keys),
                                                            errorHandler: { _, error in
            enumerationFailure = error
            return false
        }) else {
            throw GameSaveBackupFailure.invalidFolder
        }
        for case let entry as URL in entries {
            let values = try entry.resourceValues(forKeys: keys)
            guard values.isSymbolicLink != true, values.isVolume != true,
                  values.isDirectory == true || values.isRegularFile == true else {
                throw GameSaveBackupFailure.unsupportedContents
            }
            if entries.level == 1 {
                let ext = entry.pathExtension.lowercased()
                if (values.isDirectory == true && ext == "app")
                    || (values.isRegularFile == true && (ext == "exe" || KRKRLauncher.isLaunchEntry(entry))) {
                    throw GameSaveBackupFailure.containsGameFiles
                }
            }
        }
        if let enumerationFailure { throw enumerationFailure }
    }
}
