import AppKit
import SwiftUI

struct HitodeRuntimeSetupScreen: View {
    let library: GameLibrary

    @Environment(\.dismiss) private var dismiss
    @State private var runner: URL?
    @State private var wine: URL?
    @State private var errorMessage: String?

    init(library: GameLibrary) {
        self.library = library
        _runner = State(initialValue: library.document.hitodeRuntime?.runnerURL)
        _wine = State(initialValue: library.document.hitodeRuntime?.wineURL)
    }

    var body: some View {
        GlassDialog(width: 520) {
            VStack(alignment: .leading, spacing: 14) {
                GlassDialogTitle(title: "Set Up Hitode", icon: "desktopcomputer")
                Text("Use a separately built adv-run or ADV.app and the matching Hitode Wine distribution.")
                    .foregroundStyle(YumePalette.secondary)
                Link("Hitode Runner Setup Guide",
                     destination: URL(string: "https://github.com/QwQ3213/YumePort/blob/main/docs/hitode-runtime.md")!)
                Divider()
                pathRow("Hitode Runner", location: runner) {
                    choose("Choose Hitode Runner", directory: false) { runner = $0 }
                }
                pathRow("Hitode Wine Distribution", location: wine) {
                    choose("Choose Hitode Wine Distribution", directory: true) { wine = $0 }
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
                HStack {
                    Spacer()
                    Button(role: .cancel) { dismiss() } label: { Label("Cancel", systemImage: "xmark") }
                        .nativeAction()
                        .keyboardShortcut(.cancelAction)
                    Button {
                        guard let runner, let wine else { return }
                        do {
                            try library.setHitodeRuntime(runner: runner, wine: wine)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    } label: { Label("Save", systemImage: "checkmark") }
                    .nativeAction(primary: true)
                    .keyboardShortcut(.defaultAction)
                    .disabled(runner == nil || wine == nil)
                }
            }
        }
    }

    private func pathRow(_ title: LocalizedStringKey, location: URL?, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Button(action: action) { Label("Choose", systemImage: "folder") }
                    .nativeAction(size: .regular)
            }
            if let location {
                Text(location.path)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .font(.caption)
                    .foregroundStyle(YumePalette.secondary)
            }
        }
    }

    private func choose(_ title: LocalizedStringResource, directory: Bool, selection: @escaping (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.title = AppLanguage.text(title)
        panel.canChooseDirectories = directory
        panel.canChooseFiles = !directory
        LocalFilePanel.present(panel, onSelection: selection)
    }
}
