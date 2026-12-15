import Foundation

struct GameFolderScanCandidate: Identifiable, Sendable {
    let entry: URL
    let relativePath: String

    var id: URL { entry }
    var title: String { entry.deletingLastPathComponent().lastPathComponent }
}

struct GameFolderScanResult: Sendable {
    let candidates: [GameFolderScanCandidate]
    let limitReached: Bool
    let unreadableItems: Int
}

enum GameFolderScanFailure: LocalizedError {
    case unreadableFolder

    var errorDescription: String? {
        AppLanguage.text("Choose a folder YumePort can read.")
    }
}

enum GameFolderScanner {
    static func scan(_ folder: URL, maxDepth: Int = 8, maxEntries: Int = 20_000,
                     maxCandidates: Int = 500) throws -> GameFolderScanResult {
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .isPackageKey, .isHiddenKey
        ]
        let fileManager = FileManager.default
        let selected = folder.standardizedFileURL
        let selectedValues = try? selected.resourceValues(forKeys: keys)
        guard selected.isFileURL, selectedValues?.isDirectory == true, isVisible(selected, values: selectedValues),
              fileManager.isReadableFile(atPath: selected.path) else {
            throw GameFolderScanFailure.unreadableFolder
        }
        let root = selected.resolvingSymlinksInPath()
        var unreadableItems = 0
        guard let entries = fileManager.enumerator(at: root, includingPropertiesForKeys: Array(keys),
                                                   options: [.skipsHiddenFiles, .skipsPackageDescendants],
                                                   errorHandler: { _, _ in
            unreadableItems += 1
            return true
        }) else {
            throw GameFolderScanFailure.unreadableFolder
        }

        var files: [URL: [URL]] = [:]
        var limitReached = false
        var visits = 0
        for case let location as URL in entries {
            try Task.checkCancellation()
            guard visits < max(0, maxEntries) else {
                limitReached = true
                break
            }
            visits += 1
            guard let values = try? location.resourceValues(forKeys: keys) else {
                unreadableItems += 1
                if location.hasDirectoryPath { entries.skipDescendants() }
                continue
            }
            guard isVisible(location, values: values) else { continue }
            if values.isDirectory == true, entries.level > max(0, maxDepth) {
                entries.skipDescendants()
                limitReached = true
            }
            guard values.isRegularFile == true else { continue }
            if KRKRLauncher.isLaunchEntry(location) || WindowsLauncher.accepts(location) {
                let entry = location.standardizedFileURL.resolvingSymlinksInPath()
                files[entry.deletingLastPathComponent(), default: []].append(entry)
            }
        }

        let limit = max(0, maxCandidates)
        var candidates: [GameFolderScanCandidate] = []
        let rootDepth = root.pathComponents.count
        for directory in files.keys.sorted(by: ordered) {
            try Task.checkCancellation()
            guard let entries = files[directory] else { continue }
            let sorted = entries.sorted(by: ordered)
            let preferred = KRKRLauncher.launchEntry(in: sorted)
            for entry in sorted where entry == preferred || entry.pathExtension.lowercased() == "exe" {
                let relative = entry.pathComponents.dropFirst(rootDepth).joined(separator: "/")
                candidates.append(GameFolderScanCandidate(entry: entry, relativePath: relative))
            }
            if candidates.count > limit {
                limitReached = true
                break
            }
        }
        return GameFolderScanResult(candidates: Array(candidates.prefix(limit)), limitReached: limitReached,
                                    unreadableItems: unreadableItems)
    }

    private static func isVisible(_ location: URL, values: URLResourceValues?) -> Bool {
        values?.isHidden != true && values?.isSymbolicLink != true && values?.isPackage != true
            && !location.lastPathComponent.hasPrefix(".")
    }

    private static func ordered(_ first: URL, _ second: URL) -> Bool {
        let comparison = first.path.compare(second.path, options: [.caseInsensitive, .numeric],
                                            locale: Locale(identifier: "en_US_POSIX"))
        return comparison == .orderedSame ? first.path < second.path : comparison == .orderedAscending
    }

}
