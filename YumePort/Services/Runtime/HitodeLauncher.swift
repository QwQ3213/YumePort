import Darwin
import Foundation

enum HitodeCodePage: String, CaseIterable, Codable, Identifiable, Sendable {
    case automatic = "auto"
    case japanese = "932"
    case simplifiedChinese = "936"
    case traditionalChinese = "950"

    var id: Self { self }
}

struct HitodeCanvas: Codable, Hashable, Sendable {
    static let dimensionRange = 1...4096

    var width: Int
    var height: Int
}

struct HitodeGameSettings: Codable, Equatable, Sendable {
    var codePage: HitodeCodePage = .automatic
    var discImagePaths: [String] = []
    var enableShaderModel3 = false
    var canvas: HitodeCanvas?
    var enableAudio = true
    var skipStartupWaits = true

    init() {}

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        codePage = try fields.decodeIfPresent(HitodeCodePage.self, forKey: .codePage) ?? .automatic
        discImagePaths = try fields.decodeIfPresent([String].self, forKey: .discImagePaths) ?? []
        enableShaderModel3 = try fields.decodeIfPresent(Bool.self, forKey: .enableShaderModel3) ?? false
        canvas = try fields.decodeIfPresent(HitodeCanvas.self, forKey: .canvas)
        enableAudio = try fields.decodeIfPresent(Bool.self, forKey: .enableAudio) ?? true
        skipStartupWaits = try fields.decodeIfPresent(Bool.self, forKey: .skipStartupWaits) ?? true
    }
}

struct HitodeRuntimeSelection: Codable, Equatable, Sendable {
    let runnerPath: String
    let winePath: String

    var runnerURL: URL { URL(fileURLWithPath: runnerPath, isDirectory: false) }
    var wineURL: URL { URL(fileURLWithPath: winePath, isDirectory: true) }

    init(runner: URL, wine: URL) throws {
        guard let executable = Self.runnerExecutable(at: runner) else {
            throw HitodeFailure.invalidRunner
        }
        runnerPath = executable.path
        winePath = wine.standardizedFileURL.path
        try validate()
    }

    static var supportsHost: Bool {
        var supported: Int32 = 0
        var size = MemoryLayout.size(ofValue: supported)
        return sysctlbyname("hw.optional.arm64", &supported, &size, nil, 0) == 0 && supported == 1
    }

    // The public Hitode player has a different entry point, adv-launcher. The
    // standalone ADV.app and direct Cargo builds both use adv-run.
    static func runnerExecutable(at selection: URL) -> URL? {
        let selection = selection.standardizedFileURL
        let executable = selection.pathExtension.lowercased() == "app"
            ? Bundle(url: selection)?.executableURL
            : selection
        guard let executable, executable.lastPathComponent == "adv-run",
              (try? executable.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
              FileManager.default.isExecutableFile(atPath: executable.path) else { return nil }
        return executable
    }

    static func isWineDistribution(_ selection: URL) -> Bool {
        let requiredFiles = [
            "lib/wine/i386-windows/ntdll.dll",
            "lib/wine/i386-unix/win32u.so",
            "share/hitode/prefix/system.reg"
        ]
        return requiredFiles.allSatisfy { path in
            let file = selection.appendingPathComponent(path, isDirectory: false)
            return (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
                && FileManager.default.isReadableFile(atPath: file.path)
        }
    }

    func validate() throws {
        guard Self.runnerExecutable(at: runnerURL) != nil else { throw HitodeFailure.invalidRunner }
        guard Self.isWineDistribution(wineURL) else { throw HitodeFailure.invalidWineDistribution }
    }
}

enum HitodeFailure: LocalizedError, Equatable {
    case appleSiliconRequired
    case invalidRunner
    case invalidWineDistribution
    case invalidWindowsExecutable
    case unsupportedWindowsArchitecture
    case invalidCanvas
    case tooManyDiscImages
    case invalidDiscImage(String)

    var errorDescription: String? {
        switch self {
        case .appleSiliconRequired:
            AppLanguage.text("Running Windows games with Hitode requires a Mac with Apple silicon.")
        case .invalidRunner:
            AppLanguage.text("Choose the standalone Hitode adv-run executable or its ADV.app bundle.")
        case .invalidWineDistribution:
            AppLanguage.text("Choose the extracted Hitode Wine distribution folder.")
        case .invalidWindowsExecutable:
            AppLanguage.text("Choose a valid 32-bit Windows game executable (.exe).")
        case .unsupportedWindowsArchitecture:
            AppLanguage.text("Hitode supports only 32-bit x86 Windows games.")
        case .invalidCanvas:
            AppLanguage.text("Enter a canvas width and height between 1 and 4096 pixels.")
        case .tooManyDiscImages:
            AppLanguage.text("Choose up to four disc images.")
        case .invalidDiscImage(let name):
            AppLanguage.text("The disc image \(name) or its companion file could not be read.")
        }
    }
}

enum HitodeLauncher {
    static let supportedDiscImageExtensions: Set<String> = ["iso", "bin", "cue", "ccd", "img", "mds", "mdf", "nrg"]
    static let discDriveLetters = ["D", "E", "F", "G"]

    static func isLaunchEntry(_ url: URL) -> Bool {
        (try? validateLaunchEntry(url)) != nil
    }

    static func validateLaunchEntry(_ url: URL) throws {
        guard url.pathExtension.lowercased() == "exe",
              (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
              let file = try? FileHandle(forReadingFrom: url) else {
            throw HitodeFailure.invalidWindowsExecutable
        }
        defer { try? file.close() }

        // Read only the DOS header and the signature, COFF header and optional
        // header magic at e_lfanew. The executable can be much larger.
        let dos = [UInt8](try file.read(upToCount: 64) ?? Data())
        guard dos.count == 64, dos[0] == 0x4d, dos[1] == 0x5a else {
            throw HitodeFailure.invalidWindowsExecutable
        }
        let offset = UInt64(dos[60]) | UInt64(dos[61]) << 8 | UInt64(dos[62]) << 16 | UInt64(dos[63]) << 24
        guard offset >= 64 else { throw HitodeFailure.invalidWindowsExecutable }
        try file.seek(toOffset: offset)
        let pe = [UInt8](try file.read(upToCount: 26) ?? Data())
        guard pe.count == 26, pe[0..<4].elementsEqual([0x50, 0x45, 0, 0]) else {
            throw HitodeFailure.invalidWindowsExecutable
        }
        let machine = UInt16(pe[4]) | UInt16(pe[5]) << 8
        let optionalHeaderMagic = UInt16(pe[24]) | UInt16(pe[25]) << 8
        guard optionalHeaderMagic == 0x010b || optionalHeaderMagic == 0x020b else {
            throw HitodeFailure.invalidWindowsExecutable
        }
        guard machine == 0x014c, optionalHeaderMagic == 0x010b else {
            throw HitodeFailure.unsupportedWindowsArchitecture
        }
        let optionalHeaderSize = UInt16(pe[20]) | UInt16(pe[21]) << 8
        let characteristics = UInt16(pe[22]) | UInt16(pe[23]) << 8
        guard optionalHeaderSize >= 96, characteristics & 0x0002 != 0, characteristics & 0x2000 == 0,
              try file.seekToEnd() >= offset + 24 + UInt64(optionalHeaderSize) else {
            throw HitodeFailure.invalidWindowsExecutable
        }
    }

    static func validate(_ settings: HitodeGameSettings) throws {
        if let canvas = settings.canvas {
            guard HitodeCanvas.dimensionRange.contains(canvas.width),
                  HitodeCanvas.dimensionRange.contains(canvas.height) else {
                throw HitodeFailure.invalidCanvas
            }
        }
        guard settings.discImagePaths.count <= discDriveLetters.count else {
            throw HitodeFailure.tooManyDiscImages
        }
        for path in settings.discImagePaths {
            let image = URL(fileURLWithPath: path, isDirectory: false)
            try validateDiscImage(image)
        }
    }

    static func validateDiscImage(_ url: URL) throws {
        let extensionName = url.pathExtension.lowercased()
        guard supportedDiscImageExtensions.contains(extensionName), isReadableRegularFile(url) else {
            throw HitodeFailure.invalidDiscImage(url.lastPathComponent)
        }
        if let companion = ["ccd": "img", "mds": "mdf"][extensionName] {
            let stem = url.deletingPathExtension()
            guard isReadableRegularFile(stem.appendingPathExtension(companion))
                    || isReadableRegularFile(stem.appendingPathExtension(companion.uppercased())) else {
                throw HitodeFailure.invalidDiscImage(url.lastPathComponent)
            }
        }
    }

    static func arguments(
        for entry: URL,
        runtime: HitodeRuntimeSelection,
        settings: HitodeGameSettings,
        dataDirectory: URL,
        report: URL? = nil
    ) throws -> [String] {
        try runtime.validate()
        try validateLaunchEntry(entry)
        try validate(settings)

        let prefix = dataDirectory.deletingLastPathComponent().appendingPathComponent("Prefix", isDirectory: true)
        var arguments = [
            "--exe", entry.path,
            "--wine", runtime.wineURL.path,
            "--data-dir", dataDirectory.path,
            "--wine-prefix", prefix.path,
            "--codepage", settings.codePage.rawValue
        ]
        if settings.enableAudio { arguments.append("--audio") }
        if !settings.skipStartupWaits { arguments.append("--no-time-skip") }
        if settings.enableShaderModel3 { arguments.append("--d3d9-sm3") }
        if let canvas = settings.canvas {
            arguments += ["--width", String(canvas.width), "--height", String(canvas.height)]
        }
        if let report { arguments += ["--report", report.path] }
        for (drive, path) in zip(discDriveLetters, settings.discImagePaths) {
            arguments += ["--cdrom", "\(drive)=\(path)"]
        }
        return arguments
    }

    private static func isReadableRegularFile(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            && FileManager.default.isReadableFile(atPath: url.path)
    }
}
