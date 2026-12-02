import AppKit
import SwiftUI

struct FeaturedArtworkCaption: View {
    static let coordinateSpace = "featured-artwork"

    let game: Game
    let size: CGFloat
    let viewport: CGSize
    let captionHeight: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var titleBounds: CGRect = .zero
    @State private var badgeBounds: CGRect = .zero
    @State private var artwork: ArtworkSample?

    var body: some View {
        let titleInk = ink(in: titleBounds)
        let badgeInk = ink(in: badgeBounds)

        VStack(alignment: .leading, spacing: 14) {
            if !game.isDemo {
                Label(game.launchBackend == .hitode ? "Windows Game" : "KiriKiri", systemImage: "gamecontroller")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(badgeInk.color)
                    .shadow(color: badgeInk.shadow, radius: 2)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.coordinateSpace)) } action: {
                        badgeBounds = $0
                    }
            }

            ZStack(alignment: .leading) {
                FeaturedGameTitle(game: game, size: size, color: titleInk.color)
                    .shadow(color: titleInk.shadow, radius: 4, y: 1)
                    .accessibilityIdentifier("featured-title")
                    .id(game.displayTitle)
                    .transition(reduceMotion ? .identity : AnyTransition(BlurReplaceTransition(configuration: .downUp)))
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.30), value: game.displayTitle)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.coordinateSpace)) } action: {
                titleBounds = $0
            }
        }
        .task(id: game) {
            let image: NSImage?
            if let name = game.demoArtwork {
                image = NSImage(named: NSImage.Name(name))
            } else {
                image = game.coverURL.flatMap(NSImage.init(contentsOf:))
            }
            artwork = image?.cgImage(forProposedRect: nil, context: nil, hints: nil).flatMap(ArtworkSample.init)
        }
    }

    private func ink(in bounds: CGRect) -> (color: Color, shadow: Color) {
        let dark = colorScheme == .dark
        let contrast = artwork?.ink(in: bounds, viewport: viewport, captionHeight: captionHeight, dark: dark)
        let white = contrast?.white ?? dark
        let shadow = (white ? Color.black : .white).opacity(contrast?.needsShadow == true ? 0.7 : 0)
        return (white ? .white : .black, shadow)
    }
}

private struct ArtworkSample {
    private static let dimension = 48
    let size: CGSize
    let pixels: [UInt8]

    init?(_ image: CGImage) {
        size = CGSize(width: image.width, height: image.height)
        let dimension = Self.dimension
        var bytes = [UInt8](repeating: 0, count: dimension * dimension * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: dimension, height: dimension,
                                          bitsPerComponent: 8, bytesPerRow: dimension * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: dimension, height: dimension))
            return true
        }
        guard drawn else { return nil }
        pixels = bytes
    }

    func ink(in title: CGRect, viewport: CGSize, captionHeight: CGFloat, dark: Bool) -> (white: Bool, needsShadow: Bool)? {
        guard viewport.width > 0, viewport.height > 0, title.width > 0, title.height > 0 else { return nil }
        let scale = max(viewport.width / size.width, viewport.height / size.height)
        let fitted = CGSize(width: size.width * scale, height: size.height * scale)
        let cropX = (fitted.width - viewport.width) / 2
        let cropY = (fitted.height - viewport.height) / 2
        let fadeStart = LibraryHeroBackdrop.lightFadeStart(height: viewport.height, captionHeight: captionHeight)

        // Judge contrast across the title, so small highlights do not dictate the color.
        let samples = (0..<7).flatMap { row in
            (0..<16).map { column in
                let x = title.minX + title.width * (Double(column) + 0.5) / 16
                let y = title.minY + title.height * (Double(row) + 0.5) / 7
                let index = (sampleIndex((y + cropY) / fitted.height) * Self.dimension
                             + sampleIndex((x + cropX) / fitted.width)) * 4
                let horizontal = x / viewport.width
                let vertical = y / viewport.height
                let fadeProgress = (vertical - fadeStart) / (1 - fadeStart)
                let wash = smooth((fadeProgress - 0.42) / 0.58)
                let localWash = 0.29 * smooth(fadeProgress / 0.61) * (1 - clamped((horizontal - 0.18) / 0.44))
                let fade = wash + localWash * (1 - wash)
                let dim = clamped(0.88 - horizontal * 1.06)
                let canvas = dark ? 0.065 : 0.94
                let transparency = 1 - Double(pixels[index + 3]) / 255
                let rgb = (0..<3).map { channel in
                    let original = Double(pixels[index + channel]) / 255 + canvas * transparency
                    let blended = dark ? original * (1 - dim) : original * (1 - fade) + canvas * fade
                    return blended <= 0.04045 ? blended / 12.92 : pow((blended + 0.055) / 1.055, 2.4)
                }
                return rgb[0] * 0.2126 + rgb[1] * 0.7152 + rgb[2] * 0.0722
            }
        }.sorted()

        let blackContrast = (samples[samples.count / 5] + 0.05) / 0.05
        let whiteContrast = 1.05 / (samples[samples.count * 4 / 5] + 0.05)
        return (whiteContrast > blackContrast, max(blackContrast, whiteContrast) < 4.5)
    }

    private func sampleIndex(_ fraction: CGFloat) -> Int {
        min(Self.dimension - 1, Int(clamped(fraction) * CGFloat(Self.dimension)))
    }

    private func clamped(_ value: CGFloat) -> CGFloat {
        min(1, max(0, value))
    }

    private func smooth(_ value: CGFloat) -> CGFloat {
        let t = clamped(value)
        return t * t * (3 - 2 * t)
    }
}
