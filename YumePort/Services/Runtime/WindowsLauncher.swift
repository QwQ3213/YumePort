import Foundation

enum WindowsLauncher {
    enum Failure: LocalizedError {
        case multipleEntries, missingWine

        var errorDescription: String? {
            switch self {
            case .multipleEntries: AppLanguage.text("Choose the game EXE from this folder.")
            case .missingWine: AppLanguage.text("Select Wine Stable.app or a wine or wine64 executable.")
            }
        }
    }

    static func accepts(_ file: URL) -> Bool {
        guard file.pathExtension.lowercased() == "exe",
              (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
              let stream = try? FileHandle(forReadingFrom: file) else { return false }
        defer { try? stream.close() }
        // Read the DOS stub pointer, COFF header and optional header magic only.
        guard let stub = try? stream.read(upToCount: 64), stub.count == 64,
              stub.starts(with: [0x4d, 0x5a]) else { return false }
        let offset = stub.suffix(4).reversed().reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        do {
            guard offset >= 64 else { return false }
            try stream.seek(toOffset: offset)
            guard let header = try stream.read(upToCount: 26), header.count == 26,
                  header.starts(with: [80, 69, 0, 0]) else { return false }
            func word(_ i: Int) -> Int { Int(header[i]) | (Int(header[i + 1]) << 8) }
            guard word(22) & 0x2002 == 2, word(6) > 0,
                  try stream.seekToEnd() >= offset + UInt64(24 + word(20) + 40 * word(6)) else { return false }
            switch (word(4), word(24)) {
            case (0x14c, 0x10b): return word(20) >= 96
            case (0x8664, 0x20b): return word(20) >= 112
            default: return false
            }
        } catch { return false }
    }

    static func resolve(_ selection: URL) -> URL? {
        let candidates = selection.pathExtension.lowercased() == "app"
            ? ["wine", "wine64"].map { selection.appendingPathComponent("Contents/Resources/wine/bin/" + $0) }
            : [selection]
        return candidates.first {
            ["wine", "wine64"].contains($0.lastPathComponent) &&
                FileManager.default.isExecutableFile(atPath: $0.path) &&
                (try? $0.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        }?.resolvingSymlinksInPath()
    }

    static func discover() -> URL? {
        let paths = [NSHomeDirectory() + "/Applications/Wine Stable.app", "/Applications/Wine Stable.app",
                     "/opt/homebrew/bin/wine", "/usr/local/bin/wine", "/opt/homebrew/bin/wine64", "/usr/local/bin/wine64"]
        return paths.lazy.compactMap { resolve(URL(fileURLWithPath: $0)) }.first
    }

    static func environment(prefix: URL, locale: String?) throws -> [String: String] {
        try FileManager.default.createDirectory(at: prefix, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        var env = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("WINE") }
        env["WINEPREFIX"] = prefix.path
        if let locale {
            env["LANG"] = locale
            env["LC_ALL"] = locale
        }
        return env
    }
}
