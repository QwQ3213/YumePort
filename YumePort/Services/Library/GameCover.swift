import Foundation
import ImageIO
import UniformTypeIdentifiers

enum GameCover {
    static func find(in files: [URL]) -> String? {
        let byName = Dictionary(grouping: files) { $0.lastPathComponent.lowercased() }
        for name in ["cover", "folder", "artwork", "banner", "title", "icon"] {
            for ext in ["jpg", "jpeg", "png", "webp", "heic"] {
                guard let file = byName["\(name).\(ext)"]?.first else { continue }
                if let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                   CGImageSourceCopyPropertiesAtIndex(source, 0, nil) != nil {
                    return file.lastPathComponent
                }
            }
        }
        return nil
    }

    static func save(_ image: URL, to file: URL) throws {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2400
        ]
        guard let source = CGImageSourceCreateWithURL(image as CFURL, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw LibraryFailure.invalidCover
        }

        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, thumbnail, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }

        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (data as Data).write(to: file, options: .atomic)
    }
}
