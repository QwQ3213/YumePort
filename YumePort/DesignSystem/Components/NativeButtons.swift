import SwiftUI

extension View {
    func gameActionLabel() -> some View {
        font(.system(size: 14, weight: .semibold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 7)
            .frame(minWidth: 94, minHeight: 27)
    }

    func toolbarIconLabel() -> some View {
        font(.system(size: 13, weight: .semibold))
            .frame(width: 20, height: 20)
    }

    func nativeAction(primary: Bool = false, size: ControlSize = .large) -> some View {
        modifier(ActionAppearance(primary: primary))
            .controlSize(size)
            .buttonBorderShape(.capsule)
            .labelStyle(.titleAndIcon)
    }

    func nativeIconButton() -> some View {
        standardButton(primary: false)
            .controlSize(.large)
            .buttonBorderShape(.circle)
            .labelStyle(.iconOnly)
    }

    @ViewBuilder
    fileprivate func standardButton(primary: Bool) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            if primary {
                buttonStyle(.glassProminent).foregroundStyle(.white)
            } else {
                buttonStyle(.glass)
            }
        } else {
            borderedAction(primary: primary)
        }
        #else
        borderedAction(primary: primary)
        #endif
    }

    @ViewBuilder
    private func borderedAction(primary: Bool) -> some View {
        if primary {
            buttonStyle(.borderedProminent).foregroundStyle(.white)
        } else {
            buttonStyle(.bordered)
        }
    }
}

private struct ActionAppearance: ViewModifier {
    @Environment(\.libraryAccent) private var accent
    let primary: Bool

    func body(content: Content) -> some View {
        content.standardButton(primary: primary && accent != .untinted)
    }
}

extension View {
    func toolbarHover() -> some View { modifier(ControlHover()) }
}

private struct ControlHover: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    func body(content: Content) -> some View {
        content
            .overlay {
                Capsule().fill(.primary.opacity(hovered && enabled ? 0.08 : 0))
                    .allowsHitTesting(false)
            }
            .scaleEffect(hovered && enabled && !reduceMotion ? 1.035 : 1)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: hovered)
            .onHover { hovered = $0 }
    }
}
