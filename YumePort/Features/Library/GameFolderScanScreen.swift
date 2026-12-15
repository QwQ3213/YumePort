import SwiftUI

struct GameFolderScanScreen: View {
    let root: URL
    let onImport: ([URL]) -> [String]

    @Environment(\.dismiss) private var dismiss
    @State private var result: GameFolderScanResult?
    @State private var selected: Set<URL> = []
    @State private var errors: [String] = []

    private let existingEntries: Set<URL>

    init(root: URL, existingEntries: Set<URL> = [], onImport: @escaping ([URL]) -> [String]) {
        self.root = root
        self.existingEntries = Set(existingEntries.map { $0.standardizedFileURL.resolvingSymlinksInPath() })
        self.onImport = onImport
    }

    var body: some View {
        GlassDialog(width: 580) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    GlassDialogTitle(title: "Review Found Games", icon: "folder.badge.questionmark")
                    Text(root.path)
                        .font(.callout)
                        .foregroundStyle(YumePalette.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(root.path)
                }
                if let result {
                    results(result)
                } else if errors.isEmpty {
                    ProgressView("Scanning Folder…")
                        .frame(maxWidth: .infinity, minHeight: 230)
                }
                if !errors.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(errors.indices, id: \.self) { index in
                                Text(errors[index])
                                    .font(.callout)
                                    .foregroundStyle(.red)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(height: min(28 * CGFloat(errors.count), 95))
                }
                HStack {
                    Spacer()
                    Button(role: .cancel) { dismiss() } label: { Label("Cancel", systemImage: "xmark") }
                        .nativeAction()
                        .keyboardShortcut(.cancelAction)
                    Button(action: importSelected) { Label("Import Selected", systemImage: "arrow.down.to.line") }
                        .nativeAction(primary: true)
                        .keyboardShortcut(.defaultAction)
                        .disabled(selected.isEmpty)
                        .accessibilityIdentifier("confirm-scanned-games")
                }
            }
        }
        .task { await scan() }
    }

    @ViewBuilder
    private func results(_ result: GameFolderScanResult) -> some View {
        if result.limitReached {
            Text("The scan reached its limit. Choose a smaller folder to scan the remaining games.")
                .font(.callout)
                .foregroundStyle(YumePalette.secondary)
        }
        if result.unreadableItems > 0 {
            Text("Some items were skipped because they could not be read.")
                .font(.callout)
                .foregroundStyle(YumePalette.secondary)
        }
        if result.candidates.isEmpty {
            ContentUnavailableView("No Games Found", systemImage: "magnifyingglass",
                                   description: Text("Choose a folder containing KiriKiri or Windows games."))
                .frame(minHeight: 205)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(result.candidates) { candidate in
                        row(candidate)
                    }
                }
                .padding(10)
            }
            .frame(height: min(56 * CGFloat(result.candidates.count), 305))
            .dialogField()
        }
    }

    private func row(_ candidate: GameFolderScanCandidate) -> some View {
        let exists = existingEntries.contains(candidate.entry)
        return Toggle(isOn: Binding {
            selected.contains(candidate.entry)
        } set: { enabled in
            if enabled { selected.insert(candidate.entry) } else { selected.remove(candidate.entry) }
        }) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(candidate.title)
                        .font(.body.weight(.medium))
                    Text(candidate.relativePath)
                        .font(.caption)
                        .foregroundStyle(YumePalette.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Text(exists ? "In Library" : (candidate.entry.pathExtension.lowercased() == "exe" ? "Windows" : "KiriKiri"))
                    .font(.caption)
                    .foregroundStyle(YumePalette.secondary)
            }
        }
        .toggleStyle(.checkbox)
        .disabled(exists)
        .help(candidate.entry.path)
    }

    private func scan() async {
        let root = root
        let worker = Task.detached(priority: .userInitiated) { try GameFolderScanner.scan(root) }
        do {
            let scanned = try await withTaskCancellationHandler {
                try await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled else { return }
            result = scanned
            selected = Set(scanned.candidates.filter {
                $0.entry.pathExtension.lowercased() != "exe" && !existingEntries.contains($0.entry)
            }.map(\.entry))
        } catch {
            if !Task.isCancelled { errors = [error.localizedDescription] }
        }
    }

    private func importSelected() {
        let entries = (result?.candidates ?? []).map(\.entry).filter { selected.contains($0) }
        errors = onImport(entries)
        if errors.isEmpty { dismiss() }
    }
}
