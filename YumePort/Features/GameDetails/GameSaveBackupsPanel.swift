import AppKit
import SwiftUI

struct GameSaveBackupsPanel: View {
    let onChooseFolder: (URL) throws -> Void
    let onDismiss: () -> Void
    @State private var backups: GameSaveBackups
    @State private var saveFolder: URL?
    @State private var snapshots: [GameSaveBackup] = []
    @State private var pendingRestore: GameSaveBackup?
    @State private var asksToRestore = false
    @State private var busy = false
    @State private var errorMessage: String?

    init(gameID: UUID, configuredFolder: URL?, gameFolder: URL?, storageDirectory: URL, managedGameData: URL? = nil,
         onChooseFolder: @escaping (URL) throws -> Void, onDismiss: @escaping () -> Void) {
        self.onChooseFolder = onChooseFolder
        self.onDismiss = onDismiss
        _saveFolder = State(initialValue: configuredFolder)
        _backups = State(initialValue: GameSaveBackups(gameID: gameID, storageDirectory: storageDirectory,
                                                      gameFolder: gameFolder, managedGameData: managedGameData))
    }

    var body: some View {
        GlassDialog(width: 560) {
            VStack(alignment: .leading, spacing: 15) {
                GlassDialogTitle(title: "Save Backups", icon: "externaldrive.badge.timemachine")
                folderControls
                Divider()
                backupList
                if let errorMessage {
                    Text(errorMessage)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    if busy {
                        ProgressView().controlSize(.small).accessibilityLabel("Working with Save Backups…")
                    }
                    Spacer()
                    Button(action: onDismiss) { Label("Done", systemImage: "checkmark") }
                        .nativeAction(primary: true)
                        .keyboardShortcut(.cancelAction)
                        .disabled(busy)
                }
            }
        }
        .task { await refresh() }
        .alert("Restore Save Backup?", isPresented: $asksToRestore, presenting: pendingRestore) { backup in
            Button("Cancel", role: .cancel) {}
            Button("Restore", role: .destructive) {
                guard let saveFolder else { return }
                perform { try await backups.restore(backup.id, to: saveFolder) }
            }
        } message: { _ in
            if let saveFolder {
                Text("YumePort will create a recovery copy before replacing the contents of \(saveFolder.path).")
            }
        }
    }

    private var folderControls: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Save Folder")
                .font(.subheadline.weight(.semibold))
            if let saveFolder {
                Text(saveFolder.path)
                    .font(.callout)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .help(saveFolder.path)
            } else {
                Text("Choose the folder where this game keeps its saves.")
                    .font(.callout)
                    .foregroundStyle(YumePalette.secondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack { backupActions }
                VStack(alignment: .leading, spacing: 7) { backupActions }
            }
            .disabled(busy)
        }
    }

    @ViewBuilder
    private var backupActions: some View {
            Button {
                chooseFolder(title: "Choose Save Folder") { selection in
                    let checked = try GameSaveBackups.validateFolder(selection, storageDirectory: backups.storageDirectory,
                                                                    gameFolder: backups.gameFolder,
                                                                    managedGameData: backups.managedGameData)
                    try onChooseFolder(checked)
                    saveFolder = checked
                }
            } label: {
                Label("Choose Save Folder", systemImage: "folder")
            }
            .nativeAction(size: .regular)
            Button {
                guard let saveFolder else { return }
                perform { try await backups.backup(from: saveFolder) }
            } label: {
                Label("Back Up Now", systemImage: "archivebox")
            }
            .nativeAction(size: .regular)
            .disabled(saveFolder == nil)
            Button {
                chooseFolder(title: "Import Save Folder") { selection in
                    perform { try await backups.importFolder(selection) }
                }
            } label: {
                Label("Import Save Folder", systemImage: "square.and.arrow.down")
            }
            .nativeAction(size: .regular)
    }

    private var backupList: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Available Backups")
                .font(.subheadline.weight(.semibold))
            if snapshots.isEmpty {
                Text("No save backups yet.")
                    .foregroundStyle(YumePalette.secondary)
                    .padding(.vertical, 5)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(snapshots) { backup in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(backup.date, format: .dateTime.year().month().day().hour().minute().second())
                                    Text(label(for: backup.kind))
                                        .font(.caption)
                                        .foregroundStyle(YumePalette.secondary)
                                }
                                Spacer()
                                Button("Restore") {
                                    pendingRestore = backup
                                    asksToRestore = true
                                }
                                .nativeAction()
                                .disabled(saveFolder == nil || busy)
                            }
                        }
                    }
                    .padding(10)
                }
                .frame(height: min(CGFloat(snapshots.count) * 50 + 20, 190))
                .dialogField()
            }
        }
    }

    private func label(for kind: GameSaveBackup.Kind) -> LocalizedStringKey {
        switch kind {
        case .manual: "Manual Backup"
        case .imported: "Imported Saves"
        case .beforeRestore: "Before Restore"
        }
    }

    private func chooseFolder(title: LocalizedStringResource, onSelection: @escaping (URL) throws -> Void) {
        let panel = NSOpenPanel()
        panel.title = AppLanguage.text(title)
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = saveFolder
        LocalFilePanel.present(panel) { selection in
            errorMessage = nil
            do {
                try onSelection(selection)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func perform(_ operation: @escaping () async throws -> Void) {
        busy = true
        errorMessage = nil
        Task {
            defer { busy = false }
            do {
                try await operation()
            } catch {
                errorMessage = error.localizedDescription
            }
            await refresh()
        }
    }

    private func refresh() async {
        do {
            snapshots = try await backups.list()
        } catch {
            if errorMessage == nil { errorMessage = error.localizedDescription }
        }
    }
}
