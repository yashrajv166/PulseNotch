import SwiftUI
import AppKit

@MainActor
final class NotchState: ObservableObject {
    @Published var isExpanded: Bool = false
    @Published var isPinned: Bool = false
    @Published var isDragTargeted: Bool = false
    @Published var activeTab: NotchTab = .music
    @Published var geometry: ScreenGeometry
    @Published var selectedDisplayID: CGDirectDisplayID?

    private var hoverWorkItem: DispatchWorkItem?
    private var lastDesiredExpanded: Bool = false

    init() {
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
        lastDesiredExpanded = true
        if let tab {
            activeTab = tab
        }
        guard !isExpanded else { return }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.80)) {
            isExpanded = true
        }
    }

    func collapse(force: Bool = false) {
        cancelPendingHover()
        if !force && (isPinned || isDragTargeted) { return }
        lastDesiredExpanded = false
        guard isExpanded else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
            isExpanded = false
        }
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
            DispatchQueue.main.asyncAfter(deadline: .now() + NotchMetrics.expandDelay, execute: item)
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
            DispatchQueue.main.asyncAfter(deadline: .now() + NotchMetrics.collapseDelay, execute: item)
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
}
