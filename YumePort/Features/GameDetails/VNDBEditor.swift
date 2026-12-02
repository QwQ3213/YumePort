import SwiftUI

struct VNDBEditor: View {
    let game: Game
    let library: GameLibrary
    @Environment(\.dismiss) private var dismiss
    @State private var query: String
    @State private var searchedQuery = ""
    @State private var page = 1
    @State private var results: VNDBSearchPage?
    @State private var selectedID: String?
    @State private var message: String?
    @State private var request: Task<Void, Never>?

    init(game: Game, library: GameLibrary) {
        self.game = game
        self.library = library
        _query = State(initialValue: game.displayTitle)
    }

    private var linked: VNDBMetadata? {
        library.document.games.first { $0.id == game.id }?.vndb
    }

    private var selected: VNDBMetadata? {
        results?.results.first { $0.id == selectedID }
    }

    private var isBusy: Bool { request != nil }

    var body: some View {
        GlassDialog(width: 580) {
            VStack(alignment: .leading, spacing: 15) {
                GlassDialogTitle(title: "Link VNDB Metadata", icon: "link")

                if let linked {
                    linkedEntry(linked)
                    Divider()
                }

                HStack {
                    TextField("Name, VNDB ID, or link", text: $query)
                        .textFieldStyle(.plain)
                        .padding(9)
                        .dialogField()
                        .onSubmit(search)
                        .accessibilityIdentifier("vndb-query")
                    Button(action: search) { Label("Search VNDB", systemImage: "magnifyingglass") }
                        .nativeAction()
                        .disabled(isBusy || query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Text("Only the search text is sent to VNDB.")
                    .font(.caption)
                    .foregroundStyle(YumePalette.secondary)

                if let results {
                    searchResults(results)
                }

                if let message {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(YumePalette.secondary)
                        .textSelection(.enabled)
                }

                HStack {
                    if isBusy {
                        ProgressView().controlSize(.small).accessibilityLabel("Contacting VNDB…")
                    }
                    Spacer()
                    Button { dismiss() } label: { Label("Done", systemImage: "checkmark") }
                        .nativeAction()
                        .keyboardShortcut(.cancelAction)
                    if let selected {
                        Button {
                            run { try await associate(selected) }
                        } label: { Label("Link Selected Entry", systemImage: "link.badge.plus") }
                        .nativeAction(primary: true)
                        .disabled(isBusy)
                        .accessibilityIdentifier("vndb-link-selected")
                    }
                }
            }
        }
        .onDisappear { request?.cancel() }
    }

    private func linkedEntry(_ metadata: VNDBMetadata) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            VNDBEntryLabel(metadata: metadata)
            if let summary = metadata.summary, !summary.isEmpty {
                ScrollView {
                    Text(verbatim: summary)
                        .font(.callout)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 100)
            }
            HStack {
                Link(destination: metadata.websiteURL) {
                    Label("Open on VNDB", systemImage: "arrow.up.right.square")
                }
                Spacer()
                Button("Refresh Metadata") {
                    run {
                        let recent = try await VNDBClient.shared.search(metadata.id)
                        guard let entry = recent.results.first(where: { $0.id == metadata.id }) else {
                            throw VNDBFailure.entryUnavailable
                        }
                        try await associate(entry)
                    }
                }
                .nativeAction(size: .regular)
                .disabled(isBusy)
                Button("Unlink Metadata", role: .destructive) {
                    do {
                        try library.setVNDBMetadata(nil, for: game)
                        message = nil
                    } catch {
                        message = error.localizedDescription
                    }
                }
                .nativeAction(size: .regular)
                .disabled(isBusy)
            }
        }
    }

    private func searchResults(_ results: VNDBSearchPage) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if results.results.isEmpty {
                Text("No visual novels found.")
                    .foregroundStyle(YumePalette.secondary)
            } else {
                List(selection: $selectedID) {
                    ForEach(results.results) { entry in
                        VNDBEntryLabel(metadata: entry)
                            .padding(.vertical, 4)
                            .listRowBackground(Color.clear)
                            .tag(entry.id)
                    }
                }
                .scrollContentBackground(.hidden)
                .dialogField()
                .frame(height: 210)
                .accessibilityIdentifier("vndb-results")
            }
            if page > 1 || results.more {
                HStack {
                    Button("Previous Page") { fetch(searchedQuery, page: page - 1) }
                        .nativeAction(size: .regular)
                        .disabled(isBusy || page == 1)
                    Text(page.formatted()).monospacedDigit()
                    Button("Next Page") { fetch(searchedQuery, page: page + 1) }
                        .nativeAction(size: .regular)
                        .disabled(isBusy || !results.more)
                }
            }
        }
    }

    private func search() {
        fetch(query, page: 1)
    }

    private func fetch(_ text: String, page: Int) {
        run {
            let match = try await VNDBClient.shared.search(text, page: page)
            try Task.checkCancellation()
            searchedQuery = text
            self.page = page
            results = match
            selectedID = nil
        }
    }

    private func associate(_ metadata: VNDBMetadata) async throws {
        var cover: Data?
        do {
            cover = try await VNDBClient.shared.coverData(for: metadata)
        } catch {
            try Task.checkCancellation()
            message = VNDBFailure.invalidCover.localizedDescription
        }
        try Task.checkCancellation()
        do {
            try library.setVNDBMetadata(metadata, coverData: cover, for: game)
        } catch LibraryFailure.invalidCover {
            try library.setVNDBMetadata(metadata, for: game)
            message = VNDBFailure.invalidCover.localizedDescription
        }
        selectedID = nil
    }

    private func run(_ operation: @escaping @MainActor () async throws -> Void) {
        guard request == nil else { return }
        message = nil
        request = Task {
            defer { request = nil }
            do {
                try await operation()
            } catch {
                guard !Task.isCancelled else { return }
                message = error.localizedDescription
            }
        }
    }
}

private struct VNDBEntryLabel: View {
    let metadata: VNDBMetadata

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: metadata.title)
                .font(.headline)
            if let alternate = metadata.alternateTitle, alternate != metadata.title {
                Text(verbatim: alternate)
                    .font(.subheadline)
            }
            Text(verbatim: details)
                .font(.caption)
                .foregroundStyle(YumePalette.secondary)
        }
    }

    private var details: String {
        var values = [metadata.id]
        if let release = metadata.releaseDate {
            values.append(release)
        }
        values.append(contentsOf: metadata.developers.map(\.name))
        return values.joined(separator: " · ")
    }
}
