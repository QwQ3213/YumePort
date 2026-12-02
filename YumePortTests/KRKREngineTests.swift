import Foundation
import Testing
@testable import YumePort

@MainActor
struct KRKREngineTests {
    @Test func usesTheRuntimeInsideTheApplicationByDefault() throws {
        let root = URL.temporaryDirectory.appendingPathComponent("YumePort Bundle \(UUID())", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = LibraryStorage(directory: root)
        let library = GameLibrary(storage: storage)
        let builtIn = try #require(library.builtInRuntimeURL)
        let bundle = Bundle.main.bundleURL.resolvingSymlinksInPath()
        #expect(builtIn.resolvingSymlinksInPath().path.hasPrefix(bundle.path + "/Contents/Helpers/"))
        #expect(library.runtimeURL == builtIn)

        let custom = URL(fileURLWithPath: "/usr/bin/true")
        try library.setRuntime(custom)
        #expect(library.runtimeURL == custom)
        try library.useBuiltInRuntime()
        #expect(GameLibrary(storage: storage).runtimeURL == builtIn)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["YUMEPORT_KRKR_TEST_RUNTIME"] != nil))
    func runsLooseScriptsAndXP3ThroughTheRealEngine() async throws {
        let executable = try #require(ProcessInfo.processInfo.environment["YUMEPORT_KRKR_TEST_RUNTIME"])
        let root = URL.temporaryDirectory.appendingPathComponent("YumePort Smoke \(UUID())", isDirectory: true)
        let resources = Bundle(for: ResourceAnchor.self)
        let storage = LibraryStorage(directory: root.appendingPathComponent("Library", isDirectory: true))
        let library = GameLibrary(storage: storage)
        defer { try? FileManager.default.removeItem(at: root) }
        if executable == "bundled" {
            let builtIn = try #require(library.builtInRuntimeURL)
            #expect(library.runtimeURL == builtIn)
        } else {
            try library.setRuntime(URL(fileURLWithPath: executable))
        }

        for (extensionName, entryName) in [("tjs", "startup.tjs"), ("xp3", "data.xp3")] {
            let folder = root.appendingPathComponent("Sample \(extensionName) 日本語", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let fixture = try #require(resources.url(forResource: "KRKRSmoke", withExtension: extensionName))
            let entry = folder.appendingPathComponent(entryName)
            try FileManager.default.copyItem(at: fixture, to: entry)
            let game = try library.add(location: extensionName == "tjs" ? folder : entry)
            try library.play(game)

            for _ in 0..<240 {
                if library.activeSession == nil { break }
                try await Task.sleep(for: .milliseconds(50))
            }

            try #require(library.activeSession == nil)
            #expect(library.errorMessage == nil)
            let logURL = try #require(library.lastRuntimeLog)
            let log = try String(contentsOf: logURL, encoding: .utf8)
            #expect(log.contains("YUMEPORT_SMOKE_READY"))
            #expect(log.contains("YUMEPORT_SMOKE_EXIT"))
            let reopened = GameLibrary(storage: storage)
            #expect(reopened.secondsPlayed(for: game) >= 2.5)
        }
    }

    private final class ResourceAnchor: NSObject {}

    @Test(.enabled(if: ProcessInfo.processInfo.environment["YUMEPORT_KRKR_TEST_RUNTIME"] == "bundled"))
    func keepsTheGameFrameWhenTheEngineFadesToBlack() async throws {
        let root = URL.temporaryDirectory.appendingPathComponent("YumePort Cover \(UUID())", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appendingPathComponent("Game", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let script = """
        var window = new Window();
        window.setInnerSize(640, 360);
        var layer = new Layer(window, null);
        layer.setSize(640, 360);
        layer.fillRect(0, 0, 320, 360, 0xff3079c9);
        layer.fillRect(320, 0, 320, 360, 0xffd98c21);
        layer.visible = true;
        window.visible = true;
        var faded = false;
        class CoverTimer extends Timer {
            function CoverTimer() {
                super.Timer(this);
                interval = 1700;
                enabled = true;
            }
            function onTimer() {
                if (!faded) {
                    faded = true;
                    layer.fillRect(0, 0, 640, 360, 0xff000000);
                    Debug.message("YUMEPORT_COVER_FADED");
                } else {
                    enabled = false;
                    System.terminate(0);
                }
            }
        }
        var coverTimer = new CoverTimer();
        """
        try script.write(to: folder.appendingPathComponent("startup.tjs"), atomically: true, encoding: .utf8)

        let storage = LibraryStorage(directory: root.appendingPathComponent("Library", isDirectory: true))
        let library = GameLibrary(storage: storage)
        let game = try library.add(location: folder)
        #expect(game.coverURL == nil)
        try library.play(game)
        for _ in 0..<240 {
            if library.activeSession == nil { break }
            try await Task.sleep(for: .milliseconds(50))
        }

        try #require(library.activeSession == nil)
        #expect(library.errorMessage == nil)
        let log = try String(contentsOf: #require(library.lastRuntimeLog), encoding: .utf8)
        #expect(log.contains("YUMEPORT_COVER_FADED"))
        let reopened = GameLibrary(storage: storage)
        #expect(reopened.games.first?.coverURL?.pathExtension == "jpg")
    }
}
