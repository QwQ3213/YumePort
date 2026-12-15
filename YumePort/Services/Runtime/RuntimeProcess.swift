import Foundation

@MainActor
final class RuntimeProcess {
    struct Exit: Sendable {
        let status: Int32
        let uptime: TimeInterval
    }

    private var process: Process?

    func launch(
        executable: URL,
        gameFolder: URL,
        arguments: [String],
        logURL: URL,
        environment: [String: String]? = nil,
        completion: @escaping @MainActor @Sendable (Exit) -> Void
    ) throws {
        guard process == nil else { throw LibraryFailure.gameAlreadyRunning }
        guard FileManager.default.isExecutableFile(atPath: executable.path) else {
            throw LibraryFailure.invalidRuntime
        }

        let child = Process()
        child.executableURL = executable
        child.currentDirectoryURL = gameFolder
        child.arguments = arguments
        child.environment = environment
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
