import AppKit
import SwiftUI

enum YumePalette {
    static let darkCanvas = Color(red: 0.055, green: 0.063, blue: 0.075)
    static let artworkText = Color(red: 0.944, green: 0.921, blue: 0.876)
    static let window = adaptive(light: NSColor(srgbRed: 0.93, green: 0.94, blue: 0.96, alpha: 1), dark: NSColor(darkCanvas))
    static let surface = adaptive(light: .white, dark: NSColor(srgbRed: 0.085, green: 0.094, blue: 0.109, alpha: 1))
    static let paper = adaptive(light: NSColor(srgbRed: 0.15, green: 0.17, blue: 0.22, alpha: 1), dark: NSColor(artworkText))
    static let secondary = adaptive(light: NSColor(srgbRed: 0.32, green: 0.35, blue: 0.42, alpha: 1),
                                   dark: NSColor(srgbRed: 0.68, green: 0.70, blue: 0.74, alpha: 1))
    static let ambient = adaptive(light: NSColor(srgbRed: 0.72, green: 0.79, blue: 0.96, alpha: 1),
                                 dark: NSColor(srgbRed: 0.12, green: 0.17, blue: 0.27, alpha: 1))
    static let margin: CGFloat = 34
    static let toolbarControlHeight: CGFloat = 32

    static let controlGlass = GlassSurface.Style(specular: 0.72, shadow: 0, solidFill: surface)
    static let panelGlass = GlassSurface.Style(specular: 0.57, shadow: 0.13, solidFill: surface)

    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
    }

    static func accent(for game: Game) -> Color {
        switch game.demoArtwork {
        case "EveningTide": Color(red: 0.99, green: 0.65, blue: 0.43)
        case "SnowboundTracks": Color(red: 0.66, green: 0.83, blue: 0.99)
        case "CedarLane": Color(red: 0.80, green: 0.88, blue: 0.53)
        case "RainyCanal": Color(red: 0.45, green: 0.80, blue: 0.94)
        case "HarborLantern": Color(red: 0.86, green: 0.71, blue: 0.97)
        default: paper
        }
    }
}
