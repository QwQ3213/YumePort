import SwiftUI

struct GameDetailsScreen: View {
    let game: Game
    let library: GameLibrary
    let onPlay: () -> Void
    let onReveal: () -> Void
    let onChooseCover: () -> Void
    let onEdit: () -> Void
    @Environment(\.locale) private var locale
    @State private var captionHeight: CGFloat = 0

    private var running: Bool { library.activeSession?.gameID == game.id }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottomLeading) {
                FeaturedGameArtwork(game: game, captionHeight: captionHeight)
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(game.isDemo ? "Sample Game" : "KiriKiri", systemImage: "gamecontroller")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(YumePalette.accent(for: game))
                        FeaturedGameTitle(
                            game: game,
                            size: min(78, max(42, geometry.size.width * 0.063))
                        )
                        .accessibilityIdentifier("details-title")
                        HStack(spacing: 12) {
                            GamePrimaryButton(game: game, running: running, action: onPlay)
                            if !game.isDemo {
                                Button(action: onChooseCover) {
                                    Label(game.coverURL == nil ? "Add Cover" : "Change Cover", systemImage: "photo")
                                        .gameActionLabel()
                                }
                                .nativeAction()
                                .accessibilityIdentifier("choose-game-cover")
                                Button(action: onEdit) {
                                    Label("Edit Game", systemImage: "square.and.pencil")
                                        .gameActionLabel()
                                }
                                .nativeAction()
                                .accessibilityIdentifier("edit-game-info")
                            }
                        }
                    }
                    .frame(maxWidth: 600, alignment: .leading)
                    information
                    if let notes = game.notes {
                        VStack(alignment: .leading, spacing: 5) {
                            Label("Notes", systemImage: "note.text")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(YumePalette.accent(for: game))
                            Text(notes)
                                .font(.system(size: 13))
                                .foregroundStyle(YumePalette.paper)
                                .lineLimit(2)
                                .accessibilityIdentifier("game-notes")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 17)
                        .padding(.vertical, 13)
                        .glassSurface(.rect(cornerRadius: 19), tint: YumePalette.surface.opacity(0.35),
                                      style: YumePalette.panelGlass)
                    }
                }
                .padding(.horizontal, YumePalette.margin)
                .padding(.bottom, 26)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { captionHeight = $0 }
            }
            .clipped()
        }
    }

    private var information: some View {
        HStack(alignment: .top, spacing: 12) {
            infoPanel("Total Playtime", icon: "clock") {
                if running {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in durationLabel }
                } else {
                    durationLabel
                }
            }
            .frame(width: 210)
            infoPanel("Game Folder", icon: "folder") {
                if let path = game.folderPath {
                    HStack(spacing: 12) {
                        Text(path)
                            .font(.system(size: 13))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                            .help(path)
                            .accessibilityIdentifier("game-folder-path")
                        Spacer(minLength: 4)
                        Button(action: onReveal) {
                            Label("Show in Finder", systemImage: "arrow.up.right.square")
                        }
                        .nativeAction()
                        .fixedSize()
                        .accessibilityIdentifier("reveal-game-folder")
                    }
                } else {
                    Text("Sample artwork")
                        .font(.system(size: 13))
                        .foregroundStyle(YumePalette.secondary)
                }
            }
        }
    }

    private func infoPanel<Content: View>(
        _ title: LocalizedStringKey, icon: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(title, systemImage: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(YumePalette.accent(for: game))
            content()
                .frame(height: 41, alignment: .center)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 17)
        .padding(.vertical, 13)
        .glassSurface(.rect(cornerRadius: 19), tint: YumePalette.surface.opacity(0.35),
                      style: YumePalette.panelGlass)
    }

    private var durationLabel: some View {
        let duration = Duration.seconds(Int(library.secondsPlayed(for: game)))
        let format = Duration.UnitsFormatStyle(allowedUnits: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2)
        return Text(duration.formatted(format.locale(locale)))
            .font(.system(size: 26, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(YumePalette.paper)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityIdentifier("game-playtime")
    }
}
