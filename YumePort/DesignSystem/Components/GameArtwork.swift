import SwiftUI

struct GameArtwork: View {
    let game: Game
    var placeholderIconSize: CGFloat = 34

    var body: some View {
        GeometryReader { geometry in
            if let image = artwork {
                image
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
            } else {
                ZStack(alignment: .center) {
                    LinearGradient(
                        colors: [
                            YumePalette.ambient,
                            YumePalette.window
                        ],
                        startPoint: .topTrailing, endPoint: .bottomLeading
                    )
                    Image(systemName: "books.vertical")
                        .font(.system(size: placeholderIconSize, weight: .ultraLight))
                        .foregroundStyle(YumePalette.secondary.opacity(0.42))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var artwork: Image? {
        if let name = game.demoArtwork {
            return Image(name)
        }
        if let coverURL = game.coverURL, let image = NSImage(contentsOf: coverURL) {
            return Image(nsImage: image)
        }
        return nil
    }
}

struct FeaturedGameArtwork: View {
    let game: Game
    var captionHeight: CGFloat = 0
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let artwork = GameArtwork(game: game, placeholderIconSize: 104)
        if colorScheme == .light {
            artwork.modifier(LightArtworkTransition(captionHeight: captionHeight))
        } else {
            artwork
                .overlay { FeaturedArtworkScrim() }
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.60),
                            .init(color: YumePalette.window.opacity(0.27), location: 0.86),
                            .init(color: YumePalette.window.opacity(0.84), location: 1)
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                }
        }
    }
}

struct LightArtworkTransition: ViewModifier {
    let captionHeight: CGFloat

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { geometry in
                let height = max(1, geometry.size.height)
                let caption = captionHeight > 0 ? captionHeight : min(height * 0.42, 160)
                let leadingEdge = max(0, 1 - (caption + 16) / height)
                let bottomEdge = max(leadingEdge, 1 - 104 / height)
                ZStack {
                    // React Bits Gradual Blur increases blur toward the edge using stacked masks.
                    content.blur(radius: 5, opaque: true)
                        .mask {
                            ramp(from: leadingEdge, color: .white).mask { captionWidth }
                        }
                    content.blur(radius: 16, opaque: true)
                        .mask { ramp(from: bottomEdge, color: .white) }
                    captionVeil(from: leadingEdge)
                        .mask { captionWidth }
                    ramp(from: bottomEdge, color: YumePalette.window)
                }
                .clipped()
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func captionVeil(from start: CGFloat) -> some View {
        let span = 1 - start
        return LinearGradient(stops: [
            .init(color: .clear, location: start),
            .init(color: YumePalette.window.opacity(0.34), location: start + span * 0.25),
            .init(color: YumePalette.window.opacity(0.64), location: start + span * 0.56),
            .init(color: YumePalette.window.opacity(0.75), location: 1)
        ], startPoint: .top, endPoint: .bottom)
    }

    private var captionWidth: some View {
        LinearGradient(stops: [
            .init(color: .white, location: 0),
            .init(color: .white, location: 0.23),
            .init(color: .white.opacity(0.35), location: 0.47),
            .init(color: .clear, location: 0.70)
        ], startPoint: .leading, endPoint: .trailing)
    }

    private func ramp(from start: CGFloat, color: Color) -> some View {
        let span = 1 - start
        return LinearGradient(stops: [
            .init(color: .clear, location: start),
            .init(color: color.opacity(0.14), location: start + span * 0.25),
            .init(color: color.opacity(0.55), location: start + span * 0.57),
            .init(color: color.opacity(0.88), location: start + span * 0.82),
            .init(color: color, location: 1)
        ], startPoint: .top, endPoint: .bottom)
    }
}

struct FeaturedArtworkScrim: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .black.opacity(0.88), location: 0),
                .init(color: .black.opacity(0.63), location: 0.27),
                .init(color: .black.opacity(0.12), location: 0.68),
                .init(color: .clear, location: 1)
            ],
            startPoint: .leading, endPoint: .trailing
        )
    }
}

struct FeaturedGameTitle: View {
    let game: Game
    let size: CGFloat
    var color = YumePalette.paper

    var body: some View {
        Text(game.displayTitle)
            .font(.system(size: size, weight: .regular, design: .serif).italic())
            .foregroundStyle(color)
            .lineLimit(2)
            .minimumScaleFactor(0.58)
            .accessibilityAddTraits(.isHeader)
    }
}
