import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct GameImportScreen: View {
    let onImport: (URL) throws -> Void
    let importedEntries: () -> Set<URL>
    let onImportMultiple: ([URL]) -> [String]

    @State private var selection: URL?
    @State private var scanSelection: ScanSelection?
    @State private var isDropTargeted = false
    @State private var errorMessage: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                HStack(alignment: .center, spacing: 32) {
                    instructions.frame(width: 224, alignment: .leading)
                    importPanel
                }
                .frame(maxWidth: 810)
                .padding(.horizontal, YumePalette.margin)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, minHeight: max(0, geometry.size.height - 64))
                .padding(.top, 64)
            }
        }
        .background(YumePalette.window)
        .accessibilityIdentifier("game-import-page")
        .sheet(item: $scanSelection) { scan in
            GameFolderScanScreen(root: scan.folder, existingEntries: importedEntries(), onImport: onImportMultiple)
        }
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Import Game")
                .font(.system(size: 29, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            instruction("Game Folder", icon: "folder", text: "Choose the folder containing startup.tjs or the main XP3 archive.")
            instruction("Specific XP3", icon: "doc", text: "Choose the XP3 you want to launch. Keep the other game files beside it.")
            instruction("Windows Game", icon: "desktopcomputer", text: "Choose the game’s 32-bit EXE. Windows games use a separate Hitode runner on Apple silicon.")
            Label("Extract .rar or .zip files before importing.", systemImage: "archivebox")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var importPanel: some View {
        let shape = RoundedRectangle(cornerRadius: 22)
        return VStack(spacing: 14) {
            dropTarget
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { fileChoices }
                VStack(spacing: 8) { fileChoices }
            }
            Button(action: chooseScanFolder) {
                Label("Scan Folder", systemImage: "folder.badge.questionmark")
            }
            .nativeAction()
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("import-error")
            }
        }
        .padding(16)
        .background(YumePalette.surface, in: shape)
        .overlay { shape.strokeBorder(Color.primary.opacity(0.09)).allowsHitTesting(false) }
    }

    private func instruction(_ title: LocalizedStringKey, icon: String, text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 20)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(text)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var dropTarget: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        return VStack(spacing: 10) {
            Image(systemName: selection == nil ? "tray.and.arrow.down" : "checkmark.circle")
                .font(.system(size: 27, weight: .regular))
                .foregroundStyle(isDropTargeted ? Color.accentColor : .secondary)
                .accessibilityHidden(true)
            if let selection {
                Text(selection.lastPathComponent)
                    .font(.headline)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .accessibilityIdentifier("selected-import-file")
                Text(selection.path)
                    .font(.caption)
                    .foregroundStyle(YumePalette.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .help(selection.path)
                Button {
                    do { try onImport(selection) }
                    catch { errorMessage = error.localizedDescription }
                } label: {
                    Label("Import", systemImage: "arrow.down.to.line").gameActionLabel()
                }
                .nativeAction(primary: true)
                .accessibilityIdentifier("confirm-import")
            } else {
                Text("Drop a game folder or file here")
                    .font(.headline)
                Text(verbatim: "XP3 · startup.tjs · EXE")
                    .font(.caption)
                    .foregroundStyle(YumePalette.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 192)
        .background(isDropTargeted ? Color.accentColor.opacity(0.10) : YumePalette.window.opacity(0.72), in: shape)
        .overlay {
            shape.strokeBorder(
                isDropTargeted ? Color.accentColor : Color.primary.opacity(0.16),
                style: StrokeStyle(lineWidth: 1, dash: [4, 4])
            )
                .allowsHitTesting(false)
        }
        .contentShape(shape)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: receiveDrop)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isDropTargeted)
        .accessibilityIdentifier("import-drop-target")
    }

    @ViewBuilder
    private var fileChoices: some View {
        Button { choose(xp3Only: false) } label: {
            choiceLabel("Choose Folder or File", icon: "folder")
        }
        .nativeAction()
        .keyboardShortcut("o", modifiers: .command)
        .accessibilityIdentifier("choose-game-location")
        Button { choose(xp3Only: true) } label: {
            choiceLabel("Choose XP3", icon: "doc")
        }
        .nativeAction()
        .accessibilityIdentifier("choose-xp3")
    }

    private func choiceLabel(_ title: LocalizedStringKey, icon: String) -> some View {
        Label(title, systemImage: icon)
            .fixedSize()
            .frame(minWidth: 170, minHeight: 22)
            .frame(maxWidth: .infinity)
    }

    private struct ScanSelection: Identifiable {
        let folder: URL
        var id: URL { folder }
    }

    private func chooseScanFolder() {
        let panel = NSOpenPanel()
        panel.title = AppLanguage.text("Scan Folder")
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        LocalFilePanel.present(panel) { scanSelection = ScanSelection(folder: $0) }
    }

    private func choose(xp3Only: Bool) {
        let panel = NSOpenPanel()
        panel.title = xp3Only ? AppLanguage.text("Choose XP3") : AppLanguage.text("Choose Folder or File")
        panel.prompt = AppLanguage.text("Choose")
        panel.canChooseDirectories = !xp3Only
        panel.allowedContentTypes = (xp3Only ? ["xp3"] : ["xp3", "tjs", "exe"]).compactMap { UTType(filenameExtension: $0) }
        LocalFilePanel.present(panel, onSelection: stage)
    }

    private func receiveDrop(_ providers: [NSItemProvider]) -> Bool {
        guard providers.count == 1, let provider = providers.first else {
            errorMessage = AppLanguage.text("Drop one game folder or file at a time.")
            return false
        }
        _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
            let url = data.flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
            Task { @MainActor in
                if let url { stage(url) }
                else { errorMessage = LibraryFailure.invalidGameFolder.localizedDescription }
            }
        }
        return true
    }

    private func stage(_ url: URL) {
        guard url.isFileURL else { return }
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        guard isDirectory || KRKRLauncher.isLaunchEntry(url) || url.pathExtension.lowercased() == "exe" else {
            selection = nil
            errorMessage = LibraryFailure.invalidGameFolder.localizedDescription
            return
        }
        selection = url
        errorMessage = nil
    }
}
