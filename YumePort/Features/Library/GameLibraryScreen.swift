import SwiftUI

enum LibraryLayout: String, CaseIterable {
    case featured
    case carousel
    case grid
}

struct GameLibraryScreen: View {
    @Environment(\.libraryAccent) private var accent
    let games: [Game]
    let selected: Game
    let query: String
    let isSearchFocused: Bool
    let runningGameID: UUID?
    let layout: LibraryLayout
    let onSelect: (Game) -> Void
    let onDetails: (Game) -> Void
    let onPlay: (Game) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var shelfFocused: Bool
    @State private var captionHeight: CGFloat = 0
    @State private var featuredSize: CGSize = .zero

    private var selectedIndex: Int { games.firstIndex(where: { $0.id == selected.id }) ?? 0 }

    var body: some View {
        GeometryReader { geometry in
            let columnCount = max(1, Int((geometry.size.width - YumePalette.margin * 2 + 13) / (228 + 13)))
            ZStack(alignment: .top) {
                switch layout {
                case .grid:
                    grid(columnCount: columnCount)
                        .transition(layoutTransition(offset: 16))
                case .carousel:
                    GameCoverCarousel(
                        games: games, selected: selected, runningGameID: runningGameID,
                        onSelect: select, onDetails: onDetails, onPlay: onPlay
                    )
                    .transition(layoutTransition(offset: 10))
                case .featured:
                    let titleSize = min(72, max(40, geometry.size.width * 0.055))
                    let cardWidth = min(246, max(156, (geometry.size.width - YumePalette.margin * 2 - 52) / 5))
                    VStack(spacing: 0) {
                        featured(titleSize: titleSize)
                            .frame(maxHeight: .infinity)
                        shelf(cardWidth: cardWidth)
                    }
                    .transition(layoutTransition(offset: -16))
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.42), value: layout)
            .clipped()
            .focusable()
            .focused($shelfFocused)
            .focusEffectDisabled()
            .onAppear { if !isSearchFocused { shelfFocused = true } }
            .onKeyPress(.leftArrow) { step(-1) }
            .onKeyPress(.rightArrow) { step(1) }
            .onKeyPress(.home) { selectCarouselEdge(games.first) }
            .onKeyPress(.end) { selectCarouselEdge(games.last) }
            .onKeyPress(.upArrow) { layout == .grid ? step(-columnCount) : .ignored }
            .onKeyPress(.downArrow) { layout == .grid ? step(columnCount) : .ignored }
            .onKeyPress(.return) {
                onDetails(selected)
                return .handled
            }
            .onKeyPress(.space) {
                guard layout != .featured, runningGameID == nil else { return .ignored }
                onPlay(selected)
                return .handled
            }
        }
    }

    private func layoutTransition(offset: CGFloat) -> AnyTransition {
        guard !reduceMotion else { return .identity }
        let settling = AnyTransition(BlurReplaceTransition(configuration: .downUp))
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(y: offset)).combined(with: settling),
            removal: .opacity.combined(with: .scale(scale: 0.987)).combined(with: settling)
        )
    }

    private var shelfTitle: some View {
        HStack(spacing: 8) {
            Text(selected.isDemo ? "Sample Games" : "My Games")
            Text(games.count, format: .number)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(accent.ink)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(accent.ink.opacity(0.11), in: Capsule())
        }
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(YumePalette.paper)
            .accessibilityAddTraits(.isHeader)
    }

    private func grid(columnCount: Int) -> some View {
        let spacing: CGFloat = 13
        let columns = Array(repeating: GridItem(.flexible(), spacing: spacing), count: columnCount)

        return ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    shelfTitle
                    LazyVGrid(columns: columns, spacing: spacing) {
                        ForEach(games) { game in
                            CoverTile(
                                game: game, query: query, selected: game.id == selected.id, opensDetailsOnClick: true,
                                running: runningGameID == game.id, canPlay: runningGameID == nil,
                                onPrimary: { onPlay(game) }
                            ) {
                                select(game)
                            } onDetails: {
                                onDetails(game)
                            }
                            .aspectRatio(1 / 0.59, contentMode: .fit)
                            .id(game.id)
                            .transition(.opacity.combined(with: .offset(y: 6)))
                        }
                    }
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: games.map(\.id))
                }
                .padding(.horizontal, YumePalette.margin)
                .padding(.top, 68)
                .padding(.bottom, 24)
            }
            .accessibilityIdentifier("library-grid")
            .onChange(of: selected.id) {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                    reader.scrollTo(selected.id)
                }
            }
        }
    }

    private func featured(titleSize: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            LibraryHeroBackdrop(game: selected, captionHeight: captionHeight)
            VStack(alignment: .leading, spacing: 14) {
                FeaturedArtworkCaption(
                    game: selected, size: titleSize, viewport: featuredSize, captionHeight: captionHeight
                )
                HStack(spacing: 12) {
                    GamePrimaryButton(game: selected, running: runningGameID == selected.id) {
                        onPlay(selected)
                    }
                    Button {
                        onDetails(selected)
                    } label: {
                        Label("Details", systemImage: "arrow.up.right")
                            .gameActionLabel()
                    }
                    .nativeAction()
                    .accessibilityIdentifier("game-details")
                }
            }
            .frame(maxWidth: 560, alignment: .leading)
            .padding(.leading, YumePalette.margin)
            .padding(.trailing, YumePalette.margin)
            .padding(.bottom, 20)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { captionHeight = $0 }
        }
        .coordinateSpace(name: FeaturedArtworkCaption.coordinateSpace)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { featuredSize = $0 }
    }

    private func shelf(cardWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                shelfTitle
                Spacer()
                if games.count > 1 {
                    Button { _ = step(-1) } label: {
                        Image(systemName: "chevron.left").toolbarIconLabel()
                    }
                        .nativeIconButton()
                        .disabled(selectedIndex == 0)
                        .help("Previous Cover")
                        .accessibilityLabel("Previous Cover")
                        .accessibilityIdentifier("previous-cover")
                    Button { _ = step(1) } label: {
                        Image(systemName: "chevron.right").toolbarIconLabel()
                    }
                        .nativeIconButton()
                        .disabled(selectedIndex == games.count - 1)
                        .help("Next Cover")
                        .accessibilityLabel("Next Cover")
                        .accessibilityIdentifier("next-cover")
                }
            }
            .frame(minHeight: YumePalette.toolbarControlHeight)
            .padding(.horizontal, YumePalette.margin)

            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 13) {
                        ForEach(games) { game in
                            CoverTile(game: game, query: query, selected: game.id == selected.id) {
                                select(game)
                            } onDetails: {
                                onDetails(game)
                            }
                            .frame(width: cardWidth, height: cardWidth * 0.59)
                            .id(game.id)
                            .transition(.opacity.combined(with: .offset(y: 6)))
                        }
                    }
                    .padding(.vertical, 7)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: games.map(\.id))
                }
                .contentMargins(.horizontal, YumePalette.margin, for: .scrollContent)
                .scrollIndicators(.hidden)
                .frame(height: cardWidth * 0.59 + 14)
                .onChange(of: selected.id) {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                        reader.scrollTo(selected.id)
                    }
                }
            }
        }
        .padding(.bottom, 16)
        .background(YumePalette.window)
    }

    private func select(_ game: Game) {
        shelfFocused = true
        onSelect(game)
    }

    private func step(_ offset: Int) -> KeyPress.Result {
        let target = layout == .carousel && games.count > 2
            ? (selectedIndex + offset + games.count) % games.count
            : selectedIndex + offset
        if games.indices.contains(target) {
            select(games[target])
        }
        return .handled
    }

    private func selectCarouselEdge(_ game: Game?) -> KeyPress.Result {
        guard layout == .carousel, let game else { return .ignored }
        select(game)
        return .handled
    }
}

private struct CoverTile: View {
    @Environment(\.libraryAccent) private var accent
    let game: Game
    let query: String
    let selected: Bool
    var opensDetailsOnClick = false
    var running = false
    var canPlay = false
    var onPrimary: (() -> Void)?
    let onSelect: () -> Void
    let onDetails: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false
    private let shape = RoundedRectangle(cornerRadius: 14)

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: opensDetailsOnClick ? onDetails : onSelect) {
                artwork
            }
            .buttonStyle(.plain)
            .simultaneousGesture(TapGesture(count: 2).onEnded {
                if !opensDetailsOnClick { onDetails() }
            })
            .accessibilityLabel(game.displayTitle)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("cover-\(game.title)")
            .accessibilityAction(named: Text("Open Details"), onDetails)
            .accessibilityActions {
                if let onPrimary, canPlay {
                    Button(game.isDemo ? "Import Game" : "Play", action: onPrimary)
                }
            }

            if hovered {
                Button(action: onDetails) {
                    Image(systemName: "arrow.up.right")
                        .toolbarIconLabel()
                }
                .nativeIconButton()
                .padding(8)
                .help("Open Details")
                .accessibilityLabel("Open Details")
                .accessibilityIdentifier("cover-details-\(game.title)")
                .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: -4)))
            }
        }
        .overlay {
            if hovered, let onPrimary {
                GamePrimaryButton(game: game, running: running, action: onPrimary)
                    .disabled(!canPlay)
                    .accessibilityIdentifier("grid-primary-\(game.title)")
                    .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: 5)))
            }
        }
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.17), value: hovered)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.20), value: selected)
    }

    private var artwork: some View {
        ZStack(alignment: .bottomLeading) {
            GameArtwork(game: game)
                .brightness(hovered ? (onPrimary == nil ? 0.045 : -0.08) : 0)
            LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .center, endPoint: .bottom)
            MatchHighlight(title: game.displayTitle, query: query)
                .foregroundStyle(.white)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(
                selected ? accent.ink : Color.white.opacity(hovered ? 0.35 : 0.12),
                lineWidth: selected ? 3 : 1
            )
            .allowsHitTesting(false)
        }
        .contentShape(shape)
    }
}

