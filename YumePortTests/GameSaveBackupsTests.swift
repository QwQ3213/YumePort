import Foundation
import Testing
@testable import YumePort

struct GameSaveBackupsTests {
    @Test func restoringAnImportedSnapshotPreservesThePreviousSavesAsAnotherSnapshot() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let existing = fixture.saves.appendingPathComponent("current.sav")
        try Data([1, 2, 3]).write(to: existing)
        let hidden = fixture.imported.appendingPathComponent(".index")
        try Data([4]).write(to: hidden)
        let nested = fixture.imported.appendingPathComponent("章 一", isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: false)
        let incoming = nested.appendingPathComponent("save.sav")
        try Data([5, 6]).write(to: incoming)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fixture.imported.path)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: fixture.saves.path)

        let manual = try await fixture.backups.backup(from: fixture.saves)
        let imported = try await fixture.backups.importFolder(fixture.imported)
        let recovery = try await fixture.backups.restore(imported.id, to: fixture.saves)

        #expect(recovery.kind == .beforeRestore)
        #expect(!FileManager.default.fileExists(atPath: existing.path))
        #expect(try Data(contentsOf: fixture.saves.appendingPathComponent("章 一/save.sav")) == Data([5, 6]))
        #expect(try Data(contentsOf: fixture.saves.appendingPathComponent(".index")) == Data([4]))
        #expect(try Data(contentsOf: incoming) == Data([5, 6]))
        let permissions = try FileManager.default.attributesOfItem(atPath: fixture.saves.path)[.posixPermissions] as? Int
        #expect(permissions == 0o700)

        let reopened = GameSaveBackups(gameID: fixture.gameID, storageDirectory: fixture.storage,
                                       gameFolder: fixture.game)
        let other = GameSaveBackups(gameID: UUID(), storageDirectory: fixture.storage, gameFolder: fixture.game)
        #expect(try await reopened.list() == [recovery, imported, manual])
        #expect(try await other.list().isEmpty)
        try await reopened.restore(recovery.id, to: fixture.saves)
        #expect(try Data(contentsOf: existing) == Data([1, 2, 3]))
        #expect(!FileManager.default.fileExists(atPath: fixture.saves.appendingPathComponent(".index").path))
    }

    @Test func rejectingAnUnsafeFolderOrMissingBackupLeavesTheCurrentSavesInPlace() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let existing = fixture.saves.appendingPathComponent("current.sav")
        try Data([9]).write(to: existing)
        let wrongGame = fixture.root.appendingPathComponent("Other Game", isDirectory: true)
        try FileManager.default.createDirectory(at: wrongGame, withIntermediateDirectories: false)
        try Data([5]).write(to: wrongGame.appendingPathComponent("Game.EXE"))
        try FileManager.default.createSymbolicLink(at: fixture.imported.appendingPathComponent("linked.sav"),
                                                   withDestinationURL: existing)

        #expect(throws: GameSaveBackupFailure.protectedFolder) {
            try GameSaveBackups.validateFolder(fixture.game, storageDirectory: fixture.storage, gameFolder: fixture.game)
        }
        #expect(throws: GameSaveBackupFailure.protectedFolder) {
            try GameSaveBackups.validateFolder(fixture.root, storageDirectory: fixture.storage, gameFolder: fixture.game)
        }
        #expect(throws: GameSaveBackupFailure.protectedFolder) {
            try GameSaveBackups.validateFolder(FileManager.default.homeDirectoryForCurrentUser, storageDirectory: fixture.storage)
        }
        await #expect(throws: GameSaveBackupFailure.containsGameFiles) {
            try await fixture.backups.backup(from: wrongGame)
        }
        await #expect(throws: GameSaveBackupFailure.unsupportedContents) {
            try await fixture.backups.importFolder(fixture.imported)
        }
        await #expect(throws: GameSaveBackupFailure.missingBackup) {
            try await fixture.backups.restore(UUID(), to: fixture.saves)
        }
        #expect(try await fixture.backups.list().isEmpty)
        #expect(try Data(contentsOf: existing) == Data([9]))
    }

    @Test func protectsWineSystemFilesWhileAllowingDedicatedSaveFolders() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let prefix = fixture.storage.appendingPathComponent("Windows Games/\(fixture.gameID)/Prefix", isDirectory: true)
        let drive = prefix.appendingPathComponent("drive_c", isDirectory: true)
        let windows = drive.appendingPathComponent("windows/system32", isDirectory: true)
        let commonFiles = drive.appendingPathComponent("Program Files/Common Files", isDirectory: true)
        let saves = drive.appendingPathComponent("users/player/AppData/Roaming/Game/Saves", isDirectory: true)
        try FileManager.default.createDirectory(at: windows, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: commonFiles, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)

        let backups = GameSaveBackups(gameID: fixture.gameID, storageDirectory: fixture.storage, gameFolder: fixture.game,
                                      managedGameData: prefix)
        let backup = try await backups.backup(from: saves)
        #expect(try await backups.list() == [backup])
        for protected in [prefix, drive, windows, commonFiles] {
            await #expect(throws: GameSaveBackupFailure.protectedFolder) {
                try await backups.backup(from: protected)
            }
        }
        await #expect(throws: GameSaveBackupFailure.protectedFolder) {
            try await fixture.backups.backup(from: saves)
        }
    }

    private struct Fixture {
        let root = URL.temporaryDirectory.appendingPathComponent("YumePort Saves \(UUID())", isDirectory: true)
        let gameID = UUID()
        var game: URL { root.appendingPathComponent("Game", isDirectory: true) }
        var saves: URL { game.appendingPathComponent("Saves", isDirectory: true) }
        var storage: URL { root.appendingPathComponent("Library", isDirectory: true) }
        var imported: URL { root.appendingPathComponent("Old Saves", isDirectory: true) }
        var backups: GameSaveBackups { GameSaveBackups(gameID: gameID, storageDirectory: storage, gameFolder: game) }

        init() throws {
            try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: imported, withIntermediateDirectories: true)
        }

        func remove() { try? FileManager.default.removeItem(at: root) }
    }
}
