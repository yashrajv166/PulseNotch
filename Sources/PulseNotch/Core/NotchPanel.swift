import AppKit
import SwiftUI
import Combine

/// Borderless floating panel pinned cleanly at the top-center of the active display.
/// Passes all clicks outside the active notch island directly through to underlying apps.
final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusBarWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
    }
}

/// Custom NSHostingView that forwards hits only inside the active island bounds
/// so the invisible expanded panel area never steals clicks from apps or the menu bar.
final class PassthroughHostingView<Content: View>: NSHostingView<Content> {
    var activeHitRectProvider: (() -> NSRect)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let provider = activeHitRectProvider else {
            return super.hitTest(point)
        }
        let localPoint = convert(point, from: superview)
        if provider().contains(localPoint) {
            return super.hitTest(point)
        }
        return nil
    }
}

@MainActor
final class NotchWindowController {
    let state: NotchState
    let media: MediaService
    let shelf: FileShelfService
    let clipboard: ClipboardService
    let stats: SystemStatsService
    let timer: TimerService
    let calendar: CalendarService

    private var panel: NotchPanel?
    private var globalMouseMonitor: Any?
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var cancellables = Set<AnyCancellable>()

    init(
        state: NotchState,
        media: MediaService,
        shelf: FileShelfService,
        clipboard: ClipboardService,
        stats: SystemStatsService,
        timer: TimerService,
        calendar: CalendarService
    ) {
        self.state = state
        self.media = media
        self.shelf = shelf
        self.clipboard = clipboard
        self.stats = stats
        self.timer = timer
        self.calendar = calendar
    }

    func show() {
        let frame = state.geometry.panelFrame(
            width: NotchMetrics.panelWidth,
            height: NotchMetrics.panelHeight
        )
        let panel = NotchPanel(contentRect: frame)

        let rootView = NotchContainerView()
            .environmentObject(state)
            .environmentObject(media)
            .environmentObject(shelf)
            .environmentObject(clipboard)
            .environmentObject(stats)
            .environmentObject(timer)
            .environmentObject(calendar)

        let hostingView = PassthroughHostingView(rootView: rootView)
        hostingView.frame = NSRect(origin: .zero, size: frame.size)
        hostingView.autoresizingMask = [.width, .height]
        hostingView.activeHitRectProvider = { [weak self] in
            self?.localActiveRect() ?? .zero
        }

        panel.contentView = hostingView
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
        self.panel = panel

        bindObservers()
        installMonitors()
    }

    func reposition() {
        state.refreshGeometry()
        guard let panel else { return }
        let frame = state.geometry.panelFrame(
            width: NotchMetrics.panelWidth,
            height: NotchMetrics.panelHeight
        )
        panel.setFrame(frame, display: true)
    }

    func focusSearchInputIfNeeded() {
        panel?.makeKey()
    }

    private func activeTopOffset() -> CGFloat {
        state.isExpanded ? 0 : state.geometry.topOffset
    }

    private func localActiveRect() -> NSRect {
        guard let panel else { return .zero }
        let bounds = NSRect(origin: .zero, size: panel.frame.size)
        let size = currentIslandSize()
        let padding: CGFloat = state.isExpanded ? 8 : NotchMetrics.collapsedHoverPadding
        let topOffset = activeTopOffset()
        let w = size.width + padding * 2
        let h = size.height + padding
        let x = (bounds.width - w) / 2
        let y = bounds.height - topOffset - size.height - padding
        return NSRect(x: x, y: y, width: w, height: h + topOffset)
    }

    private func screenActiveRect() -> NSRect {
        guard let panel else { return .zero }
        let local = localActiveRect()
        return NSRect(
            x: panel.frame.origin.x + local.origin.x,
            y: panel.frame.origin.y + local.origin.y,
            width: local.width,
            height: local.height
        )
    }

    private func currentIslandSize() -> CGSize {
        if state.isExpanded {
            return CGSize(width: NotchMetrics.expandedWidth, height: NotchMetrics.expandedHeight)
        }
        let showLeft = media.isPlaying || !media.trackTitle.isEmpty
        let showRight = timer.isRunning || calendar.nextEventCountdownShort != nil
        let width = state.geometry.collapsedWidth(
            showingLeftEar: showLeft,
            showingRightEar: showRight
        )
        return CGSize(width: width, height: state.geometry.notchHeight)
    }

    private func bindObservers() {
        state.$geometry
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, let panel = self.panel else { return }
                let frame = self.state.geometry.panelFrame(
                    width: NotchMetrics.panelWidth,
                    height: NotchMetrics.panelHeight
                )
                panel.setFrame(frame, display: true)
            }
            .store(in: &cancellables)

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.reposition()
            }
        }
    }

    private func installMonitors() {
        // Track cursor entering/leaving the notch even while PulseNotch is unfocused
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            Task { @MainActor in
                self?.handlePointerEvent(event)
            }
        }

        // Collapse on click outside the expanded notch (unless pinned)
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.state.isExpanded && !self.state.isPinned {
                    let point = NSEvent.mouseLocation
                    if !self.screenActiveRect().contains(point) {
                        self.state.collapse()
                    }
                }
            }
        }

        // Escape collapses the expanded notch
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, let self, self.state.isExpanded {
                self.state.collapse(force: true)
                return nil
            }
            return event
        }
    }

    private func handlePointerEvent(_ event: NSEvent) {
        if event.type == .leftMouseUp {
            if state.isDragTargeted {
                state.setDragTargeted(false)
            }
            return
        }

        let point = NSEvent.mouseLocation
        let inside = screenActiveRect().contains(point)

        if inside {
            if event.type == .leftMouseDragged {
                state.setDragTargeted(true)
            } else {
                state.scheduleExpand()
            }
        } else {
            if event.type != .leftMouseDragged && state.isDragTargeted {
                state.setDragTargeted(false)
            }
            state.scheduleCollapse()
        }
    }

    func tearDown() {
        if let globalMouseMonitor { NSEvent.removeMonitor(globalMouseMonitor) }
        if let globalClickMonitor { NSEvent.removeMonitor(globalClickMonitor) }
        if let localKeyMonitor { NSEvent.removeMonitor(localKeyMonitor) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        panel?.close()
        panel = nil
    }
}
