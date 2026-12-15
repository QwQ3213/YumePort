import AppKit
import SwiftUI

struct SettingsScreen: View {
    @Binding var accent: LibraryAccent
    @Binding var language: AppLanguage
    @Binding var appearance: AppAppearance
    let library: GameLibrary
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text("Settings")
                .font(.system(size: 24, weight: .semibold))
                .accessibilityAddTraits(.isHeader)

            panel("General", icon: "globe") {
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                    GridRow {
                        Text("Application Language")
                        languageRow
                    }
                    GridRow {
                        Text("Appearance")
                        appearanceRow
                    }
                    GridRow {
                        Text("Accent Color")
                        accentRow
                    }
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                        GridRow {
                            Text("Version")
                            Text(version)
                                .monospacedDigit()
                                .textSelection(.enabled)
                                .accessibilityIdentifier("application-version")
                        }
                        GridRow {
                            Color.clear.frame(width: 0, height: 0)
                            CheckForUpdatesButton()
                        }
                    }
                }
            }

            panel("KRKR Runtime", icon: "gamecontroller") {
                LabeledContent("Engine") {
                    if let runtime = library.runtimeURL {
                        if runtime == library.builtInRuntimeURL {
                            Label("Built-in KiriKiri SDL3", systemImage: "checkmark.circle")
                                .accessibilityIdentifier("built-in-runtime")
                        } else {
                            Text(runtime.path)
                                .lineLimit(2)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                                .help(runtime.path)
                                .accessibilityIdentifier("runtime-executable")
                        }
                    } else {
                        Text("No KRKR Runtime Selected")
                            .foregroundStyle(.secondary)
                    }
                }

                HStack {
                    Button {
                        RuntimeSelectionPanel.select(for: library) { result in
                            if case .failure(let error) = result { errorMessage = error.localizedDescription }
                        }
                    } label: {
                        Label("Choose Custom Runtime", systemImage: "folder")
                    }
                    .nativeAction()
                    .accessibilityIdentifier("choose-runtime")

                    if library.builtInRuntimeURL != nil, library.document.runtimePath != nil {
                        Button {
                            do {
                                try library.useBuiltInRuntime()
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                        } label: { Label("Use Built-In Runtime", systemImage: "arrow.uturn.backward") }
                        .nativeAction()
                        .accessibilityIdentifier("use-built-in-runtime")
                    }

                    if library.lastRuntimeLog != nil {
                        Button {
                            if let url = library.lastRuntimeLog { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        } label: { Label("Show Runtime Log", systemImage: "doc.text") }
                        .nativeAction()
                    }
                }
            }
            panel("Windows Runtime", icon: "desktopcomputer") {
                if let wine = library.wineURL {
                    Label(wine.path, systemImage: "checkmark.circle")
                        .lineLimit(1).truncationMode(.middle).help(wine.path)
                } else {
                    Text("Install Wine separately to play Windows games.").foregroundStyle(.secondary)
                }
                HStack {
                    Button {
                        RuntimeSelectionPanel.select(for: library, windows: true) { result in
                            if case .failure(let error) = result { errorMessage = error.localizedDescription }
                        }
                    } label: { Label("Choose Wine", systemImage: "folder") }
                    .nativeAction()
                    if FileManager.default.fileExists(atPath: library.windowsLog.path) {
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([library.windowsLog])
                        } label: { Label("Show Runtime Log", systemImage: "doc.text") }
                        .nativeAction()
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(25)
        .frame(width: 570)
        .background(YumePalette.window.opacity(0.90))
        .modifier(SettingsWindowMaterial())
        .onExitCommand { errorMessage = nil }
        .glassModal(isPresented: errorMessage != nil) {
            GlassMessageDialog(message: errorMessage ?? "") { errorMessage = nil }
        }
    }

    private var languageRow: some View {
        Picker("Application Language", selection: $language) {
            ForEach(AppLanguage.allCases) { option in
                Label(option.nativeName, systemImage: "globe").tag(option)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .accessibilityIdentifier("application-language")
    }

    private var accentRow: some View {
        HStack(spacing: 6) {
            ForEach(LibraryAccent.allCases, id: \.self) { option in
                Button {
                    accent = option
                } label: {
                    Circle()
                        .fill(option.fill)
                        .overlay { Circle().strokeBorder(.black.opacity(0.15), lineWidth: 0.75) }
                        .frame(width: 20, height: 20)
                        .overlay {
                            if option == .untinted {
                                Image(systemName: "circle.slash")
                                    .font(.system(size: 19, weight: .regular))
                                    .foregroundStyle(.secondary)
                            } else if accent == option {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(option.label)
                            }
                        }
                        .padding(3)
                        .overlay { Circle().strokeBorder(accent == option ? option.ink : .clear, lineWidth: 1.5) }
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .toolbarHover()
                .accessibilityLabel(Text(option.title))
                .accessibilityAddTraits(accent == option ? .isSelected : [])
                .help(Text(option.title))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .contain)
        .accessibilityValue(Text(accent.title))
    }

    private var appearanceRow: some View {
        Picker("Appearance", selection: $appearance) {
            ForEach(AppAppearance.allCases) { option in
                Label(option.title, systemImage: option.icon).tag(option)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .accessibilityIdentifier("application-appearance")
    }

    private func panel<Content: View>(
        _ title: LocalizedStringKey, icon: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon).foregroundStyle(accent.ink)
            }
                .font(.headline)
                .foregroundStyle(YumePalette.paper)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .groupedPanel()
    }
}

private struct SettingsWindowMaterial: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(YumePalette.window)
        } else if #available(macOS 15.0, *) {
            content.containerBackground(.regularMaterial, for: .window)
        } else {
            content.background(.regularMaterial)
        }
    }
}
