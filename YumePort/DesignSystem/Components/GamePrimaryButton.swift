import SwiftUI

struct GamePrimaryButton: View {
    @Environment(\.libraryAccent) private var accent
    let game: Game
    let running: Bool
    let action: () -> Void

    var body: some View {
        Group {
            if running {
                Label("Playing", systemImage: "waveform")
                    .gameActionLabel()
                    .foregroundStyle(accent.ink)
                    .padding(.horizontal, 8)
                    .frame(height: 40)
                    .background(accent.fill.opacity(0.09), in: Capsule())
                    .background(YumePalette.surface, in: Capsule())
                    .overlay { Capsule().strokeBorder(accent.ink.opacity(0.24)) }
                    .accessibilityElement(children: .combine)
            } else {
                Button(action: action) {
                    Group {
                        if game.isDemo {
                            Label("Import Game", systemImage: "plus")
                        } else {
                            Label("Play", systemImage: "play.fill")
                        }
                    }
                    .gameActionLabel()
                }
                .nativeAction(primary: true)
            }
        }
        .accessibilityIdentifier("game-primary-action")
    }
}
