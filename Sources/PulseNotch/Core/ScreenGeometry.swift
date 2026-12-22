import AppKit

struct ScreenGeometry: Equatable {
    let screenFrame: NSRect
    let hasNotch: Bool
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let topOffset: CGFloat

    static func current(for screen: NSScreen) -> ScreenGeometry {
        let topInset = screen.safeAreaInsets.top
        if topInset > 0,
           let leftArea = screen.auxiliaryTopLeftArea,
           let rightArea = screen.auxiliaryTopRightArea {
            let computedWidth = max(168, screen.frame.width - leftArea.width - rightArea.width)
            return ScreenGeometry(
                screenFrame: screen.frame,
                hasNotch: true,
                notchWidth: computedWidth,
                notchHeight: max(32, topInset),
                topOffset: 0
            )
        }

        return ScreenGeometry(
            screenFrame: screen.frame,
            hasNotch: false,
            notchWidth: 196,
            notchHeight: 30,
            topOffset: 6
        )
    }

    static func preferredScreen(id: CGDirectDisplayID? = nil) -> NSScreen? {
        if let id,
           let match = NSScreen.screens.first(where: { $0.displayID == id }) {
            return match
        }
        // Prefer a built-in notched display first, otherwise the main screen
        if let notched = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            return notched
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    func panelFrame(width: CGFloat, height: CGFloat) -> NSRect {
        NSRect(
            x: round(screenFrame.midX - width / 2),
            y: round(screenFrame.maxY - height),
            width: width,
            height: height
        )
    }

    /// Always keeps left and right wings symmetric around the physical camera notch
    /// so neither album art nor equalizer bars ever slide underneath the hardware cutout.
    func collapsedWidth(showingLeftEar: Bool, showingRightEar: Bool) -> CGFloat {
        let wing = collapsedWingWidth(showingLeftEar: showingLeftEar, showingRightEar: showingRightEar)
        return notchWidth + 10 + wing * 2
    }

    func collapsedWingWidth(showingLeftEar: Bool, showingRightEar: Bool) -> CGFloat {
        if showingLeftEar || showingRightEar {
            return NotchMetrics.earHorizontalPadding
        }
        return 16
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}
