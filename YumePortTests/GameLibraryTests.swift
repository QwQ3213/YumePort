import Foundation
import Testing
@testable import YumePort

@MainActor
struct GameLibraryTests {
    @Test func importsLocalFolderOnceAndRestoresIt() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try fixture.writeCover(to: fixture.game.appendingPathComponent("Cover.PNG"))

        let library = GameLibrary(storage: fixture.storage)
        let game = try library.add(location: fixture.game)

        #expect(library.games == [game])
        #expect(game.coverName == "Cover.PNG")
        #expect(library.secondsPlayed(for: game) == 0)
        #expect(try library.add(location: fixture.game).id == game.id)
        #expect(try library.gameFolder(for: game).path == fixture.game.path)

        let reopened = GameLibrary(storage: fixture.storage)
        #expect(reopened.games == [game])
        try FileManager.default.removeItem(at: fixture.game)
        #expect(throws: LibraryFailure.self) { try reopened.gameFolder(for: game) }
    }

    @Test func removesOnlyTheSelectedLibraryEntryAndPreservesGameFiles() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let startup = fixture.game.appendingPathComponent("startup.tjs")
        let save = fixture.game.appendingPathComponent("save.dat")
        let originalCover = fixture.game.appendingPathComponent("cover.png")
        let secondArchive = fixture.game.appendingPathComponent("another.xp3")
        let saveData = Data("original save".utf8)
        try saveData.write(to: save)
        try fixture.writeCover(to: originalCover)
        try Data().write(to: secondArchive)

        let library = GameLibrary(storage: fixture.storage)
        let removed = try library.add(location: fixture.game)
        let retained = try library.add(location: secondArchive)
        try library.setCover(originalCover, for: removed)
        let copiedPath = try #require(library.document.games.first?.customCoverPath)
        var document = library.document
        document.record(PlaySession(id: UUID(), gameID: removed.id, startedAt: Date(), seconds: 30))
        document.record(PlaySession(id: UUID(), gameID: retained.id, startedAt: Date(), seconds: 15))
        try fixture.storage.save(document)

        let reopened = GameLibrary(storage: fixture.storage)
        try reopened.removeFromLibrary(removed)
        try reopened.removeFromLibrary(removed)
        let updated = GameLibrary(storage: fixture.storage)
        #expect(updated.games == [retained])
        #expect(updated.document.sessions.map(\.gameID) == [removed.id, retained.id])
        #expect(FileManager.default.fileExists(atPath: copiedPath))
        #expect(FileManager.default.fileExists(atPath: startup.path))
        #expect(FileManager.default.fileExists(atPath: originalCover.path))
        #expect(try Data(contentsOf: save) == saveData)
        let reimported = try updated.add(location: fixture.game)
        #expect(reimported.id == removed.id)
        #expect(updated.secondsPlayed(for: reimported) == 30)

        try updated.removeFromLibrary(reimported)
        try updated.removeFromLibrary(retained)
        #expect(GameLibrary(storage: fixture.storage).games == Game.demos)
    }

    @Test func addsAndReplacesACoverForAnExistingGame() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let library = GameLibrary(storage: fixture.storage)
        let game = try library.add(location: fixture.game)
        #expect(game.coverURL == nil)

        let artwork = fixture.game.appendingPathComponent("folder.png")
        try fixture.writeCover(to: artwork)
        let refreshed = try library.add(location: fixture.game)
        #expect(refreshed.id == game.id)
        #expect(refreshed.coverURL == artwork)

        let selected = fixture.root.appendingPathComponent("My Art.png")
        try fixture.writeCover(to: selected)
        try library.setCover(selected, for: game)
        let firstCover = try #require(library.games.first?.coverURL)
        #expect(firstCover.deletingLastPathComponent().lastPathComponent == "Covers")

        try library.setCover(selected, for: game)
        let secondCover = try #require(library.games.first?.coverURL)
        #expect(firstCover != secondCover)
        #expect(!FileManager.default.fileExists(atPath: firstCover.path))
        try FileManager.default.removeItem(at: selected)

        let reopened = GameLibrary(storage: fixture.storage)
        let restored = try #require(reopened.games.first)
        #expect(restored.id == game.id)
        #expect(restored.coverURL == secondCover)
        #expect(FileManager.default.fileExists(atPath: secondCover.path))
        #expect(throws: LibraryFailure.invalidCover) { try reopened.setCover(selected, for: restored) }
        #expect(reopened.games.first?.coverURL == secondCover)
    }

    @Test func searchesAndRestoresCustomTitlesAndMultilineNotes() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let locale = Locale(identifier: "ja_JP")
        let library = GameLibrary(storage: fixture.storage)
        let game = try library.add(location: fixture.game)
        #expect(game.displayTitle == game.title)

        let notes = "序章\n  次回は第二章から"
        try library.updateDetails(for: game, title: " ATRI ", notes: notes)
        let reopened = GameLibrary(storage: fixture.storage)
        let named = try #require(reopened.games.first)
        #expect(named.displayTitle == "ATRI")
        #expect(named.notes == notes)
        #expect(MatchHighlight.matches(named.searchText, query: "atri 次回", locale: locale))
        #expect(MatchHighlight.matches(named.searchText, query: "Test Game", locale: locale))

        try reopened.updateDetails(for: game, title: " ", notes: " \n ")
        let reset = try #require(GameLibrary(storage: fixture.storage).games.first)
        #expect(reset.displayTitle == game.title)
        #expect(reset.notes == nil)
        #expect(!MatchHighlight.matches(reset.searchText, query: "次回", locale: locale))
    }

    @Test func passesLaunchPathAndPersistsElapsedPlaytime() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }

        let tool = fixture.root.appendingPathComponent("Test Runtime")
        let script = """
        #!/bin/sh
        case "$1" in */) ;; *) exit 12 ;; esac
        test "$1/startup.tjs" -ef ./startup.tjs || exit 12
        /bin/sleep 1
        """
        try script.write(to: tool, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: tool.path)

        let library = GameLibrary(storage: fixture.storage)
        let game = try library.add(location: fixture.game)
        try library.setRuntime(tool)
        try library.play(game)
        #expect(throws: LibraryFailure.gameAlreadyRunning) { try library.removeFromLibrary(game) }
        #expect(library.activeSession?.gameID == game.id)
        #expect(throws: LibraryFailure.self) { try library.play(game) }
        library.checkpointPlaytime()

        for _ in 0..<100 {
            if library.activeSession == nil { break }
            try await Task.sleep(for: .milliseconds(45))
        }

        #expect(library.activeSession == nil)
        #expect(library.errorMessage == nil)
        let reopened = GameLibrary(storage: fixture.storage)
        #expect(reopened.document.sessions.count == 1)
        #expect(reopened.secondsPlayed(for: game) >= 0.9)
        #expect(reopened.runtimeURL?.path == tool.path)
    }

    @Test func launchesTheSelectedXP3EvenWhenTheFolderContainsLooseScripts() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let archive = fixture.game.appendingPathComponent("Episode 2 日本語.xp3")
        try Data().write(to: archive)
        let tool = fixture.root.appendingPathComponent("Test Runtime")
        try """
        #!/bin/sh
        test "$1" = "$PWD/Episode 2 日本語.xp3" || exit 13
        printf 'archive launch verified\\n'
        """.write(to: tool, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: tool.path)

        let library = GameLibrary(storage: fixture.storage)
        let looseGame = try library.add(location: fixture.game)
        let game = try library.add(location: archive)
        #expect(game.id != looseGame.id)
        #expect(game.entryName == archive.lastPathComponent)

        let reopened = GameLibrary(storage: fixture.storage)
        let imported = try #require(reopened.games.first { $0.id == game.id })
        try reopened.setRuntime(tool)
        try reopened.play(imported)
        for _ in 0..<100 {
            if reopened.activeSession == nil { break }
            try await Task.sleep(for: .milliseconds(25))
        }

        #expect(reopened.activeSession == nil)
        #expect(reopened.errorMessage == nil)
        let logURL = try #require(reopened.lastRuntimeLog)
        #expect(try String(contentsOf: logURL, encoding: .utf8) == "archive launch verified\n")
        try FileManager.default.removeItem(at: archive)
        #expect(throws: LibraryFailure.missingGameEntry) { try reopened.play(imported) }
    }

    @Test func relinksAnImportedGameAndRestoresItsLibraryStateAfterRemoval() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let library = GameLibrary(storage: fixture.storage)
        let game = try library.add(location: fixture.game)
        let saveFolder = fixture.game.appendingPathComponent("Saves", isDirectory: true)
        try FileManager.default.createDirectory(at: saveFolder, withIntermediateDirectories: true)
        try library.setSaveFolder(saveFolder, for: game)
        try library.toggleFavorite(game)
        try library.updateDetails(for: game, title: "Title", notes: "Notes")
        let relocation = fixture.root.appendingPathComponent("Relocated Game 日本語", isDirectory: true)
        try FileManager.default.moveItem(at: fixture.game, to: relocation)
        try library.relink(game, to: relocation)

        let moved = try #require(library.games.first)
        #expect(moved.id == game.id)
        #expect(moved.displayTitle == "Title")
        #expect(moved.notes == "Notes")
        #expect(moved.favorite == true)
        #expect(moved.saveFolderPath == relocation.appendingPathComponent("Saves").path)
        #expect(library.importedEntries() == [relocation.appendingPathComponent("startup.tjs")])

        try library.removeFromLibrary(moved)
        let onlySampleGames = library.games.allSatisfy { $0.isDemo }
        #expect(onlySampleGames)
        #expect(library.importedEntries().isEmpty)
        #expect(FileManager.default.fileExists(atPath: relocation.appendingPathComponent("startup.tjs").path))

        let reopened = GameLibrary(storage: fixture.storage)
        let restored = try reopened.add(location: relocation)
        #expect(restored == moved)
        #expect(reopened.games.count == 1)
    }

    @Test func preservesOriginalMixedLibraryAndRejectsUnsupportedEntries() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let library = GameLibrary(storage: fixture.storage)
        let game = try library.add(location: fixture.game)
        let other = fixture.game.appendingPathComponent("other.exe")
        try Data().write(to: other)
        #expect(throws: LibraryFailure.self) { try library.add(location: other) }
        let file = fixture.storage.directory.appendingPathComponent("library.json")
        var json = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        var entries = try #require(json["games"] as? [[String: Any]])
        entries.append(["id": UUID().uuidString, "title": "Other", "backend": "unknown", "entryName": "other.exe"])
        json["games"] = entries
        let original = try JSONSerialization.data(withJSONObject: json)
        try original.write(to: file)
        let reopened = GameLibrary(storage: fixture.storage)
        #expect(reopened.games == [game])
        try reopened.toggleFavorite(game)
        let backup = fixture.storage.directory.appendingPathComponent("library-before-krkr-only.json")
        #expect(try Data(contentsOf: backup) == original)
    }

    @Test func translatesApplicationStringsInAllFiveLanguages() {
        #expect(AppLanguage.english.text("Search Library") == "Search Library")
        #expect(AppLanguage.simplifiedChinese.text("Search Library") == "搜索游戏")
        #expect(AppLanguage.traditionalChinese.text("Search Library") == "搜尋遊戲")
        #expect(AppLanguage.japanese.text("Search Library") == "ゲームを検索")
        #expect(AppLanguage.russian.text("Search Library") == "Поиск игр")
    }

    @Test func requiresKiriKiriFilesAndPreservesUnreadableData() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }

        let startup = fixture.game.appendingPathComponent("startup.tjs")
        try FileManager.default.removeItem(at: startup)
        let library = GameLibrary(storage: fixture.storage)
        #expect(throws: LibraryFailure.self) { try library.add(location: fixture.game) }

        let dataDirectory = fixture.storage.directory
        try FileManager.default.createDirectory(at: dataDirectory, withIntermediateDirectories: true)
        let file = dataDirectory.appendingPathComponent("library.json")
        let invalid = Data("invalid".utf8)
        try invalid.write(to: file)
        try Data().write(to: startup)

        let unopened = GameLibrary(storage: fixture.storage)
        #expect(unopened.errorMessage != nil)
        #expect(throws: CocoaError.self) { try unopened.add(location: fixture.game) }
        #expect(try Data(contentsOf: file) == invalid)
    }

    @Test func gameSearchSupportsAccentsAndJapaneseSubstrings() {
        let locale = Locale(identifier: "en_US")
        #expect(MatchHighlight.matches("Pâté at Dusk", query: "PATE dusk", locale: locale))
        #expect(MatchHighlight.matches("夕暮れの駅", query: "の駅", locale: locale))
        #expect(!MatchHighlight.matches("Evening Tide", query: "river", locale: locale))
    }
}

private struct Fixture {
    let root: URL
    let game: URL
    let storage: LibraryStorage

    init() throws {
        root = FileManager.default.temporaryDirectory.standardizedFileURL
            .resolvingSymlinksInPath().appendingPathComponent("YumePort-\(UUID())", isDirectory: true)
        game = root.appendingPathComponent("Test Game 日本語", isDirectory: true)
        storage = LibraryStorage(directory: root.appendingPathComponent("Library", isDirectory: true))
        try FileManager.default.createDirectory(at: game, withIntermediateDirectories: true)
        try Data().write(to: game.appendingPathComponent("startup.tjs"))
    }

    func remove() {
        try? FileManager.default.removeItem(at: root)
    }

    func writeCover(to url: URL) throws {
        let png = try #require(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGP4nyAIRAwQCgAsBgXBv5yg3QAAAABJRU5ErkJggg=="))
        try png.write(to: url)
    }
}
