import Foundation
import Testing
@testable import YumePort

@MainActor
struct HitodeLauncherTests {
    nonisolated private static let environment = ProcessInfo.processInfo.environment

    @Test func decodesSettingsDefaultsAndRendersSupportedArguments() throws {
        var settings = try JSONDecoder().decode(HitodeGameSettings.self, from: Data("{}".utf8))
        #expect(settings == HitodeGameSettings())

        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let runner = directory.appendingPathComponent("adv-run")
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: runner)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: runner.path)
        let wine = directory.appendingPathComponent("Wine 日本語", isDirectory: true)
        for file in ["lib/wine/i386-windows/ntdll.dll", "lib/wine/i386-unix/win32u.so", "share/hitode/prefix/system.reg"] {
            let url = wine.appendingPathComponent(file)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: url)
        }
        let runtime = try HitodeRuntimeSelection(runner: runner, wine: wine)
        let entry = directory.appendingPathComponent("Windows Game 日本語.exe")
        try FileManager.default.copyItem(at: fixture(), to: entry)

        let image = directory.appendingPathComponent("CD = 1.ISO")
        let descriptor = directory.appendingPathComponent("CD 2.MDS")
        try Data().write(to: image)
        try Data().write(to: descriptor)
        #expect(throws: HitodeFailure.invalidDiscImage("CD 2.MDS")) {
            try HitodeLauncher.validateDiscImage(descriptor)
        }
        let rawImage = directory.appendingPathComponent("CD 2.MDF")
        try Data().write(to: rawImage)
        try HitodeLauncher.validateDiscImage(rawImage)
        settings.discImagePaths = [image.path, descriptor.path]
        settings.canvas = HitodeCanvas(width: 800, height: 600)
        settings.codePage = .traditionalChinese
        settings.enableAudio = false
        settings.enableShaderModel3 = true
        settings.skipStartupWaits = false

        let data = directory.appendingPathComponent("Managed Data", isDirectory: true)
        let report = directory.appendingPathComponent("Report.json")
        let args = try HitodeLauncher.arguments(for: entry, runtime: runtime, settings: settings,
                                                dataDirectory: data, report: report)
        #expect(args == [
            "--exe", entry.path, "--wine", wine.path, "--data-dir", data.path,
            "--wine-prefix", directory.appendingPathComponent("Prefix", isDirectory: true).path,
            "--codepage", "950", "--no-time-skip", "--d3d9-sm3", "--width", "800", "--height", "600",
            "--report", report.path, "--cdrom", "D=\(image.path)", "--cdrom", "E=\(descriptor.path)"
        ])

        settings.canvas = HitodeCanvas(width: 0, height: 600)
        #expect(throws: HitodeFailure.invalidCanvas) { try HitodeLauncher.validate(settings) }
        settings.canvas = nil
        settings.discImagePaths = Array(repeating: image.path, count: 5)
        #expect(throws: HitodeFailure.tooManyDiscImages) { try HitodeLauncher.validate(settings) }
    }

    @Test func distinguishesWindowsExecutablesFromOtherFilesAndArchitectures() throws {
        let original = try fixture()
        #expect(HitodeLauncher.isLaunchEntry(original))

        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let entry = directory.appendingPathComponent("Main.EXE")
        var header = [UInt8](try Data(contentsOf: original))
        let pe = Int(header[60]) | Int(header[61]) << 8 | Int(header[62]) << 16 | Int(header[63]) << 24

        header.replaceSubrange((pe + 4)...(pe + 5), with: [0x64, 0x86])
        header.replaceSubrange((pe + 24)...(pe + 25), with: [0x0b, 0x02])
        try Data(header).write(to: entry)
        #expect(throws: HitodeFailure.unsupportedWindowsArchitecture) { try HitodeLauncher.validateLaunchEntry(entry) }

        try Data("a text file".utf8).write(to: entry)
        #expect(throws: HitodeFailure.invalidWindowsExecutable) { try HitodeLauncher.validateLaunchEntry(entry) }
    }

    @Test(.enabled(if: HitodeRuntimeSelection.supportsHost
                   && environment["YUMEPORT_HITODE_TEST_RUNNER"] != nil
                   && environment["YUMEPORT_HITODE_TEST_WINE"] != nil))
    func launchesWindowsProgramTwiceAndPersistsReportsSavesAndPlaytime() async throws {
        let runner = try #require(Self.environment["YUMEPORT_HITODE_TEST_RUNNER"])
        let wine = try #require(Self.environment["YUMEPORT_HITODE_TEST_WINE"])
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let gameFolder = directory.appendingPathComponent("Windows Game 日本語", isDirectory: true)
        try FileManager.default.createDirectory(at: gameFolder, withIntermediateDirectories: false)
        let entry = gameFolder.appendingPathComponent("Visual Novel.exe")
        try FileManager.default.copyItem(at: fixture(), to: entry)
        let source = try Data(contentsOf: entry)

        let storage = LibraryStorage(directory: directory.appendingPathComponent("Library", isDirectory: true))
        let library = GameLibrary(storage: storage)
        try library.setHitodeRuntime(runner: URL(fileURLWithPath: runner), wine: URL(fileURLWithPath: wine, isDirectory: true))
        let game = try library.add(location: gameFolder)
        #expect(game.launchBackend == .hitode)
        #expect(game.entryName == entry.lastPathComponent)
        var settings = HitodeGameSettings()
        settings.codePage = .japanese
        try library.updateHitodeSettings(settings, for: game)

        for attempt in 1...2 {
            try library.play(game)
            #expect(library.activeSession?.gameID == game.id)
            for _ in 0..<480 {
                if library.activeSession == nil { break }
                try await Task.sleep(for: .milliseconds(50))
            }
            try #require(library.activeSession == nil)
            #expect(library.errorMessage == nil, Comment(rawValue: library.errorMessage ?? ""))
            #expect(library.lastHitodeRuntimeLog != nil)
            let report = try #require(library.hitodeReport(for: game))
            let result = try JSONDecoder().decode(SmokeReport.self, from: Data(contentsOf: report))
            #expect(result.guestExitCode == 0)
            #expect(result.stopReason == "guest_exit")
            #expect(result.frames > 0)

            let prefix = report.deletingLastPathComponent().appendingPathComponent("Prefix/drive_c", isDirectory: true)
            for location in [gameFolder, prefix] {
                let save = location.appendingPathComponent("yumeport-smoke.dat")
                #expect(try String(contentsOf: save, encoding: .utf8) == String(attempt))
            }
            let reopened = GameLibrary(storage: storage)
            #expect(reopened.secondsPlayed(for: game) > 0)
            #expect(reopened.document.sessions.filter { $0.gameID == game.id }.count == attempt)
            #expect(reopened.document.games.first?.hitodeSettings == settings)
        }
        #expect(try Data(contentsOf: entry) == source)
    }

    private func temporaryDirectory() throws -> URL {
        let root = URL.temporaryDirectory.appendingPathComponent("YumePort Hitode \(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private func fixture() throws -> URL {
        try #require(Bundle(for: ResourceAnchor.self).url(forResource: "HitodeSmoke", withExtension: "exe"))
    }

    private struct SmokeReport: Decodable {
        let stopReason: String
        let guestExitCode: UInt32
        let frames: UInt64

        private enum CodingKeys: String, CodingKey {
            case stopReason = "stop_reason"
            case guestExitCode = "guest_exit_code"
            case frames
        }
    }

    private final class ResourceAnchor: NSObject {}
}
