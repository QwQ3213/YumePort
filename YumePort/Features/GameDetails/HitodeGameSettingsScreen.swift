import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct HitodeGameSettingsScreen: View {
    let game: Game
    let library: GameLibrary

    @Environment(\.dismiss) private var dismiss
    @State private var settings: HitodeGameSettings
    @State private var errorMessage: String?

    private let drives = HitodeLauncher.discDriveLetters

    private var canvasOptions: [HitodeCanvas] {
        let sizes = [
            HitodeCanvas(width: 640, height: 480), .init(width: 800, height: 600),
            .init(width: 1024, height: 768), .init(width: 1280, height: 720), .init(width: 1920, height: 1080)
        ]
        if let canvas = settings.canvas, !sizes.contains(canvas) { return sizes + [canvas] }
        return sizes
    }

    init(game: Game, library: GameLibrary) {
        self.game = game
        self.library = library
        _settings = State(initialValue: game.hitodeSettings ?? .init())
    }

    var body: some View {
        GlassDialog(width: 510) {
            VStack(alignment: .leading, spacing: 12) {
                GlassDialogTitle(title: "Windows Launch Settings", icon: "slider.horizontal.3")
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                    GridRow {
                        Text("Text Encoding")
                        Picker("Text Encoding", selection: $settings.codePage) {
                            Text("Automatic").tag(HitodeCodePage.automatic)
                            Text("Japanese (Shift JIS)").tag(HitodeCodePage.japanese)
                            Text("Simplified Chinese (GBK)").tag(HitodeCodePage.simplifiedChinese)
                            Text("Traditional Chinese (Big5)").tag(HitodeCodePage.traditionalChinese)
                        }
                        .labelsHidden()
                    }
                    GridRow {
                        Text("Initial Canvas Size")
                        Picker("Initial Canvas Size", selection: $settings.canvas) {
                            Text("Automatic").tag(HitodeCanvas?.none)
                            ForEach(canvasOptions, id: \.self) { canvas in
                                Text(verbatim: "\(canvas.width) × \(canvas.height)").tag(Optional(canvas))
                            }
                        }
                        .labelsHidden()
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Enable Audio", isOn: $settings.enableAudio)
                    Toggle("Direct3D Shader Model 3", isOn: $settings.enableShaderModel3)
                    Toggle("Skip Startup Waits", isOn: $settings.skipStartupWaits)
                }
                .toggleStyle(.checkbox)
                Divider()
                Text("Disc Images").font(.headline)
                ForEach(Array(settings.discImagePaths.enumerated()), id: \.offset) { index, path in
                    HStack {
                        Text(verbatim: drives.indices.contains(index) ? "\(drives[index]):" : "–").monospaced()
                        Text(URL(fileURLWithPath: path).lastPathComponent)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(path)
                        Spacer()
                        Button { settings.discImagePaths.remove(at: index) } label: {
                            Label("Remove", systemImage: "minus.circle")
                        }
                        .nativeAction(size: .regular)
                    }
                }
                Button(action: chooseDisc) { Label("Add Disc Image", systemImage: "plus") }
                    .nativeAction(size: .regular)
                    .disabled(settings.discImagePaths.count >= drives.count)
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
                HStack {
                    Spacer()
                    Button(role: .cancel) { dismiss() } label: { Label("Cancel", systemImage: "xmark") }
                        .nativeAction()
                        .keyboardShortcut(.cancelAction)
                    Button {
                        do {
                            try library.updateHitodeSettings(settings, for: game)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    } label: { Label("Save", systemImage: "checkmark") }
                    .nativeAction(primary: true)
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    private func chooseDisc() {
        let panel = NSOpenPanel()
        panel.title = AppLanguage.text("Add Disc Image")
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = HitodeLauncher.supportedDiscImageExtensions.sorted().compactMap {
            UTType(filenameExtension: $0)
        }
        panel.directoryURL = game.folderURL
        LocalFilePanel.present(panel) { url in
            let path = url.standardizedFileURL.path
            guard !settings.discImagePaths.contains(path), settings.discImagePaths.count < drives.count else { return }
            do {
                try HitodeLauncher.validateDiscImage(url)
                settings.discImagePaths.append(path)
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
