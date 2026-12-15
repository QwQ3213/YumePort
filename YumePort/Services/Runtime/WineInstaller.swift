import CryptoKit
import Foundation

struct WineInstaller: Sendable {
    enum Failure: LocalizedError {
        case download, integrity, extraction, incompatible

        var errorDescription: String? {
            switch self {
            case .download: AppLanguage.text("Wine download failed. Check your connection and try again.")
            case .integrity: AppLanguage.text("Wine verification failed. The download was discarded.")
            case .extraction: AppLanguage.text("Could not unpack Wine. Check available space and try again.")
            case .incompatible: AppLanguage.text("Wine could not start. Apple silicon requires Rosetta.")
            }
        }
    }

    enum Phase: Equatable, Sendable {
        case downloading(Int), verifying, installing
    }

    // Pin the artifact and checksum together. Never execute an unverified download.
    private static let source = URL(string: "https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.0_1/wine-stable-11.0_1-macos-x64.tar.xz")!
    private static let checksum = "b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388"
    private static let size: Int64 = 185303032
    let directory: URL
    var destination: URL { directory.appendingPathComponent("Wine-11.0_1/Wine Stable.app") }

    func install(report: @escaping @Sendable (Phase) -> Void) async throws -> URL {
        try Task.checkCancellation()
        if WindowsLauncher.resolve(destination) != nil {
            try checkRuntime(destination)
            return destination
        }
        let session = URLSession(configuration: .ephemeral)
        let monitor = Task {
            var previous = 0
            while !Task.isCancelled {
                if let task = await session.allTasks.first {
                    let received = task.countOfBytesReceived
                    if received > Self.size { task.cancel(); return }
                    let percent = Int(received * 100 / Self.size)
                    if percent > previous {
                        report(.downloading(percent))
                        previous = percent
                    }
                }
                try await Task.sleep(for: .milliseconds(300))
            }
        }
        defer { monitor.cancel(); session.invalidateAndCancel() }
        let (file, response) = try await session.download(from: Self.source)
        monitor.cancel()
        defer { try? FileManager.default.removeItem(at: file) }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.download }
        return try unpack(file, report: report)
    }

    func unpack(_ archive: URL, report: @Sendable (Phase) -> Void) throws -> URL {
        try Task.checkCancellation()
        report(.verifying)
        let handle = try FileHandle(forReadingFrom: archive)
        defer { try? handle.close() }
        var hash = SHA256()
        while let chunk = try handle.read(upToCount: 1024 * 1024), !chunk.isEmpty {
            try Task.checkCancellation()
            hash.update(data: chunk)
        }
        guard hash.finalize().map({ String(format: "%02x", $0) }).joined() == Self.checksum else {
            throw Failure.integrity
        }
        report(.installing)
        let manager = FileManager.default
        let staging = directory.appendingPathComponent(".install-" + UUID().uuidString)
        try manager.createDirectory(at: staging, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? manager.removeItem(at: staging) }
        let tar = Process()
        tar.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
        tar.arguments = ["-xf", archive.path, "-C", staging.path]
        try tar.run()
        tar.waitUntilExit()
        try Task.checkCancellation()
        guard tar.terminationStatus == 0 else { throw Failure.extraction }
        try checkRuntime(staging.appendingPathComponent(destination.lastPathComponent))
        try Task.checkCancellation()
        try manager.moveItem(at: staging, to: destination.deletingLastPathComponent())
        return destination
    }

    private func checkRuntime(_ bundle: URL) throws {
        guard let executable = WindowsLauncher.resolve(bundle) else { throw Failure.extraction }
        let probe = Process()
        probe.executableURL = executable
        probe.arguments = ["--version"]
        probe.standardOutput = FileHandle.nullDevice
        do { try probe.run() } catch { throw Failure.incompatible }
        probe.waitUntilExit()
        guard probe.terminationStatus == 0 else { throw Failure.incompatible }
    }
}
