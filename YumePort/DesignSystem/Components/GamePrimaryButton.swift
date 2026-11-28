import SwiftUI

struct GamePrimaryButton: View {
    let game: Game
    let running: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if game.isDemo {
                    Label("Import Game", systemImage: "plus")
                } else if running {
                    Label("Playing", systemImage: "play.fill")
                } else {
                    Label("Play", systemImage: "play.fill")
                }
            }
            .gameActionLabel()
        }
        .nativeAction(primary: true)
        .disabled(running)
        .accessibilityIdentifier("game-primary-action")
    }
}
