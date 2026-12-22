import AppKit
import SwiftUI

@main
struct PulseNotchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var windowController: NotchWindowController?
    private var lockController: LockScreenController?

    let state = NotchState()
    let media = MediaService()
    let shelf = FileShelfService()
    let clipboard = ClipboardService()
    let stats = SystemStatsService()
    let timer = TimerService()
    let calendar = CalendarService()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep app out of the Dock even when run directly via `swift run`
        NSApp.setActivationPolicy(.accessory)

        setupMenuBarItem()

        let controller = NotchWindowController(
            state: state,
            media: media,
            shelf: shelf,
            clipboard: clipboard,
            stats: stats,
            timer: timer,
            calendar: calendar
        )
        controller.show()
        windowController = controller

        lockController = LockScreenController(media: media, state: state)
    }

    func applicationWillTerminate(_ notification: Notification) {
        lockController?.tearDown()
        windowController?.tearDown()
    }

    private func setupMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "PulseNotch")
            button.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        self.statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let toggleTitle = state.isExpanded ? "Collapse Notch" : "Expand Notch"
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(toggleNotch), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let pinTitle = state.isPinned ? "Unpin Notch" : "Pin Notch Open"
        let pinItem = NSMenuItem(title: pinTitle, action: #selector(togglePin), keyEquivalent: "")
        pinItem.target = self
        menu.addItem(pinItem)

        let lockTitle = (lockController?.isVisible == true) ? "Hide Lock Style Player" : "Lock Style Music Player"
        let lockItem = NSMenuItem(title: lockTitle, action: #selector(toggleLockPlayer), keyEquivalent: "")
        lockItem.target = self
        menu.addItem(lockItem)

        menu.addItem(.separator())

        let tabsItem = NSMenuItem(title: "Jump to Tab", action: nil, keyEquivalent: "")
        let tabsSubmenu = NSMenu()
        for tab in NotchTab.allCases {
            let tabItem = NSMenuItem(title: tab.title, action: #selector(selectTab(_:)), keyEquivalent: "")
            tabItem.target = self
            tabItem.representedObject = tab.rawValue
            tabItem.state = state.activeTab == tab ? .on : .off
            tabsSubmenu.addItem(tabItem)
        }
        tabsItem.submenu = tabsSubmenu
        menu.addItem(tabsItem)

        if NSScreen.screens.count > 1 {
            let displayItem = NSMenuItem(title: "Display", action: nil, keyEquivalent: "")
            let displaySubmenu = NSMenu()
            for screen in NSScreen.screens {
                let title = screen.localizedName + (screen.safeAreaInsets.top > 0 ? " (Notch)" : "")
                let item = NSMenuItem(title: title, action: #selector(selectDisplay(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = screen.displayID
                item.state = screen.displayID == state.selectedDisplayID ? .on : .off
                displaySubmenu.addItem(item)
            }
            displayItem.submenu = displaySubmenu
            menu.addItem(displayItem)
        }

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit PulseNotch", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func toggleNotch() {
        state.toggle()
    }

    @objc private func togglePin() {
        state.togglePin()
    }

    @objc private func toggleLockPlayer() {
        lockController?.toggle()
    }

    @objc private func selectTab(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let tab = NotchTab(rawValue: raw) else { return }
        state.expand(tab: tab)
    }

    @objc private func selectDisplay(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? CGDirectDisplayID,
              let screen = NSScreen.screens.first(where: { $0.displayID == id }) else { return }
        state.selectScreen(screen)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
