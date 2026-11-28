import SwiftUI

struct GameInfoEditor: View {
    let originalTitle: String
    let onSave: (String, String) throws -> Void
    let onDismiss: () -> Void
    @FocusState private var editorFocused: Bool
    @State private var title: String
    @State private var notes: String
    @State private var errorMessage: String?

    init(game: Game, onDismiss: @escaping () -> Void, onSave: @escaping (String, String) throws -> Void) {
        originalTitle = game.title
        self.onSave = onSave
        self.onDismiss = onDismiss
        _title = State(initialValue: game.customTitle ?? "")
        _notes = State(initialValue: game.notes ?? "")
    }

    var body: some View {
        GlassDialog(width: 450) {
            form
        }
        .onAppear { editorFocused = true }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Edit Game", systemImage: "square.and.pencil")
                .font(.system(size: 17, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 5) {
                Text("Display Name")
                    .font(.subheadline.weight(.medium))
                TextField("Display Name", text: $title, prompt: Text(originalTitle))
                    .textFieldStyle(.plain)
                    .padding(10)
                    .background(YumePalette.surface.opacity(0.45), in: RoundedRectangle(cornerRadius: 9))
                    .overlay { fieldBorder }
                    .accessibilityIdentifier("game-display-name")
                    .focused($editorFocused)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("Notes")
                    .font(.subheadline.weight(.medium))
                TextEditor(text: $notes)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .frame(height: 145)
                    .padding(6)
                    .background(YumePalette.surface.opacity(0.45), in: RoundedRectangle(cornerRadius: 9))
                    .overlay { fieldBorder }
                    .accessibilityLabel("Notes")
                    .accessibilityIdentifier("game-notes-editor")
            }
            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button(role: .cancel, action: onDismiss) { Label("Cancel", systemImage: "xmark") }
                    .nativeAction()
                    .keyboardShortcut(.cancelAction)
                Button {
                    do {
                        try onSave(title, notes)
                        onDismiss()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                } label: {
                    Label("Save", systemImage: "checkmark")
                }
                .nativeAction(primary: true)
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("save-game-info")
            }
        }
    }

    private var fieldBorder: some View {
        RoundedRectangle(cornerRadius: 9)
            .strokeBorder(YumePalette.secondary.opacity(0.25))
            .allowsHitTesting(false)
    }
}
