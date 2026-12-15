import Foundation
import Testing
@testable import YumePort

struct WineInstallerTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    @Test func rejectsModifiedArchiveBeforeExtraction() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let installer = WineInstaller(directory: root)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let archive = root.appendingPathComponent("wine.tar.xz")
        try Data("unexpected response".utf8).write(to: archive)
        #expect(throws: WineInstaller.Failure.integrity) {
            try installer.unpack(archive) { phase in #expect(phase == .verifying) }
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path) == ["wine.tar.xz"])
    }

    @Test @MainActor func cancellingSharedInstallLeavesLibraryAlone() async {
        defer { try? FileManager.default.removeItem(at: root) }
        let library = GameLibrary(storage: LibraryStorage(directory: root))
        var completions = 0
        for _ in 0..<2 {
            library.installWine { error in
                #expect(error is CancellationError)
                completions += 1
            }
        }
        #expect(library.winePhase == .downloading(0))
        library.cancelWineInstallation()
        for _ in 0..<100 where completions < 2 { try? await Task.sleep(for: .milliseconds(20)) }
        #expect(completions == 2)
        #expect(library.document.winePath == nil)
        #expect(library.winePhase == nil)
        #expect(!FileManager.default.fileExists(atPath: root.path))
    }
}
