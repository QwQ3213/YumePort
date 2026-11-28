import AppKit
import SwiftUI

struct GameCoverCarousel: View {
    let games: [Game]
    let selected: Game
    let runningGameID: UUID?
    let onSelect: (Game) -> Void
    let onDetails: (Game) -> Void
    let onPlay: (Game) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var position: CGFloat = 0
    @State private var spread: CGFloat = 1
    @GestureState private var dragDistance: CGFloat = 0
    @State private var wheelIdle: Task<Void, Never>?

    private var selectedIndex: Int { games.firstIndex { $0.id == selected.id } ?? 0 }
    private var wraps: Bool { games.count > 2 }

    var body: some View {
        GeometryReader { geometry in
            let cardWidth = min(342, geometry.size.width * 0.37, max(140, geometry.size.height - 225))

            VStack(spacing: 4) {
                stage(cardWidth: cardWidth)
                caption
                    .padding(.bottom, 22)
            }
            .padding(.top, 60)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background {
            backdrop
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Cover Carousel")
        .accessibilityIdentifier("library-carousel")
        .onAppear {
            position = CGFloat(selectedIndex)
            if !reduceMotion, wraps {
                spread = 0.77
                withAnimation(.easeOut(duration: 0.48)) { spread = 1 }
            }
        }
        .onDisappear { wheelIdle?.cancel() }
        .onChange(of: selected.id) {
            guard gameIndex(at: Int(position.rounded())) != selectedIndex || wheelIdle != nil else { return }
            move(to: nearestPosition(for: selectedIndex), notify: false)
        }
        .onChange(of: games.map(\.id)) {
            wheelIdle?.cancel()
            wheelIdle = nil
            position = CGFloat(selectedIndex)
        }
    }

    private var backdrop: some View {
        let dark = colorScheme == .dark
        let artworkID = selected.demoArtwork ?? selected.coverURL?.absoluteString
        return ZStack {
            ZStack {
                if let artworkID {
                    GameArtwork(game: selected)
                        .compositingGroup()
                        .blur(radius: 13, opaque: true)
                        .scaleEffect(1.04)
                        .id(artworkID)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.38), value: artworkID)

            LinearGradient(
                stops: [
                    .init(color: YumePalette.window.opacity(dark ? 0.58 : 0.69), location: 0),
                    .init(color: YumePalette.window.opacity(dark ? 0.39 : 0.49), location: 0.38),
                    .init(color: YumePalette.window.opacity(dark ? 0.83 : 0.87), location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
        .background {
            RadialGradient(
                colors: [YumePalette.ambient.opacity(0.24), YumePalette.window],
                center: .center, startRadius: 0, endRadius: 490
            )
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func stage(cardWidth: CGFloat) -> some View {
        let pitch = cardWidth * 0.59
        let currentPosition = bounded(position - dragDistance / pitch)
        let center = Int(currentPosition.rounded())
        let slots = wraps ? Array((center - 3)...(center + 3)) : Array(games.indices)

        return ZStack {
            ForEach(slots, id: \.self) { slot in
                let game = games[gameIndex(at: slot)]
                let offset = CGFloat(slot) - currentPosition
                Button {
                    if slot == center, game.id == selected.id {
                        onDetails(game)
                    } else {
                        move(to: slot)
                    }
                } label: {
                    cover(
                        game, width: cardWidth,
                        focused: slot == center && game.id == selected.id
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(game.displayTitle)
                .accessibilityAddTraits(game.id == selected.id ? .isSelected : [])
                .accessibilityIdentifier("carousel-cover-\(game.title)")
                .accessibilityHidden(abs(offset) > 1.15)
                .allowsHitTesting(abs(offset) < 2.25)
                .modifier(CarouselCardPlacement(
                    offset: offset, spread: spread, width: cardWidth,
                    fadeEnd: wraps ? min(3, CGFloat(games.count) / 2) : 3
                ))
                .zIndex(-abs(offset))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .highPriorityGesture(
            DragGesture(minimumDistance: 8)
                .updating($dragDistance) { value, distance, _ in
                    if abs(value.translation.width) > abs(value.translation.height) {
                        distance = value.translation.width
                    }
                }
                .onEnded { value in
                    guard games.count > 1, abs(value.translation.width) > abs(value.translation.height) else { return }
                    let travel = -value.translation.width / pitch
                    let momentum = (value.translation.width - value.predictedEndTranslation.width) / pitch
                    let destination = position + travel + min(1.3, max(-1.3, momentum))
                    let rounded = Int(bounded(destination).rounded())
                    let began = Int(position.rounded())
                    move(to: rounded == began && abs(travel) > 0.16 ? began + (travel > 0 ? 1 : -1) : rounded)
                }
        )
        .background {
            if games.count > 1 {
                CarouselScrollInput { delta in scroll(by: delta / pitch) }
                    .accessibilityHidden(true)
            }
        }
        .mask {
            LinearGradient(stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.09),
                .init(color: .black, location: 0.91),
                .init(color: .clear, location: 1)
            ], startPoint: .leading, endPoint: .trailing)
        }
    }

    private func cover(_ game: Game, width: CGFloat, focused: Bool) -> some View {
        let running = focused && runningGameID == game.id

        return GameArtwork(game: game, placeholderIconSize: 64)
            .frame(width: width, height: width)
            .clipShape(.rect(cornerRadius: 15))
            .overlay {
                RoundedRectangle(cornerRadius: 15).strokeBorder(.white.opacity(0.19))
            }
            .shadow(color: .black.opacity(0.17), radius: 12, y: 9)
            .background {
                if focused {
                    vinyl(for: game, size: width * 0.91, spinning: running && !reduceMotion)
                        .offset(x: running ? width * 0.46 : 0)
                        .opacity(running ? 1 : 0)
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.31), value: running)
            .contentShape(.rect(cornerRadius: 15))
    }

    private func vinyl(for game: Game, size: CGFloat, spinning: Bool) -> some View {
        TimelineView(.animation(paused: !spinning)) { context in
            ZStack {
                Circle().fill(.black)
                ForEach(2..<13) { ring in
                    Circle()
                        .strokeBorder(.white.opacity(ring.isMultiple(of: 3) ? 0.12 : 0.05))
                        .padding(CGFloat(ring) * size * 0.028)
                }
                Circle().fill(AngularGradient(
                    colors: [.clear, .white.opacity(0.22), .clear, .clear, .white.opacity(0.16), .clear],
                    center: .center
                ))
                GameArtwork(game: game)
                    .frame(width: size * 0.31, height: size * 0.31)
                    .clipShape(Circle())
                Circle().fill(.black).frame(width: 6, height: 6)
            }
            .frame(width: size, height: size)
            .rotationEffect(.degrees(spinning ? context.date.timeIntervalSinceReferenceDate * 198 : 0))
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var caption: some View {
        VStack(spacing: 11) {
            Text(selected.displayTitle)
                .font(.system(size: 25, weight: .semibold, design: .serif))
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(YumePalette.paper)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("carousel-title")
                .contentTransition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selected.id)

            HStack(spacing: 12) {
                arrow("Previous Cover", icon: "chevron.left", direction: -1)
                Text("\(selectedIndex + 1) / \(games.count)")
                    .font(.system(size: 13, weight: .medium).monospacedDigit())
                    .foregroundStyle(YumePalette.secondary)
                    .contentTransition(.numericText(value: Double(selectedIndex)))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: selectedIndex)
                    .frame(minWidth: 63)
                    .accessibilityIdentifier("carousel-position")
                arrow("Next Cover", icon: "chevron.right", direction: 1)
            }

            HStack(spacing: 10) {
                GamePrimaryButton(game: selected, running: runningGameID == selected.id) {
                    onPlay(selected)
                }
                .disabled(runningGameID != nil)
                Button {
                    onDetails(selected)
                } label: {
                    Label("Details", systemImage: "arrow.up.right").gameActionLabel()
                }
                .nativeAction()
                .accessibilityIdentifier("carousel-details")
            }
        }
        .padding(.horizontal, YumePalette.margin)
    }

    private func arrow(_ title: LocalizedStringKey, icon: String, direction: Int) -> some View {
        Button {
            move(to: Int(position.rounded()) + direction)
        } label: {
            Image(systemName: icon).toolbarIconLabel()
        }
        .nativeIconButton()
        .disabled(!wraps && !games.indices.contains(selectedIndex + direction))
        .accessibilityLabel(Text(title))
        .help(Text(title))
        .accessibilityIdentifier(direction < 0 ? "carousel-previous" : "carousel-next")
    }

    private func scroll(by fraction: CGFloat) {
        wheelIdle?.cancel()
        position = bounded(position - fraction)
        wheelIdle = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(140))
            guard !Task.isCancelled else { return }
            move(to: Int(position.rounded()))
        }
    }

    private func move(to slot: Int, notify: Bool = true) {
        wheelIdle?.cancel()
        wheelIdle = nil
        let target = Int(bounded(CGFloat(slot)))
        withAnimation(reduceMotion ? nil : .spring(duration: 0.40, bounce: 0.08)) {
            position = CGFloat(target)
        }
        if notify { onSelect(games[gameIndex(at: target)]) }
    }

    private func nearestPosition(for index: Int) -> Int {
        guard wraps else { return index }
        let current = Int(position.rounded())
        let offset = gameIndex(at: index - gameIndex(at: current) + games.count / 2) - games.count / 2
        return current + offset
    }

    private func bounded(_ value: CGFloat) -> CGFloat {
        wraps ? value : min(CGFloat(games.count - 1), max(0, value))
    }

    private func gameIndex(at slot: Int) -> Int {
        (slot % games.count + games.count) % games.count
    }
}

private nonisolated struct CarouselCardPlacement: AnimatableModifier {
    var offset: CGFloat
    var spread: CGFloat
    let width: CGFloat
    let fadeEnd: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(offset, spread) }
        set { (offset, spread) = (newValue.first, newValue.second) }
    }

    func body(content: Content) -> some View {
        let distance = offset * spread
        let reach = abs(distance)
        let direction = distance.sign == .minus ? -1.0 : 1.0
        let spacing = reach * 0.46 + tanh(reach * 1.25) * 0.53
        let fadeStart = min(1.6, fadeEnd - 0.34)
        let fade = min(1, max(0, (abs(offset) - fadeStart) / (fadeEnd - fadeStart)))

        content
            .brightness(-Double(min(reach * 0.055, 0.18)))
            .scaleEffect(1 - tanh(reach * 0.66) * 0.23)
            .rotationEffect(.degrees(-Double(direction * spacing * 6)))
            .rotation3DEffect(.degrees(Double(tanh(distance * 1.16) * 25)), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .offset(x: direction * spacing * width * 0.65, y: (spacing * spacing * 0.041 - 0.035) * width)
            .opacity(1 - fade * fade * (3 - 2 * fade))
    }
}

private struct CarouselScrollInput: NSViewRepresentable {
    var onScroll: (CGFloat) -> Void

    func makeNSView(context: Context) -> ScrollArea { ScrollArea() }

    func updateNSView(_ nsView: ScrollArea, context: Context) {
        nsView.onScroll = onScroll
    }

    static func dismantleNSView(_ nsView: ScrollArea, coordinator: ()) {
        nsView.removeMonitor()
    }

    final class ScrollArea: NSView {
        var onScroll: ((CGFloat) -> Void)?
        private var monitor: Any?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            removeMonitor()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self, let window, window == event.window,
                      bounds.contains(convert(event.locationInWindow, from: nil)),
                      abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
                else { return event }
                let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 12
                onScroll?(event.scrollingDeltaX * scale)
                return nil
            }
        }

        func removeMonitor() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }
}
