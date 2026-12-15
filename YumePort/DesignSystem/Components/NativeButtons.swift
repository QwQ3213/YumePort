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
        standardButton(primary: primary)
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
    private func standardButton(primary: Bool) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            if primary {
                buttonStyle(.glassProminent).tint(YumePalette.action).foregroundStyle(.white)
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
            buttonStyle(.borderedProminent).tint(YumePalette.action).foregroundStyle(.white)
        } else {
            buttonStyle(.bordered)
        }
    }
}
