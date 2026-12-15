import Foundation
import Testing
@testable import YumePort

@MainActor
struct WindowsLauncherTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var storage: LibraryStorage { LibraryStorage(directory: root.appendingPathComponent("Library")) }
    private var folder: URL { root.appendingPathComponent("Novel & 続編") }

    private func entry(_ name: String, x64: Bool = false, dll: Bool = false) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent(name)
        var bytes = Data(count: 512)
        bytes[0...1] = Data([77, 90])
        bytes[60] = 64
        bytes[64...67] = Data([80, 69, 0, 0])
        bytes[68...69] = x64 ? Data([100, 134]) : Data([76, 1])
        bytes[70] = 1
        bytes[84] = x64 ? 240 : 224
        bytes[86] = 2
        bytes[87] = dll ? 32 : 0
        bytes[88...89] = x64 ? Data([11, 2]) : Data([11, 1])
        try bytes.write(to: file)
        return file
    }

    @Test func scansAndRevalidatesEntries() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let a = try entry("Novel.EXE")
        let library = GameLibrary(storage: storage)
        let first = try library.add(location: folder)
        #expect(first.isWindowsGame)
        #expect(try library.add(location: a).id == first.id)
        let b = try entry("Novel 64.exe", x64: true)
        _ = try entry("helper.exe", dll: true)
        #expect(throws: WindowsLauncher.Failure.self) { try library.add(location: folder) }
        try Data().write(to: folder.appendingPathComponent("data.xp3"))
        #expect(try !library.add(location: folder).isWindowsGame)
        let scan = try GameFolderScanner.scan(folder)
        #expect(Set(scan.candidates.map { $0.entry.lastPathComponent }) == ["Novel.EXE", "Novel 64.exe", "data.xp3"])
        let second = try library.add(location: b)
        #expect(library.windowsPrefix(for: first) != library.windowsPrefix(for: second))
        try Data([77, 90]).write(to: a)
        #expect(throws: LibraryFailure.missingGameEntry) { try library.play(first) }
    }

    @Test func backsUpOnlyDedicatedWindowsSaveFolders() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let library = GameLibrary(storage: storage)
        let game = try library.add(location: entry("Novel.exe"))
        let saves = library.windowsPrefix(for: game).appendingPathComponent("drive_c/users/player/AppData/Roaming/Novel")
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)
        let slot = saves.appendingPathComponent("slot.dat")
        try Data([1]).write(to: slot)
        try library.setSaveFolder(saves, for: game)
        let backups = GameSaveBackups(gameID: game.id, storageDirectory: storage.directory, gameFolder: folder)
        let backup = try await backups.backup(from: saves)
        try Data([2]).write(to: slot)
        try await backups.restore(backup.id, to: saves)
        #expect(try Data(contentsOf: slot) == Data([1]))
        #expect(throws: GameSaveBackupFailure.self) {
            try library.setSaveFolder(saves.deletingLastPathComponent(), for: game)
        }
        #expect(throws: GameSaveBackupFailure.self) {
            try GameSaveBackups.validateFolder(saves, storageDirectory: storage.directory, gameID: UUID())
        }
    }

    @Test func launchesWithPrivatePrefixAndKeepsExistingEntry() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let exe = try entry("Visual novel & 続編.exe")
        let game = try GameLibrary(storage: storage).add(location: exe)
        let file = storage.directory.appendingPathComponent("library.json")
        let old = try String(contentsOf: file, encoding: .utf8)
            .replacingOccurrences(of: "\"entryName\"", with: "\"backend\":\"legacy\",\"entryName\"")
        try old.write(to: file, atomically: true, encoding: .utf8)
        let library = GameLibrary(storage: storage)
        #expect(library.games == [game])
        let wine = root.appendingPathComponent("wine")
        try """
        #!/bin/sh
        test "$#" = 1 && test -f "$1" && test -f "./Visual novel & 続編.exe" || exit 8
        printf '%s' "$LC_ALL" > "$WINEPREFIX/result"
        """.write(to: wine, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: wine.path)
        try library.setWine(wine)
        try library.setWindowsLocale("ja_JP.UTF-8", for: game)
        let reopened = GameLibrary(storage: storage)
        try await run(game, in: reopened)
        let result = reopened.windowsPrefix(for: game).appendingPathComponent("result")
        #expect(try String(contentsOf: result, encoding: .utf8) == "ja_JP.UTF-8")
        #expect(try storage.load().sessions.count == 1)
    }

    private func run(_ game: Game, in library: GameLibrary) async throws {
        try library.play(game)
        #expect(library.activeSession?.gameID == game.id)
        #expect(throws: LibraryFailure.gameAlreadyRunning) { try library.play(game) }
        for _ in 0..<900 where library.activeSession != nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        try #require(library.activeSession == nil)
        if library.errorMessage != nil {
            print((try? String(contentsOf: library.windowsLog, encoding: .utf8))?.suffix(1500) ?? "")
        }
        try #require(library.errorMessage == nil)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["YUMEPORT_WINDOWS_TEST_DIR"] != nil))
    func runsWindowsFixturesTwice() async throws {
        let fixtures = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["YUMEPORT_WINDOWS_TEST_DIR"]))
        let library = GameLibrary(storage: storage)
        let archive = fixtures.appendingPathComponent("wine.tar.xz")
        if FileManager.default.fileExists(atPath: archive.path) {
            let installer = WineInstaller(directory: storage.directory.appendingPathComponent("Runtimes"))
            let bundle = try await Task.detached { try installer.unpack(archive) { _ in } }.value
            #expect(library.usesManagedWine)
            let reused = try await installer.install { _ in Issue.record("Expected offline reuse") }
            #expect(bundle == reused)
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                library.installWine { error in
                    if let error { continuation.resume(throwing: error) }
                    else { continuation.resume() }
                }
            }
            #expect(try storage.load().winePath == bundle.path)
        } else {
            try library.setWine(fixtures.appendingPathComponent("Wine Stable.app"))
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for cpu in ["x86", "x86_64"] {
            let exe = folder.appendingPathComponent("Test \(cpu).exe")
            try FileManager.default.copyItem(at: fixtures.appendingPathComponent(cpu + ".exe"), to: exe)
            let game = try library.add(location: exe)
            for expected in ["ok", "okok"] {
                try await run(game, in: library)
                let save = library.windowsPrefix(for: game).appendingPathComponent("drive_c/progress.txt")
                #expect(try String(contentsOf: save, encoding: .utf8) == expected)
            }
        }
        #expect(try storage.load().sessions.count == 4)
        try FileManager.default.removeItem(at: root)
    }
}
