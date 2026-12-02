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
            .presentationBackground(.clear)
    }
}

struct GlassDialogTitle: View {
    let title: LocalizedStringKey
    let icon: String

    var body: some View {
        Label(title, systemImage: icon)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(YumePalette.paper)
            .accessibilityAddTraits(.isHeader)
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
    func dialogField() -> some View {
        let shape = RoundedRectangle(cornerRadius: 9)
        return background(YumePalette.surface.opacity(0.45), in: shape)
            .overlay { shape.strokeBorder(YumePalette.secondary.opacity(0.25)).allowsHitTesting(false) }
    }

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
