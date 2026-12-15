import SwiftUI

@main
struct YumePortApp: App {
    @State private var library = GameLibrary()
    @AppStorage(AppLanguage.preferenceKey) private var language = AppLanguage.system
    @AppStorage("appearance") private var appearance = AppAppearance.system

    var body: some Scene {
        Window("YumePort", id: "library") {
            YumePortWindow(library: library)
                .frame(minWidth: 760, minHeight: 490)
                .tint(YumePalette.accent)
                .environment(\.locale, language.locale)
                .onChange(of: appearance, initial: true) { appearance.apply() }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    library.checkpointPlaytime()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1240, height: 710)
        .defaultPosition(.center)

        Settings {
            SettingsScreen(language: $language, appearance: $appearance, library: library)
                .tint(YumePalette.accent)
                .environment(\.locale, language.locale)
                .onChange(of: appearance, initial: true) { appearance.apply() }
        }
        .windowStyle(.hiddenTitleBar)
    }
}
