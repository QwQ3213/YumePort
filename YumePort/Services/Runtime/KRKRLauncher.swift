import Foundation

enum KRKRLauncher {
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

    static func arguments(for entry: URL, in folder: URL, coverCapture: URL?) -> [String] {
        // SDL3 treats a bare path without its final slash as an archive.
        let folderPath = folder.path.hasSuffix("/") ? folder.path : folder.path + "/"
        let gamePath = entry.pathExtension.lowercased() == "xp3" ? entry.path : folderPath
        var arguments = [gamePath]
        if let coverCapture { arguments.append("-coverdump=\(coverCapture.path)") }
        return arguments
    }
}
