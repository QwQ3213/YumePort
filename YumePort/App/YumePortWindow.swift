import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct YumePortWindow: View {
    @Environment(\.libraryAccent) private var accent
    let library: GameLibrary

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var searchFocused: Bool
    @AppStorage("libraryLayout") private var layout = LibraryLayout.featured
    @AppStorage("libraryOrder") private var order = LibraryOrder.imported
    @AppStorage("libraryFavoritesOnly") private var favoritesOnly = false
    @State private var selectedID: UUID?
    @State private var detailID: UUID?
    @State private var query = ""
    @State private var searchExpanded = false
    @State private var searchHovered = false

    @State private var importing = false
    @State private var editingGame = false
    @State private var showingStats = false

    private var filteredGames: [Game] {
        let matching = library.games.filter {
            (!favoritesOnly || $0.favorite == true) && MatchHighlight.matches($0.searchText, query: query, locale: locale)
        }
        switch order {
        case .imported:
            return matching
        case .title:
            return matching.sorted {
                $0.displayTitle.compare($1.displayTitle, options: [.caseInsensitive, .numeric], locale: locale) == .orderedAscending
            }
        case .recent:
            let dates = Dictionary(uniqueKeysWithValues: matching.map { ($0.id, library.lastPlayed(for: $0) ?? .distantPast) })
            return matching.sorted { dates[$0.id, default: .distantPast] > dates[$1.id, default: .distantPast] }
        case .playtime:
            let durations = Dictionary(uniqueKeysWithValues: matching.map { ($0.id, library.secondsPlayed(for: $0)) })
            return matching.sorted { durations[$0.id, default: 0] > durations[$1.id, default: 0] }
        }
    }

    private var detail: Game? {
        library.games.first { $0.id == detailID }
    }

    var body: some View {
        ZStack(alignment: .top) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: filteredGames.isEmpty)
                .ignoresSafeArea(.container, edges: .top)
            toolbar
                .padding(.vertical, 11)
                .background(YumePalette.surface.opacity(0.72))
                .background(.regularMaterial)
                .overlay(alignment: .bottom) { Divider() }
                .frame(maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea(.container, edges: .top)
        }
        .background(YumePalette.window)
        .foregroundStyle(.primary)
        .sheet(isPresented: $showingStats) {
            PlayStatsScreen(library: library)
        }
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(60)) }
                catch { break }
                library.checkpointPlaytime()
            }
        }
        .onExitCommand {
            if library.errorMessage != nil {
                library.errorMessage = nil
            } else if editingGame {
                editingGame = false
            } else if importing {
                showImport(false)
            } else if detail != nil {
                showDetail(nil)
            } else if searchExpanded || !query.isEmpty {
                dismissSearch()
            }
        }
        .glassModal(isPresented: editingGame) {
            if let detail {
                GameInfoEditor(game: detail, onDismiss: { editingGame = false }) { title, notes in
                    try library.updateDetails(for: detail, title: title, notes: notes)
                }
            }
        }
        .glassModal(isPresented: library.errorMessage != nil) {
            GlassMessageDialog(message: library.errorMessage ?? "") { library.errorMessage = nil }
        }
    }

    @ViewBuilder
    private var content: some View {
        if importing {
            GameImportScreen(onImport: addGame, importedEntries: library.importedEntries, onImportMultiple: addGames)
                .transition(.opacity)
        } else if let detail {
            GameDetailsScreen(game: detail, library: library) {
                play(detail)
            } onReveal: {
                reveal(detail)
            } onChooseCover: {
                chooseCover(for: detail)
            } onEdit: {
                editingGame = true
            }
            .transition(.opacity)
        } else {
            let games = filteredGames
            if let selected = games.first(where: { $0.id == selectedID }) ?? games.first {
                GameLibraryScreen(
                    games: games, selected: selected, query: query, isSearchFocused: searchFocused,
                    runningGameID: library.activeSession?.gameID,
                    layout: layout,
                    onSelect: { selectedID = $0.id },
                    onDetails: { showDetail($0) },
                    onPlay: play
                )
                .transition(.opacity)
            } else {
                noSearchResults.transition(.opacity)
            }
        }
    }

    private var noSearchResults: some View {
        VStack(spacing: 13) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 39, weight: .light))
                .foregroundStyle(YumePalette.secondary)
                .accessibilityHidden(true)
            Text("No Matching Games")
                .font(.title3.weight(.semibold))
            Text(favoritesOnly ? "Add favorites from a game’s details, or show all games." : "Try a different title or note.")
                .font(.callout)
                .foregroundStyle(YumePalette.secondary)
            Button {
                query = ""
                favoritesOnly = false
            } label: {
                if favoritesOnly {
                    Label("Show All Games", systemImage: "books.vertical")
                } else {
                    Label("Clear Search", systemImage: "xmark.circle")
                }
            }
            .nativeAction()
            .padding(.top, 7)
            .accessibilityIdentifier("clear-empty-search")
        }
        .multilineTextAlignment(.center)
        .padding(.top, 48)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            WindowControls()
            Button {
                if importing {
                    showImport(false)
                } else if detail != nil {
                    showDetail(nil)
                } else {
                    query = ""
                    searchFocused = false
                    selectedID = library.games.first?.id
                }
            } label: {
                Label("Library", systemImage: detail == nil && !importing ? "books.vertical" : "chevron.left")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 8)
                    .frame(height: YumePalette.toolbarControlHeight)
                    .fixedSize()
                    .contentShape(Capsule())
                    .foregroundStyle(accent.ink)
                    .toolbarHover()
            }
            .buttonStyle(.plain)
            .help(detail == nil && !importing ? "Go to First Game" : "Back to Library")
            .accessibilityIdentifier(detail == nil && !importing ? "show-library" : "back-to-library")
            if detail == nil && !importing {
                Divider().frame(height: 16)
                layoutPicker
                Spacer(minLength: 4)
                HStack(spacing: 10) {
                    libraryOptions
                    searchField
                }
                .animation(reduceMotion ? nil : .smooth(duration: 0.26), value: searchExpanded)
            } else {
                Spacer()
            }
            if !importing {
                Button { showImport(true) } label: {
                    toolbarCircleIcon("plus", prominent: true)
                }
                .buttonStyle(.plain)
                .keyboardShortcut("o", modifiers: .command)
                .accessibilityLabel("Import Game")
                .accessibilityIdentifier("import-game")
                .help("Import Game")
            }

            SettingsLink {
                toolbarCircleIcon("gearshape")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("show-settings")
            .help("Settings")
        }
        .padding(.leading, YumePalette.margin)
        .padding(.trailing, YumePalette.margin)
        .frame(height: YumePalette.toolbarControlHeight)
    }

    private func toolbarCircleIcon(_ name: String, prominent: Bool = false) -> some View {
        let height = YumePalette.toolbarControlHeight
        return Image(systemName: name)
            .toolbarIconLabel()
            .frame(width: height, height: height)
            .contentShape(Circle())
            .foregroundStyle(prominent ? accent.label : YumePalette.paper)
            .background(prominent && accent != .untinted ? accent.fill : YumePalette.secondary.opacity(0.09), in: Circle())
            .toolbarHover()
    }

    private var libraryOptions: some View {
        Menu {
            Picker("Sort Games", selection: $order) {
                Text("Import Order").tag(LibraryOrder.imported)
                Text("Title").tag(LibraryOrder.title)
                Text("Recently Played").tag(LibraryOrder.recent)
                Text("Most Played").tag(LibraryOrder.playtime)
            }
            Toggle("Favorites Only", isOn: $favoritesOnly)
            Divider()
            Button("Play Statistics", systemImage: "chart.bar") { showingStats = true }
        } label: {
            toolbarCircleIcon(favoritesOnly ? "star.fill" : "line.3.horizontal.decrease", prominent: favoritesOnly)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Sort and Filter Games")
        .accessibilityLabel("Sort and Filter Games")
    }

    private var layoutPicker: some View {
        let segmentWidth: CGFloat = 36
        let height = YumePalette.toolbarControlHeight
        let selectedSegment = LibraryLayout.allCases.firstIndex(of: layout) ?? 0

        return HStack(spacing: 0) {
            layoutButton(.featured, title: "Featured View", icon: "rectangle.bottomthird.inset.filled")
            layoutButton(.carousel, title: "Cover Carousel", icon: "rectangle.on.rectangle.angled")
            layoutButton(.grid, title: "Grid View", icon: "square.grid.2x2")
        }
        .frame(width: segmentWidth * CGFloat(LibraryLayout.allCases.count), height: height)
        .background(alignment: .leading) {
            Capsule()
                .fill(YumePalette.surface)
                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
                .frame(width: segmentWidth - 4, height: height - 6)
                .offset(x: segmentWidth * CGFloat(selectedSegment) + 2)
                .animation(reduceMotion ? nil : .spring(duration: 0.27, bounce: 0.1), value: layout)
        }
        .background(YumePalette.secondary.opacity(0.09), in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Library Layout")
        .accessibilityIdentifier("library-layout")
    }

    private func layoutButton(_ option: LibraryLayout, title: LocalizedStringKey, icon: String) -> some View {
        Button {
            layout = option
        } label: {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(layout == option ? accent.ink : YumePalette.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .toolbarHover()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(layout == option ? .isSelected : [])
        .help(Text(title))
    }

    private var searchField: some View {
        let height = YumePalette.toolbarControlHeight
        return HStack(spacing: 0) {
            Button {
                if searchExpanded { searchFocused = true }
                else { searchExpanded = true }
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(searchFocused || searchHovered ? accent.ink : YumePalette.paper)
                    .frame(width: height, height: height)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut("f", modifiers: .command)
            .accessibilityLabel("Search Library")
            .accessibilityIdentifier("open-library-search")
            .help("Search Library")
            if searchExpanded {
                TextField("Search Library", text: $query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                    .onAppear { searchFocused = true }
                    .onExitCommand { dismissSearch() }
                    .accessibilityIdentifier("library-search")
                    .transition(.opacity)
                if !query.isEmpty {
                    Button {
                        query = ""
                        searchFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(YumePalette.secondary)
                            .frame(width: 24, height: height)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear Search")
                }
            }
        }
        .font(.system(size: 13))
        .padding(.trailing, searchExpanded ? 8 : 0)
        .frame(minWidth: searchExpanded ? 120 : height, maxWidth: searchExpanded ? 320 : height,
               minHeight: height, maxHeight: height, alignment: .leading)
        .clipShape(Capsule())
        .background(YumePalette.secondary.opacity(searchHovered ? 0.16 : 0.09), in: Capsule())
        .background(accent.ink.opacity(searchFocused ? 0.07 : 0), in: Capsule())
        .overlay(alignment: .topTrailing) {
            if !searchExpanded && !query.isEmpty {
                Circle().fill(accent.ink).frame(width: 7, height: 7)
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            Capsule()
                .strokeBorder(accent.ink.opacity(searchFocused ? 0.65 : searchHovered ? 0.25 : 0), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .scaleEffect(searchHovered && !searchExpanded && !reduceMotion ? 1.035 : 1)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: searchHovered)
        .onHover { searchHovered = $0 }
        .background {
            if searchExpanded {
                SearchClickObserver { collapseSearch() }
            }
        }
        .onChange(of: searchFocused) { if !searchFocused { searchExpanded = false } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            collapseSearch()
        }
    }

    private func dismissSearch() {
        query = ""
        collapseSearch()
    }

    private func collapseSearch() {
        searchFocused = false
        searchExpanded = false
    }

    private func showDetail(_ game: Game?) {
        collapseSearch()
        if let game { selectedID = game.id }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.20)) {
            detailID = game?.id
        }
    }

    private func showImport(_ show: Bool) {
        collapseSearch()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.20)) {
            importing = show
        }
    }

    private func addGame(_ url: URL) throws {
        let game = try library.add(location: url)
        query = ""
        favoritesOnly = false
        selectedID = game.id
        showDetail(nil)
        showImport(false)
    }

    private func addGames(_ entries: [URL]) -> [String] {
        var errors = [String]()
        for entry in entries {
            do {
                let game = try library.add(location: entry)
                selectedID = game.id
                favoritesOnly = false
                query = ""
            } catch {
                errors.append(AppLanguage.text("\(entry.lastPathComponent) could not be imported. \(error.localizedDescription)"))
            }
        }
        return errors
    }

    private func play(_ game: Game) {
        if game.isDemo {
            showImport(true)
            return
        }
        if game.launchBackend == .kirikiri, library.runtimeURL == nil {
            RuntimeSelectionPanel.select(for: library) { result in
                switch result {
                case .success: play(game)
                case .failure(let error): library.errorMessage = error.localizedDescription
                }
            }
            return
        }
        do {
            try library.play(game)
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    private func chooseCover(for game: Game) {
        let panel = NSOpenPanel()
        panel.title = game.coverURL == nil ? AppLanguage.text("Add Cover") : AppLanguage.text("Change Cover")
        panel.prompt = AppLanguage.text("Choose")
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image]
        panel.directoryURL = try? library.gameFolder(for: game)
        LocalFilePanel.present(panel) { url in
            do {
                try library.setCover(url, for: game)
            } catch {
                library.errorMessage = error.localizedDescription
            }
        }
    }

    private func reveal(_ game: Game) {
        do {
            let path = try library.gameFolder(for: game)
            NSWorkspace.shared.activateFileViewerSelecting([path])
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }
}

private enum LibraryOrder: String {
    case imported
    case title
    case recent
    case playtime
}

// Observe only while expanded. Return the click unchanged so the target still receives it.
private struct SearchClickObserver: NSViewRepresentable {
    let onOutsideClick: () -> Void

    func makeNSView(context: Context) -> ObserverView {
        let view = ObserverView()
        view.monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak view] event in
            guard let view, let window = view.window else { return event }
            if event.window !== window || !view.bounds.contains(view.convert(event.locationInWindow, from: nil)) {
                DispatchQueue.main.async { onOutsideClick() }
            }
            return event
        }
        return view
    }

    func updateNSView(_ view: ObserverView, context: Context) {}

    static func dismantleNSView(_ view: ObserverView, coordinator: ()) {
        if let monitor = view.monitor { NSEvent.removeMonitor(monitor) }
    }

    final class ObserverView: NSView {
        var monitor: Any?
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
