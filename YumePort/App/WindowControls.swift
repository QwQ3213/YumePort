import AppKit
import SwiftUI

struct WindowControls: View {
    @Environment(\.controlActiveState) private var activeState
    @State private var windowReference: WindowReference?
    @State private var isFullScreen = false
    @State private var hoveredControl: String?

    private var window: NSWindow? { windowReference?.window }

    var body: some View {
        HStack(spacing: 0) {
            control("Close Window", icon: "xmark", color: Color(red: 1, green: 0.37, blue: 0.34),
                    id: "window-close") { window?.performClose(nil) }
            control("Minimize Window", icon: "minus", color: Color(red: 1, green: 0.74, blue: 0.18),
                    id: "window-minimize") { window?.miniaturize(nil) }
                .disabled(isFullScreen)
            control(isFullScreen ? "Exit Full Screen" : "Enter Full Screen",
                    icon: isFullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                    color: Color(red: 0.16, green: 0.78, blue: 0.25), id: "window-fullscreen") {
                window?.toggleFullScreen(nil)
            }
        }
        .padding(.trailing, 6)
        .disabled(window == nil)
        .opacity(activeState == .inactive ? 0.68 : 1)
        .background {
            WindowAttachment { window in
                windowReference = WindowReference(window)
                updateControls(in: window)
            }
            .allowsHitTesting(false)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didEnterFullScreenNotification)) { notification in
            if let window, notification.object as? NSWindow === window { updateControls(in: window) }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didExitFullScreenNotification)) { notification in
            if let window, notification.object as? NSWindow === window { updateControls(in: window) }
        }
    }

    private func control(
        _ title: LocalizedStringKey, icon: String, color: Color, id: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Circle()
                .fill(activeState == .inactive && hoveredControl == nil ? Color.secondary.opacity(0.45) : color)
                .frame(width: 12, height: 12)
                .overlay {
                    if hoveredControl != nil {
                        Image(systemName: icon)
                            .font(.system(size: 7, weight: .heavy))
                            .foregroundStyle(.black.opacity(0.65))
                    }
                }
                .frame(width: 20, height: YumePalette.toolbarControlHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered in
            if isHovered {
                hoveredControl = id
            } else if hoveredControl == id {
                hoveredControl = nil
            }
        }
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(id)
        .help(Text(title))
    }

    private func updateControls(in window: NSWindow) {
        isFullScreen = window.styleMask.contains(.fullScreen)
        for type: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(type)?.isHidden = true
        }
    }
}

private final class WindowReference {
    weak var window: NSWindow?

    init(_ window: NSWindow) { self.window = window }
}

private struct WindowAttachment: NSViewRepresentable {
    let onWindow: (NSWindow) -> Void

    func makeNSView(context: Context) -> AttachmentView {
        AttachmentView(onWindow: onWindow)
    }

    func updateNSView(_ nsView: AttachmentView, context: Context) {
        nsView.onWindow = onWindow
    }

    final class AttachmentView: NSView {
        var onWindow: (NSWindow) -> Void

        init(onWindow: @escaping (NSWindow) -> Void) {
            self.onWindow = onWindow
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            DispatchQueue.main.async { [weak self, weak window] in
                guard let self, let window, self.window === window else { return }
                self.onWindow(window)
            }
        }
    }
}
