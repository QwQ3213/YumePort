import Foundation
import Testing
@testable import YumePort

struct GameFolderScannerTests {
    @Test func groupsNativeEntriesAndIgnoresExecutablesAndLinks() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try fixture.write("Alpha/Story.exe")
        try fixture.write("Beta/main.xp3")
        try fixture.write("Beta/Startup.TJS")
        try fixture.write("Beta/Game.exe")
        try fixture.write(".Hidden/startup.tjs")
        try fixture.write("Player.app/Contents/Resources/startup.tjs")
        try FileManager.default.createSymbolicLink(at: fixture.root.appendingPathComponent("Linked Folder"),
                                                   withDestinationURL: fixture.root.appendingPathComponent("Beta"))
        try FileManager.default.createSymbolicLink(at: fixture.root.appendingPathComponent("Linked.xp3"),
                                                   withDestinationURL: fixture.root.appendingPathComponent("Alpha/Story.exe"))

        let result = try GameFolderScanner.scan(fixture.root)
        #expect(result.candidates.map(\.relativePath) == ["Beta/Startup.TJS"])
        #expect(!result.limitReached)
        #expect(result.unreadableItems == 0)
    }

    @Test func reportsDepthVisitAndResultLimits() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try fixture.write("data.xp3")
        try fixture.write("Nested/深い/Story.xp3")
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
