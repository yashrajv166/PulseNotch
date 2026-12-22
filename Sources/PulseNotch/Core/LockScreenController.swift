import AppKit
import SwiftUI

/// Presents the iPhone-style Lock Screen music player over screensavers, on screen lock
/// (where macOS WindowServer permits), or on demand via the menu bar / shortcut.
/// Note: macOS protects the password loginwindow shield using private system APIs, so
/// PulseNotch uses strictly public APIs (`CGShieldingWindowLevel()` + distributed lock events).
@MainActor
final class LockScreenController: ObservableObject {
    @Published var isVisible: Bool = false

    private let media: MediaService
    private let state: NotchState
    private let settings: AppSettings
    private var window: NSWindow?
    private var keyMonitor: Any?
    private var observers: [NSObjectProtocol] = []

    init(media: MediaService, state: NotchState, settings: AppSettings) {
        self.media = media
        self.state = state
        self.settings = settings
        registerLockObservers()
    }

    func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        guard let screen = ScreenGeometry.preferredScreen(id: state.selectedDisplayID) else { return }
        if isVisible, let window {
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            return
        }

        state.collapse(force: true)

        let panel = NSPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.isOpaque = true
        panel.backgroundColor = .black
        panel.hasShadow = false
        panel.hidesOnDeactivate = false

        let view = LockScreenPlayerView(initialExpandedArtwork: settings.lockPlayerExpandArtwork) { [weak self] in
            self?.hide()
        }
        .environmentObject(media)

        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: screen.frame.size)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
        panel.setFrame(screen.frame, display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.28
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        self.window = panel
        self.isVisible = true

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isVisible else { return event }
            if event.keyCode == 53 { // Escape
                self.hide()
                return nil
            }
            if event.keyCode == 49 { // Space toggles play/pause
                self.media.playPause()
                return nil
            }
            return event
        }
    }

    func hide() {
        guard let window else {
            isVisible = false
            return
        }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        let closingWindow = window
        self.window = nil
        self.isVisible = false

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            closingWindow.animator().alphaValue = 0
        }, completionHandler: {
            closingWindow.close()
        })
    }

    private func registerLockObservers() {
        let dnc = DistributedNotificationCenter.default()

        observers.append(
            dnc.addObserver(forName: NSNotification.Name("com.apple.screensaver.didstart"), object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.settings.autoShowLockPlayer, self.media.isPlaying else { return }
                    self.show()
                }
            }
        )

        observers.append(
            dnc.addObserver(forName: NSNotification.Name("com.apple.screensaver.didstop"), object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.hide()
                }
            }
        )

        observers.append(
            dnc.addObserver(forName: NSNotification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.state.collapse(force: true)
                    if self.settings.autoShowLockPlayer && self.media.isPlaying {
                        self.show()
                    }
                }
            }
        )

        observers.append(
            dnc.addObserver(forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.hide()
                }
            }
        )
    }

    func tearDown() {
        let dnc = DistributedNotificationCenter.default()
        for observer in observers {
            dnc.removeObserver(observer)
        }
        observers.removeAll()
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        window?.close()
        window = nil
    }
}
