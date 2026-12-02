import Foundation
import Testing
@testable import YumePort

struct GameFolderScannerTests {
    @Test func groupsNativeEntriesAndShowsEachValidatedWindowsExecutableWithoutFollowingLinks() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try fixture.write("Alpha/Story.exe", bytes: windowsFixture())
        try fixture.write("Alpha/Broken.exe")
        try fixture.write("Alpha/Win64.exe", bytes: windowsFixture(machine: [0x64, 0x86], optionalMagic: [0x0b, 0x02]))
        try fixture.write("Beta/main.xp3")
        try fixture.write("Beta/Startup.TJS")
        try fixture.write("Beta/Game.exe", bytes: windowsFixture())
        try fixture.write("Install/setup.exe", bytes: windowsFixture())
        try fixture.write(".Hidden/Hidden.exe", bytes: windowsFixture())
        try fixture.write("Player.app/Contents/Resources/startup.tjs")
        try FileManager.default.createSymbolicLink(at: fixture.root.appendingPathComponent("Linked Folder"),
                                                   withDestinationURL: fixture.root.appendingPathComponent("Beta"))
        try FileManager.default.createSymbolicLink(at: fixture.root.appendingPathComponent("Linked.exe"),
                                                   withDestinationURL: fixture.root.appendingPathComponent("Alpha/Story.exe"))

        let result = try GameFolderScanner.scan(fixture.root)
        #expect(result.candidates.map(\.relativePath) == ["Alpha/Story.exe", "Beta/Startup.TJS", "Beta/Game.exe", "Install/setup.exe"])
        #expect(result.candidates.map(\.recommended) == [true, true, false, false])
        #expect(!result.limitReached)
        #expect(result.unreadableItems == 0)
    }

    @Test func reportsDepthVisitAndResultLimits() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try fixture.write("data.xp3")
        try fixture.write("Nested/深い/Story.exe", bytes: windowsFixture())
        let limitedDepth = try GameFolderScanner.scan(fixture.root, maxDepth: 0)
        #expect(limitedDepth.candidates.map(\.relativePath) == ["data.xp3"])
        #expect(limitedDepth.limitReached)
        let limitedVisits = try GameFolderScanner.scan(fixture.root, maxEntries: 0)
        #expect(limitedVisits.candidates.isEmpty)
        #expect(limitedVisits.limitReached)
        let limitedResults = try GameFolderScanner.scan(fixture.root, maxCandidates: 1)
        #expect(limitedResults.candidates.map(\.relativePath) == ["data.xp3"])
        #expect(limitedResults.limitReached)
    }

    private func windowsFixture(machine: [UInt8] = [0x4c, 0x01], optionalMagic: [UInt8] = [0x0b, 0x01]) -> Data {
        var bytes = Data(count: 64 + 24 + 96)
        bytes.replaceSubrange(0..<2, with: [0x4d, 0x5a])
        bytes[60] = 64
        bytes.replaceSubrange(64..<68, with: [0x50, 0x45, 0, 0])
        bytes.replaceSubrange(68..<70, with: machine)
        bytes[84] = 96
        bytes[86] = 0x02
        bytes.replaceSubrange(88..<90, with: optionalMagic)
        return bytes
    }

    private struct Fixture {
        let root = URL.temporaryDirectory.appendingPathComponent("YumePort Scan \(UUID())", isDirectory: true)

        func write(_ path: String, bytes: Data = Data([0])) throws {
            let destination = root.appendingPathComponent(path, isDirectory: false)
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try bytes.write(to: destination)
        }

        func remove() { try? FileManager.default.removeItem(at: root) }
    }
}
