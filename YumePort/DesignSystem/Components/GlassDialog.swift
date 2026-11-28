import SwiftUI

struct GlassDialog<Content: View>: View {
    let width: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(24)
            .frame(width: width)
            .background(YumePalette.window.opacity(0.52), in: RoundedRectangle(cornerRadius: 24))
            .glassSurface(.rect(cornerRadius: 24), style: YumePalette.panelGlass)
            .accessibilityAddTraits(.isModal)
    }
}

struct GlassMessageDialog: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        GlassDialog(width: 420) {
            VStack(alignment: .leading, spacing: 18) {
                Text("YumePort")
                    .font(.headline)
                Text(message)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: onDismiss) { Label("OK", systemImage: "checkmark") }
                    .nativeAction(primary: true)
                    .keyboardShortcut(.defaultAction)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }
}

extension View {
    func glassModal<Dialog: View>(isPresented: Bool, @ViewBuilder dialog: @escaping () -> Dialog) -> some View {
        modifier(GlassModal(isPresented: isPresented, dialog: dialog))
    }
}

private struct GlassModal<Dialog: View>: ViewModifier {
    let isPresented: Bool
    let dialog: () -> Dialog
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .disabled(isPresented)
            .accessibilityHidden(isPresented)
            .overlay {
                if isPresented {
                    ZStack {
                        Color.black.opacity(0.36).ignoresSafeArea()
                        dialog()
                            .transition(reduceMotion ? .identity : .scale(scale: 0.97).combined(with: .opacity))
                    }
                    .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: isPresented)
    }
}
