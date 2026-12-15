import AppKit

@MainActor
enum RuntimeSelectionPanel {
    static func select(for library: GameLibrary, windows: Bool = false, completion: @escaping (Result<Void, Error>) -> Void) {
        let panel = NSOpenPanel()
        panel.title = windows ? AppLanguage.text("Choose Wine") : AppLanguage.text("Choose KRKR Runtime")
        panel.message = windows ? WindowsLauncher.Failure.missingWine.localizedDescription : AppLanguage.text("Select a macOS krkrsdl3 or krkrsdl2 executable or app bundle.")
        panel.prompt = AppLanguage.text("Choose")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        LocalFilePanel.present(panel) { url in
            completion(Result {
                if windows { try library.setWine(url) }
                else { try library.setRuntime(url) }
            })
        }
    }
}
