import AppKit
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
    @State private var showSaves = false
    @State private var showVNDB = false
    @State private var showLaunchSettings = false
    @State private var removeConfirmation = false

    private var running: Bool { library.activeSession?.gameID == game.id }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottomLeading) {
                FeaturedGameArtwork(game: game, captionHeight: captionHeight)
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(game.isDemo ? "Sample Game" : game.launchBackend == .hitode ? "Windows Game" : "KiriKiri", systemImage: "gamecontroller")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(YumePalette.accent(for: game))
                        FeaturedGameTitle(
                            game: game,
                            size: min(78, max(42, geometry.size.width * 0.063))
                        )
                        .accessibilityIdentifier("details-title")
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) {
                                GamePrimaryButton(game: game, running: running, action: onPlay)
                                detailsActions
                            }
                            VStack(alignment: .leading, spacing: 10) {
                                GamePrimaryButton(game: game, running: running, action: onPlay)
                                HStack(spacing: 10) { detailsActions }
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
        .sheet(isPresented: $showSaves) {
            GameSaveBackupsPanel(gameID: game.id,
                                 configuredFolder: game.saveFolderPath.map { URL(fileURLWithPath: $0, isDirectory: true) },
                                 gameFolder: game.folderURL, storageDirectory: library.saveBackupStorage,
                                 managedGameData: library.managedSaveRoot(for: game),
                                 onChooseFolder: { try library.setSaveFolder($0, for: game) },
                                 onDismiss: { showSaves = false })
        }
        .sheet(isPresented: $showVNDB) {
            VNDBEditor(game: game, library: library)
        }
        .sheet(isPresented: $showLaunchSettings) {
            HitodeGameSettingsScreen(game: game, library: library)
        }
        .confirmationDialog("Remove from Library?", isPresented: $removeConfirmation) {
            Button("Remove from Library", role: .destructive) { update { try library.removeFromLibrary(game) } }
        } message: {
            Text("Your files, settings, and play history are preserved. Import the same entry again to restore it.")
        }
    }

    @ViewBuilder
    private var detailsActions: some View {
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
            Button {
                showVNDB = true
            } label: {
                Label("VNDB", systemImage: game.vndb == nil ? "link" : "link.circle.fill")
                    .gameActionLabel()
            }
            .nativeAction()
            .accessibilityIdentifier("game-vndb-metadata")
            gameActions
        }
    }

    private var gameActions: some View {
        Menu {
            Button {
                update { try library.toggleFavorite(game) }
            } label: {
                if game.favorite == true {
                    Label("Remove from Favorites", systemImage: "star.slash")
                } else {
                    Label("Add to Favorites", systemImage: "star")
                }
            }
            Button {
                showSaves = true
            } label: {
                Label("Save Backups", systemImage: "externaldrive")
            }
            .disabled(library.activeSession != nil)
            if game.launchBackend == .hitode {
                Button {
                    showLaunchSettings = true
                } label: {
                    Label("Windows Launch Settings", systemImage: "slider.horizontal.3")
                }
                if let report = library.hitodeReport(for: game) {
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([report])
                    } label: {
                        Label("Show Windows Launch Report", systemImage: "doc.text.magnifyingglass")
                    }
                }
            }
            Button(action: chooseNewFolder) {
                Label("Relink Game Folder", systemImage: "folder.badge.plus")
            }
            .disabled(running)
            Divider()
            Button(role: .destructive) {
                removeConfirmation = true
            } label: {
                Label("Remove from Library", systemImage: "minus.circle")
            }
            .disabled(running)
        } label: {
            Image(systemName: "ellipsis")
                .toolbarIconLabel()
                .frame(width: YumePalette.toolbarControlHeight, height: YumePalette.toolbarControlHeight)
                .contentShape(Circle())
                .glassSurface(.circle, interactive: true, style: YumePalette.controlGlass)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("More Game Actions")
        .accessibilityLabel("More Game Actions")
    }

    private func chooseNewFolder() {
        let panel = NSOpenPanel()
        panel.title = AppLanguage.text("Relink Game Folder")
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        LocalFilePanel.present(panel) { url in update { try library.relink(game, to: url) } }
    }

    private func update(_ change: () throws -> Void) {
        do { try change() }
        catch { library.errorMessage = error.localizedDescription }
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
            infoPanel("Last Played", icon: "calendar") {
                if let lastPlayed = library.lastPlayed(for: game) {
                    Text(lastPlayed, format: .dateTime.year().month().day())
                        .font(.callout)
                        .lineLimit(1)
                } else {
                    Text("Never Played")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 133)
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
