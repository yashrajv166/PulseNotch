import SwiftUI
import AppKit

@MainActor
final class NotchState: ObservableObject {
    @Published var isExpanded: Bool = false
    @Published var isPinned: Bool = false
    @Published var isHovering: Bool = false
    @Published var isDragTargeted: Bool = false
    @Published var activeTab: NotchTab = .music
    @Published var geometry: ScreenGeometry
    @Published var selectedDisplayID: CGDirectDisplayID?

    private var hoverWorkItem: DispatchWorkItem?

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

    func expand(tab: NotchTab? = nil) {
        cancelPendingHover()
        if let tab {
            activeTab = tab
        }
        if !isExpanded {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                isExpanded = true
            }
        }
    }

    func collapse(force: Bool = false) {
        cancelPendingHover()
        if isPinned && !force { return }
        if isDragTargeted && !force { return }
        if isExpanded {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                isExpanded = false
            }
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

    func scheduleExpand(delay: TimeInterval = NotchMetrics.expandDelay) {
        isHovering = true
        guard !isExpanded else {
            cancelPendingHover()
            return
        }
        cancelPendingHover()
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.expand()
            }
        }
        hoverWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    func scheduleCollapse(delay: TimeInterval = NotchMetrics.collapseDelay) {
        isHovering = false
        guard isExpanded, !isPinned, !isDragTargeted else {
            cancelPendingHover()
            return
        }
        cancelPendingHover()
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self, !self.isHovering, !self.isPinned, !self.isDragTargeted else { return }
                self.collapse()
            }
        }
        hoverWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    func setDragTargeted(_ targeted: Bool) {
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
