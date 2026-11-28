import Foundation

@MainActor
final class KRKRLauncher {
    struct Exit: Sendable {
        let status: Int32
        let uptime: TimeInterval
    }

    private var process: Process?

    static func launchEntry(in files: [URL]) -> URL? {
        for name in ["startup.tjs", "data.xp3", "main.xp3", "scenario.xp3", "scn.xp3"] {
            if let file = files.first(where: { $0.lastPathComponent.lowercased() == name }) {
                return file
            }
        }
        return files.filter { $0.pathExtension.lowercased() == "xp3" }
            .min { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    static func isLaunchEntry(_ url: URL) -> Bool {
        url.lastPathComponent.lowercased() == "startup.tjs" || url.pathExtension.lowercased() == "xp3"
    }

    func launch(
        executable: URL,
        gameFolder: URL,
        entry: URL,
        logURL: URL,
        coverCapture: URL?,
        completion: @escaping @MainActor @Sendable (Exit) -> Void
    ) throws {
        guard process == nil else { throw LibraryFailure.gameAlreadyRunning }
        guard FileManager.default.isExecutableFile(atPath: executable.path) else {
            throw LibraryFailure.invalidRuntime
        }

        let child = Process()
        child.executableURL = executable
        child.currentDirectoryURL = gameFolder
        // SDL3 treats a bare path without its final slash as an archive.
        let folderPath = gameFolder.path.hasSuffix("/") ? gameFolder.path : gameFolder.path + "/"
        let gamePath = entry.pathExtension.lowercased() == "xp3" ? entry.path : folderPath
        var arguments = [gamePath]
        if let coverCapture { arguments.append("-coverdump=\(coverCapture.path)") }
        child.arguments = arguments
        child.standardInput = FileHandle.nullDevice

        try FileManager.default.createDirectory(at: logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: logURL, options: .atomic)
        let log = try FileHandle(forWritingTo: logURL)
        defer { try? log.close() }
        child.standardOutput = log
        child.standardError = log
        child.terminationHandler = { [weak self] finished in
            let exit = Exit(status: finished.terminationStatus, uptime: ProcessInfo.processInfo.systemUptime)
            Task { @MainActor in
                self?.process = nil
                completion(exit)
            }
        }

        try child.run()
        process = child
    }
}
