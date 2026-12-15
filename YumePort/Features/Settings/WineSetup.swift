import SwiftUI

struct WineSetup: View {
    let library: GameLibrary
    let completion: @MainActor (Error?) -> Void

    var body: some View {
        if let phase = library.winePhase {
            HStack(spacing: 14) {
                switch phase {
                case .downloading(let percent):
                    ProgressView(value: Double(percent), total: 100) {
                        Text(verbatim: "Wine 11.0")
                    } currentValueLabel: {
                        Text(verbatim: "\(percent)%").monospacedDigit()
                    }
                    Button("Cancel", action: library.cancelWineInstallation).nativeAction()
                case .verifying:
                    ProgressView().controlSize(.small)
                    Text("Verifying Wine…")
                case .installing:
                    ProgressView().controlSize(.small)
                    Text("Installing Wine…")
                }
            }
        } else {
            let wine = library.wineURL
            if library.usesManagedWine {
                Label("Wine 11.0", systemImage: "checkmark.circle").help(wine?.path ?? "")
            } else if let wine {
                let bundle = wine.pathComponents.last { $0.hasSuffix(".app") }
                Label(bundle ?? wine.lastPathComponent, systemImage: "checkmark.circle")
                    .lineLimit(1).truncationMode(.middle).help(wine.path)
            } else {
                Text("Wine 11.0 · 185 MB from GitHub. Apple silicon requires Rosetta.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack { actions(wine) }
                VStack(alignment: .leading) { actions(wine) }
            }
        }
    }

    @ViewBuilder
    private func actions(_ wine: URL?) -> some View {
        if !library.usesManagedWine {
            Button {
                library.installWine(completion: completion)
            } label: { Label("Install Wine", systemImage: "arrow.down.circle") }
            .nativeAction(primary: wine == nil)
            .help("Wine 11.0 · 185 MB from GitHub. Apple silicon requires Rosetta.")
            .accessibilityIdentifier("install-wine")
        }
        Button {
            RuntimeSelectionPanel.select(for: library, windows: true) { result in
                switch result {
                case .success: completion(nil)
                case .failure(let error): completion(error)
                }
            }
        } label: { Label("Choose Wine", systemImage: "folder") }
        .nativeAction()
        if wine != nil && FileManager.default.fileExists(atPath: library.windowsLog.path) {
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([library.windowsLog])
            } label: { Label("Show Runtime Log", systemImage: "doc.text") }
            .nativeAction()
        }
    }
}
