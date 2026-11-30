import AppKit
import SwiftUI

/// Two fingers swiped sideways over the sidebar slide it to the next or previous space, as in Arc.
/// The sidebar follows the fingers, and the space changes once they let go far or fast enough.
@MainActor
@Observable
final class SpaceSwipe {
    @ObservationIgnored private(set) var offset: CGFloat = 0 {
        didSet { onOffsetChange?(offset) }
    }
    @ObservationIgnored var onOffsetChange: ((CGFloat) -> Void)?
    /// Called right before the space coming in becomes the selected one.
    @ObservationIgnored var onSwitch: (() -> Void)?

    /// The space coming in beside the selected one.
    var neighbor: Space? {
        offset == 0 ? nil : neighbor(offset < 0 ? 1 : -1)
    }

    @ObservationIgnored private let state: BrowserState
    @ObservationIgnored private var phase = Phase.idle
    @ObservationIgnored private var travel = CGSize.zero
    @ObservationIgnored private var fingersOffset: CGFloat = 0
    /// The fingers' last moves, for their speed when they let go.
    @ObservationIgnored private var recentMoves: [(time: TimeInterval, delta: CGFloat)] = []
    /// The scroll that goes on by itself after the fingers left the trackpad belongs to the swipe.
    @ObservationIgnored private var swallowsMomentum = false
    @ObservationIgnored private var animation: Task<Void, Never>?
    /// Where the last swipe is going while it ends by itself.
    @ObservationIgnored private var pendingSpace: Space?
    /// Tells AppKit's tracking of an earlier swipe to stop.
    @ObservationIgnored private var trackingGeneration = 0

    private enum Phase {
        case idle, deciding, swiping, ignoring
    }

    init(state: BrowserState) {
        self.state = state
    }

    /// Whether the event is part of a swipe, and shouldn't scroll the tabs. `startsHere` is
    /// whether the pointer is over the sidebar.
    func handle(_ event: NSEvent, width: CGFloat, startsHere: Bool) -> Bool {
        if !event.momentumPhase.isEmpty {
            let swallows = swallowsMomentum
            if event.momentumPhase.contains(.ended) || event.momentumPhase.contains(.cancelled) { swallowsMomentum = false }
            return swallows
        }
        if event.phase.contains(.began) {
            settle()
            swallowsMomentum = false
            travel = .zero
            phase = startsHere && !state.isLibraryShown ? .deciding : .idle
        }
        guard phase != .idle, !event.phase.isEmpty else { return false }
        let isOver = event.phase.contains(.ended) || event.phase.contains(.cancelled)
        // With natural scrolling the deltas follow the fingers, without it they're reversed.
        let delta = event.isDirectionInvertedFromDevice ? event.scrollingDeltaX : -event.scrollingDeltaX

        // Decided on the first move, as the tabs would scroll otherwise.
        if phase == .deciding {
            travel.width += abs(delta)
            travel.height += abs(event.scrollingDeltaY)
            if travel.width + travel.height > 0 {
                phase = travel.width > travel.height ? .swiping : .ignoring
                if phase == .swiping, NSEvent.isSwipeTrackingFromScrollEventsEnabled {
                    phase = .idle
                    track(event, width: width)
                    return true
                }
                if phase == .swiping { begin() }
            }
        }
        switch phase {
        case .swiping:
            move(by: delta)
            if isOver { finish(width: width) }
            return true
        case .deciding where isOver, .ignoring where isOver:
            phase = .idle
            return false
        default:
            return false
        }
    }

    /// AppKit follows the rest of the swipe as it does for pages in Safari: speed, the slide on
    /// after the fingers let go and the give past the first and last space all feel the same.
    /// It only does with Swipe between pages on in the trackpad's settings.
    private func track(_ event: NSEvent, width: CGFloat) {
        let previous = neighbor(-1), next = neighbor(1)
        let generation = trackingGeneration
        event.trackSwipeEvent(
            options: [.lockDirection, .clampGestureAmount],
            dampenAmountThresholdMin: next == nil ? 0 : -1,
            max: previous == nil ? 0 : 1
        ) { [weak self] amount, phase, isComplete, stop in
            guard let self, generation == self.trackingGeneration else {
                stop.pointee = true
                return
            }
            if phase == .ended { self.pendingSpace = amount > 0 ? previous : next }
            if phase == .cancelled { self.pendingSpace = nil }
            self.offset = amount * width
            guard isComplete else { return }
            if let space = self.pendingSpace { self.select(space) }
        }
    }

    /// A swipe started while the last one still ends by itself: the last one ends at once, so the
    /// new one starts from the space it was going to.
    private func settle() {
        trackingGeneration += 1
        animation?.cancel()
        animation = nil
        if let space = pendingSpace {
            select(space)
        } else if offset != 0 {
            offset = 0
        }
    }

    /// The space's sidebar is already in place, beside the old one.
    private func select(_ space: Space) {
        pendingSpace = nil
        onSwitch?()
        state.selectedSpaceID = space.id
        offset = 0
    }

    private func begin() {
        animation?.cancel()
        fingersOffset = offset
        recentMoves = []
    }

    private func move(by delta: CGFloat) {
        fingersOffset += delta
        if delta != 0 { recentMoves.append((CACurrentMediaTime(), delta)) }
        // Past the first or last space, the sidebar only gives a little.
        offset = neighbor(fingersOffset < 0 ? 1 : -1) == nil ? fingersOffset / 4 : fingersOffset
    }

    private func finish(width: CGFloat) {
        phase = .idle
        swallowsMomentum = true
        let direction = fingersOffset < 0 ? 1 : -1
        // In points a second, over the last tenth of a second.
        let now = CACurrentMediaTime()
        let speed = recentMoves.filter { now - $0.time < 0.1 }.reduce(0) { $0 + $1.delta } / 0.1
        let isFlick = abs(speed) > 300 && (speed < 0) == (fingersOffset < 0)
        guard let space = neighbor(direction), abs(fingersOffset) > width * 0.25 || isFlick else {
            return animate(to: 0, duration: 0.2)
        }
        pendingSpace = space
        animate(to: -CGFloat(direction) * width, duration: 0.2) { [weak self] in
            self?.select(space)
        }
    }

    func neighbor(_ direction: Int) -> Space? {
        guard let index = state.spaces.firstIndex(where: { $0.id == state.selectedSpaceID }),
              state.spaces.indices.contains(index + direction) else { return nil }
        return state.spaces[index + direction]
    }

    /// Frame by frame, as SwiftUI doesn't animate the outline, an AppKit view.
    private func animate(to target: CGFloat, duration: Double, then completion: (() -> Void)? = nil) {
        animation?.cancel()
        let start = offset
        let began = CACurrentMediaTime()
        animation = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let progress = min((CACurrentMediaTime() - began) / duration, 1)
                self.offset = start + (target - start) * (1 - pow(1 - progress, 3))
                if progress >= 1 {
                    completion?()
                    return
                }
                try? await Task.sleep(for: .milliseconds(8))
            }
        }
    }
}

/// The part of the sidebar that belongs to the selected space, and the next or previous one beside
/// it while swiping. They slide by moving the bounds of the view holding them, which AppKit does
/// without laying them out or drawing them again. SwiftUI moved the outline and the tiles frame by
/// frame, and they lagged and showed twice.
struct SpaceSlider: NSViewRepresentable {
    let swipe: SpaceSwipe
    /// The content for a space, nil for the selected one.
    let content: (UUID?) -> AnyView

    func makeNSView(context: Context) -> SpaceSliderView {
        SpaceSliderView(swipe: swipe)
    }

    func updateNSView(_ view: SpaceSliderView, context: Context) {
        view.content = content
    }
}

final class SpaceSliderView: NSView {
    var content: (UUID?) -> AnyView = { _ in AnyView(EmptyView()) } {
        didSet {
            current.rootView = content(nil)
            if let neighbor, let neighborID { neighbor.rootView = content(neighborID) }
        }
    }

    private let swipe: SpaceSwipe
    private var current = SpaceSliderView.makeHost()
    private var neighbor: NSHostingView<AnyView>?
    private var neighborID: UUID?
    private var monitor: Any?

    init(swipe: SpaceSwipe) {
        self.swipe = swipe
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        addSubview(current)
        swipe.onOffsetChange = { [weak self] offset in self?.slide(to: offset) }
        swipe.onSwitch = { [weak self] in self?.keepNeighbor() }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private static func makeHost() -> NSHostingView<AnyView> {
        let host = NSHostingView(rootView: AnyView(EmptyView()))
        host.sizingOptions = []
        host.safeAreaRegions = []
        return host
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }

    override func layout() {
        super.layout()
        current.frame = NSRect(origin: .zero, size: frame.size)
        placeNeighbor()
    }

    /// On the side the selected space's part moves away from.
    private func placeNeighbor() {
        neighbor?.frame = NSRect(origin: NSPoint(x: bounds.minX > 0 ? frame.width : -frame.width, y: 0), size: frame.size)
    }

    private func slide(to offset: CGFloat) {
        let id = swipe.neighbor?.id
        if id != neighborID {
            neighbor?.removeFromSuperview()
            neighbor = nil
            neighborID = id
            if let id {
                let host = Self.makeHost()
                host.rootView = content(id)
                addSubview(host)
                neighbor = host
            }
        }
        setBoundsOrigin(NSPoint(x: -offset, y: 0))
        placeNeighbor()
    }

    /// The space coming in is already drawn where it ends up, so its view stays as the selected
    /// space's, with nothing to draw again.
    private func keepNeighbor() {
        guard let neighbor else { return }
        current.removeFromSuperview()
        current = neighbor
        self.neighbor = nil
        neighborID = nil
        setBoundsOrigin(.zero)
        current.frame = NSRect(origin: .zero, size: frame.size)
    }

    override func viewDidMoveToWindow() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, event.window === self.window else { return event }
            let isInside = self.bounds.contains(self.convert(event.locationInWindow, from: nil))
            return self.swipe.handle(event, width: self.frame.width, startsHere: isInside) ? nil : event
        }
    }
}
