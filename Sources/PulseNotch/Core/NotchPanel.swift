import AppKit
import SwiftUI
import Combine

/// Borderless floating panel pinned cleanly at the top-center of the active display.
/// Accepts first-mouse clicks so tab buttons and controls fire IMMEDIATELY without activating the app.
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
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
    }
}

/// Custom NSHostingView that:
/// 1. Forwards hits ONLY inside the active island bounds (click-through everywhere else).
/// 2. Returns `true` from `acceptsFirstMouse(for:)` so tab buttons & controls work on the very first click.
final class PassthroughHostingView<Content: View>: NSHostingView<Content> {
    var activeHitRectProvider: (() -> NSRect)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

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
    let settings: AppSettings
    let media: MediaService
    let shelf: FileShelfService
    let clipboard: ClipboardService
    let stats: SystemStatsService
    let timer: TimerService
    let calendar: CalendarService

    private var panel: NotchPanel?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var cancellables = Set<AnyCancellable>()

    init(
        state: NotchState,
        settings: AppSettings,
        media: MediaService,
        shelf: FileShelfService,
        clipboard: ClipboardService,
        stats: SystemStatsService,
        timer: TimerService,
        calendar: CalendarService
    ) {
        self.state = state
        self.settings = settings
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
            .environmentObject(settings)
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

    private func activeTopOffset() -> CGFloat {
        state.isExpanded ? 0 : state.geometry.topOffset
    }

    private func localActiveRect() -> NSRect {
        guard let panel else { return .zero }
        let bounds = NSRect(origin: .zero, size: panel.frame.size)
        let size = currentIslandSize()
        let hPad: CGFloat = state.isExpanded ? 10 : NotchMetrics.collapsedHoverPadding
        let vPad: CGFloat = state.isExpanded ? 12 : NotchMetrics.collapsedHoverPadding
        let topOffset = activeTopOffset()
        let w = size.width + hPad * 2
        let h = size.height + vPad + topOffset
        let x = (bounds.width - w) / 2
        let y = bounds.height - h
        return NSRect(x: x, y: y, width: w, height: h)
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
            return CGSize(width: settings.sizePreset.width, height: settings.sizePreset.height)
        }
        let hasMusic = settings.showMusicInCollapsed && (media.isPlaying || !media.trackTitle.isEmpty)
        let hasTimer = settings.showTimerInCollapsed && timer.isRunning
        let hasCalendar = settings.showCalendarInCollapsed && calendar.nextEventCountdownShort != nil
        let showLeft = hasMusic
        let showRight = hasTimer || hasCalendar || (settings.showMusicInCollapsed && media.isPlaying)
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
        // Unified pointer tracking across BOTH background (global) and over-notch (local) movement
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            Task { @MainActor in
                self?.handlePointerEvent(event)
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            self?.handlePointerEvent(event)
            return event
        }

        // Collapse on click outside the expanded notch (unless pinned or disabled in Settings)
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.state.isExpanded && !self.state.isPinned && self.settings.clickOutsideToCollapse {
                    let point = NSEvent.mouseLocation
                    if !self.screenActiveRect().contains(point) {
                        self.state.collapse()
                    }
                }
            }
        }

        // Escape collapses; 1-6 switches tabs when expanded & not typing in a text field
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.state.isExpanded else { return event }
            if event.keyCode == 53 {
                self.state.collapse(force: true)
                return nil
            }
            let isEditingText = (self.panel?.firstResponder is NSTextView)
            if !isEditingText,
               let chars = event.charactersIgnoringModifiers,
               let digit = Int(chars),
               let tab = NotchTab.fromShortcut(digit) {
                self.state.selectTab(tab)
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

        if event.type == .leftMouseDragged {
            if inside {
                state.setDragTargeted(true)
            }
            return
        }

        state.updateHover(inside: inside)
    }

    func tearDown() {
        if let globalMouseMonitor { NSEvent.removeMonitor(globalMouseMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        if let globalClickMonitor { NSEvent.removeMonitor(globalClickMonitor) }
        if let localKeyMonitor { NSEvent.removeMonitor(localKeyMonitor) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        panel?.close()
        panel = nil
    }
}
