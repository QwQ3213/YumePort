import SwiftUI

struct LibraryHeroBackdrop: View {
    let game: Game
    let captionHeight: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var layers: [ArtworkLayer]

    init(game: Game, captionHeight: CGFloat) {
        self.game = game
        self.captionHeight = captionHeight
        _layers = State(initialValue: [ArtworkLayer(game: game)])
    }

    var body: some View {
        GeometryReader { geometry in
            let artwork = artworkStack(width: geometry.size.width)
            if colorScheme == .light {
                lightShelfTransition(artwork, height: geometry.size.height)
            } else {
                ZStack {
                    artwork
                    artwork
                        .compositingGroup()
                        .blur(radius: 16, opaque: true)
                        .mask { blurMask }
                }
                .overlay { FeaturedArtworkScrim() }
                .overlay { shelfFade }
                .clipped()
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: game) { updateCover() }
        .onChange(of: reduceMotion) {
            if reduceMotion { updateCover() }
        }
    }

    private func lightShelfTransition(_ artwork: some View, height: CGFloat) -> some View {
        let start = Self.lightFadeStart(height: height, captionHeight: captionHeight)

        return ZStack {
            artwork
            // The overlapping masks increase the blur as the artwork approaches the shelf.
            artwork.compositingGroup().blur(radius: 5, opaque: true)
                .mask { edgeRamp(.white, from: start, through: 0.05...0.54) }
            artwork.compositingGroup().blur(radius: 13, opaque: true)
                .mask { edgeRamp(.white, from: start, through: 0.25...0.78) }
            artwork.compositingGroup().blur(radius: 25, opaque: true)
                .mask { edgeRamp(.white, from: start, through: 0.49...0.95) }

            edgeRamp(YumePalette.window.opacity(0.29), from: start, through: 0...0.61)
                .mask {
                    LinearGradient(
                        stops: [.init(color: .white, location: 0.18), .init(color: .clear, location: 0.62)],
                        startPoint: .leading, endPoint: .trailing
                    )
                }
            edgeRamp(YumePalette.window, from: start, through: 0.42...1)
        }
        .clipped()
    }

    static func lightFadeStart(height: CGFloat, captionHeight: CGFloat) -> CGFloat {
        let height = max(1, height)
        return 1 - min(height * 0.44, max(captionHeight - 12, 148)) / height
    }

    private func edgeRamp(_ color: Color, from start: CGFloat, through interval: ClosedRange<CGFloat>) -> LinearGradient {
        let edge = start + (1 - start) * interval.lowerBound
        let span = (1 - start) * (interval.upperBound - interval.lowerBound)
        return LinearGradient(
            stops: [
                .init(color: .clear, location: edge),
                .init(color: color.opacity(0.15), location: edge + span * 0.22),
                .init(color: color.opacity(0.50), location: edge + span * 0.50),
                .init(color: color.opacity(0.85), location: edge + span * 0.78),
                .init(color: color, location: edge + span)
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    private func artworkStack(width: CGFloat) -> some View {
        ZStack {
            ForEach(layers) { layer in
                cover(for: layer.game, width: width)
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
        }
    }

    private func cover(for game: Game, width: CGFloat) -> some View {
        GameArtwork(game: game, placeholderIconSize: 104)
            .background(YumePalette.window)
            .overlay {
                // A quiet, artwork-tinted glow inspired by React Bits' Aurora Blur.
                RadialGradient(
                    colors: [YumePalette.accent(for: game).opacity(0.22), .clear],
                    center: UnitPoint(x: 0.83, y: 0.76), startRadius: 0, endRadius: width * 0.48
                )
                .blendMode(.screen)
            }
    }

    private var blurMask: some View {
        // Gradual Blur's soft edge without blurring the middle of the artwork.
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.52),
                .init(color: .white.opacity(0.14), location: 0.64),
                .init(color: .white.opacity(0.50), location: 0.76),
                .init(color: .white, location: 0.93)
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    private var shelfFade: some View {
        // The fade belongs to the viewport so its edge stays in place during cover transitions.
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.48),
                .init(color: YumePalette.window.opacity(0.10), location: 0.59),
                .init(color: YumePalette.window.opacity(0.48), location: 0.76),
                .init(color: YumePalette.window.opacity(0.89), location: 0.91),
                .init(color: YumePalette.window, location: 1)
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    private func updateCover() {
        let next = ArtworkLayer(game: game)
        if reduceMotion {
            layers = [next]
            return
        }

        // Keep the visible blend as the base even if the selection changes again mid-fade.
        withAnimation(.easeInOut(duration: 0.42)) {
            layers.append(next)
        } completion: {
            guard layers.last?.id == next.id else { return }
            layers = [next]
        }
    }

    private struct ArtworkLayer: Identifiable {
        let id = UUID()
        let game: Game
    }
}
