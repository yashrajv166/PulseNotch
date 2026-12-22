import SwiftUI
import AppKit

@MainActor
final class NotchState: ObservableObject {
    @Published var isExpanded: Bool = false
    /// Drives expanded inner content fade/scale independently from the shell frame
    /// so closing fades content out cleanly BEFORE the black island glides shut.
    @Published var contentVisible: Bool = false
    @Published var isPinned: Bool = false
    @Published var isDragTargeted: Bool = false
    @Published var activeTab: NotchTab = .music
    @Published var geometry: ScreenGeometry
    @Published var selectedDisplayID: CGDirectDisplayID?

    let settings: AppSettings

    private var hoverWorkItem: DispatchWorkItem?
    private var transitionWorkItem: DispatchWorkItem?
    private var lastDesiredExpanded: Bool = false

    init(settings: AppSettings) {
        self.settings = settings
        self.activeTab = settings.defaultTab
        let screen = ScreenGeometry.preferredScreen()
        self.selectedDisplayID = screen?.displayID
        self.geometry = screen.map(ScreenGeometry.current(for:)) ?? ScreenGeometry(
            screenFrame: NSRect(x: 0, y: 0, width: 1440, height: 900),
            hasNotch: false,
            notchWidth: 196,
            notchHeight: 30,
            topOffset: 6
        )
    }

    func refreshGeometry() {
        if let screen = ScreenGeometry.preferredScreen(id: selectedDisplayID) {
            selectedDisplayID = screen.displayID
            let updated = ScreenGeometry.current(for: screen)
            if updated != geometry {
                geometry = updated
            }
        }
    }

    func selectScreen(_ screen: NSScreen) {
        selectedDisplayID = screen.displayID
        geometry = ScreenGeometry.current(for: screen)
    }

    func selectTab(_ tab: NotchTab) {
        if activeTab == tab { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
            activeTab = tab
        }
    }

    func expand(tab: NotchTab? = nil) {
        cancelPendingHover()
        cancelPendingTransition()
        lastDesiredExpanded = true
        if let tab {
            activeTab = tab
        }
        guard !isExpanded else {
            if !contentVisible {
                withAnimation(.easeOut(duration: 0.18)) {
                    contentVisible = true
                }
            }
            return
        }

        // 1. Open shell smoothly with a crisp Apple-style spring
        withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
            isExpanded = true
        }

        // 2. Fade & settle inner content slightly after shell starts opening
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self, self.isExpanded else { return }
                withAnimation(.easeOut(duration: 0.20)) {
                    self.contentVisible = true
                }
            }
        }
        transitionWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.055, execute: item)
    }

    func collapse(force: Bool = false) {
        cancelPendingHover()
        if !force && (isPinned || isDragTargeted) { return }
        cancelPendingTransition()
        lastDesiredExpanded = false
        guard isExpanded || contentVisible else { return }

        // 1. Fade expanded content out fast so nothing ghosts across the shrinking island
        withAnimation(.easeOut(duration: 0.11)) {
            contentVisible = false
        }

        // 2. Glide the black island cleanly back into the notch with zero bounce overshoot
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self, !self.lastDesiredExpanded else { return }
                withAnimation(.timingCurve(0.32, 0.0, 0.18, 1.0, duration: 0.28)) {
                    self.isExpanded = false
                }
            }
        }
        transitionWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04, execute: item)
    }

    func toggle() {
        if isExpanded {
            collapse(force: true)
        } else {
            expand()
        }
    }

    func togglePin() {
        isPinned.toggle()
        if isPinned && !isExpanded {
            expand()
        }
    }

    /// Unified hover update called from a single pointer tracker so nothing fights.
    func updateHover(inside: Bool) {
        if inside {
            guard !isExpanded else {
                cancelPendingHover()
                lastDesiredExpanded = true
                if !contentVisible {
                    cancelPendingTransition()
                    withAnimation(.easeOut(duration: 0.16)) {
                        contentVisible = true
                    }
                }
                return
            }
            if lastDesiredExpanded && hoverWorkItem != nil { return }
            lastDesiredExpanded = true
            cancelPendingHover()
            let item = DispatchWorkItem { [weak self] in
                Task { @MainActor in
                    guard let self, self.lastDesiredExpanded else { return }
                    self.expand()
                }
            }
            hoverWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + settings.expandDelay, execute: item)
        } else {
            guard isExpanded, !isPinned, !isDragTargeted else {
                lastDesiredExpanded = isExpanded
                cancelPendingHover()
                return
            }
            if !lastDesiredExpanded && hoverWorkItem != nil { return }
            lastDesiredExpanded = false
            cancelPendingHover()
            let item = DispatchWorkItem { [weak self] in
                Task { @MainActor in
                    guard let self, !self.lastDesiredExpanded, !self.isPinned, !self.isDragTargeted else { return }
                    self.collapse()
                }
            }
            hoverWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + settings.collapseDelay, execute: item)
        }
    }

    func setDragTargeted(_ targeted: Bool) {
        guard isDragTargeted != targeted else { return }
        isDragTargeted = targeted
        if targeted {
            expand(tab: .shelf)
        }
    }

    func cancelPendingHover() {
        hoverWorkItem?.cancel()
        hoverWorkItem = nil
    }

    func cancelPendingTransition() {
        transitionWorkItem?.cancel()
        transitionWorkItem = nil
    }
}
