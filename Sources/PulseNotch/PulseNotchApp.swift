import AppKit
import SwiftUI

@main
struct PulseNotchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(appDelegate.settings)
                .environmentObject(appDelegate.state)
                .environmentObject(appDelegate.lockController)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var windowController: NotchWindowController?
    private var settingsWindow: NSWindow?

    let settings = AppSettings()
    lazy var state = NotchState(settings: settings)
    let media = MediaService()
    let shelf = FileShelfService()
    let clipboard = ClipboardService()
    let stats = SystemStatsService()
    let timer = TimerService()
    let calendar = CalendarService()
    lazy var lockController = LockScreenController(media: media, state: state, settings: settings)

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep app out of the Dock even when run directly via `swift run`
        NSApp.setActivationPolicy(.accessory)

        setupMenuBarItem()

        let controller = NotchWindowController(
            state: state,
            settings: settings,
            media: media,
            shelf: shelf,
            clipboard: clipboard,
            stats: stats,
            timer: timer,
            calendar: calendar
        )
        controller.show()
        windowController = controller

        // Eagerly initialize lock-screen notification listeners
        _ = lockController
    }

    func applicationWillTerminate(_ notification: Notification) {
        lockController.tearDown()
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

        let lockTitle = lockController.isVisible ? "Hide Lock Style Player" : "Lock Style Music Player"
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

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: "Quit PulseNotch", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func openSettings() {
        if let existing = settingsWindow {
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let hosting = NSHostingView(
            rootView: SettingsView()
                .environmentObject(settings)
                .environmentObject(state)
                .environmentObject(lockController)
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 610, height: 430),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "PulseNotch Settings"
        window.contentView = hosting
        window.isReleasedWhenClosed = false
        window.center()
        self.settingsWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func toggleNotch() {
        state.toggle()
    }

    @objc private func togglePin() {
        state.togglePin()
    }

    @objc private func toggleLockPlayer() {
        lockController.toggle()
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
