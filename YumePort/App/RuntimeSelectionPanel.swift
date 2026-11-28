import AppKit

@MainActor
enum RuntimeSelectionPanel {
    static func select(for library: GameLibrary, completion: @escaping (Result<Void, Error>) -> Void) {
        let panel = NSOpenPanel()
        panel.title = AppLanguage.text("Choose KRKR Runtime")
        panel.message = AppLanguage.text("Select a macOS krkrsdl3 or krkrsdl2 executable or app bundle.")
        panel.prompt = AppLanguage.text("Choose")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        LocalFilePanel.present(panel) { url in
            completion(Result { try library.setRuntime(url) })
        }
    }
}
