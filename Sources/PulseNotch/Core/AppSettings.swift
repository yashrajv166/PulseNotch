import Combine
import Foundation
import ServiceManagement
import SwiftUI

enum NotchSizePreset: String, CaseIterable, Identifiable {
    case compact
    case balanced
    case spacious

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compact: return "Compact"
        case .balanced: return "Balanced"
        case .spacious: return "Spacious"
        }
    }

    var width: CGFloat {
        switch self {
        case .compact: return 580
        case .balanced: return 640
        case .spacious: return 700
        }
    }

    var height: CGFloat {
        switch self {
        case .compact: return 256
        case .balanced: return 276
        case .spacious: return 300
        }
    }
}

enum EqualizerColorMode: String, CaseIterable, Identifiable {
    case artwork
    case accent
    case white

    var id: String { rawValue }

    var title: String {
        switch self {
        case .artwork: return "Album Art Tint"
        case .accent: return "Pink Accent"
        case .white: return "Crisp White"
        }
    }
}

@MainActor
final class AppSettings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var expandDelay: Double {
        didSet { defaults.set(expandDelay, forKey: Keys.expandDelay) }
    }
    @Published var collapseDelay: Double {
        didSet { defaults.set(collapseDelay, forKey: Keys.collapseDelay) }
    }
    @Published var defaultTabRaw: String {
        didSet { defaults.set(defaultTabRaw, forKey: Keys.defaultTab) }
    }
    @Published var clickOutsideToCollapse: Bool {
        didSet { defaults.set(clickOutsideToCollapse, forKey: Keys.clickOutsideToCollapse) }
    }
    @Published var showAmbientGlow: Bool {
        didSet { defaults.set(showAmbientGlow, forKey: Keys.showAmbientGlow) }
    }
    @Published var showMusicInCollapsed: Bool {
        didSet { defaults.set(showMusicInCollapsed, forKey: Keys.showMusicInCollapsed) }
    }
    @Published var showTimerInCollapsed: Bool {
        didSet { defaults.set(showTimerInCollapsed, forKey: Keys.showTimerInCollapsed) }
    }
    @Published var showCalendarInCollapsed: Bool {
        didSet { defaults.set(showCalendarInCollapsed, forKey: Keys.showCalendarInCollapsed) }
    }
    @Published var sizePresetRaw: String {
        didSet { defaults.set(sizePresetRaw, forKey: Keys.sizePreset) }
    }
    @Published var equalizerColorModeRaw: String {
        didSet { defaults.set(equalizerColorModeRaw, forKey: Keys.equalizerColorMode) }
    }
    @Published var autoShowLockPlayer: Bool {
        didSet { defaults.set(autoShowLockPlayer, forKey: Keys.autoShowLockPlayer) }
    }
    @Published var lockPlayerExpandArtwork: Bool {
        didSet { defaults.set(lockPlayerExpandArtwork, forKey: Keys.lockPlayerExpandArtwork) }
    }
    @Published var launchAtLogin: Bool = false
    @Published var loginItemStatusMessage: String = ""

    private enum Keys {
        static let expandDelay = "expandDelay"
        static let collapseDelay = "collapseDelay"
        static let defaultTab = "defaultTab"
        static let clickOutsideToCollapse = "clickOutsideToCollapse"
        static let showAmbientGlow = "showAmbientGlow"
        static let showMusicInCollapsed = "showMusicInCollapsed"
        static let showTimerInCollapsed = "showTimerInCollapsed"
        static let showCalendarInCollapsed = "showCalendarInCollapsed"
        static let sizePreset = "sizePreset"
        static let equalizerColorMode = "equalizerColorMode"
        static let autoShowLockPlayer = "autoShowLockPlayer"
        static let lockPlayerExpandArtwork = "lockPlayerExpandArtwork"
    }

    init() {
        self.expandDelay = defaults.object(forKey: Keys.expandDelay) as? Double ?? NotchMetrics.expandDelay
        self.collapseDelay = defaults.object(forKey: Keys.collapseDelay) as? Double ?? NotchMetrics.collapseDelay
        self.defaultTabRaw = defaults.string(forKey: Keys.defaultTab) ?? NotchTab.music.rawValue
        self.clickOutsideToCollapse = defaults.object(forKey: Keys.clickOutsideToCollapse) as? Bool ?? true
        self.showAmbientGlow = defaults.object(forKey: Keys.showAmbientGlow) as? Bool ?? true
        self.showMusicInCollapsed = defaults.object(forKey: Keys.showMusicInCollapsed) as? Bool ?? true
        self.showTimerInCollapsed = defaults.object(forKey: Keys.showTimerInCollapsed) as? Bool ?? true
        self.showCalendarInCollapsed = defaults.object(forKey: Keys.showCalendarInCollapsed) as? Bool ?? true
        self.sizePresetRaw = defaults.string(forKey: Keys.sizePreset) ?? NotchSizePreset.balanced.rawValue
        self.equalizerColorModeRaw = defaults.string(forKey: Keys.equalizerColorMode) ?? EqualizerColorMode.artwork.rawValue
        self.autoShowLockPlayer = defaults.object(forKey: Keys.autoShowLockPlayer) as? Bool ?? true
        self.lockPlayerExpandArtwork = defaults.object(forKey: Keys.lockPlayerExpandArtwork) as? Bool ?? false
        refreshLaunchAtLoginStatus()
    }

    var defaultTab: NotchTab {
        get { NotchTab(rawValue: defaultTabRaw) ?? .music }
        set { defaultTabRaw = newValue.rawValue }
    }

    var sizePreset: NotchSizePreset {
        get { NotchSizePreset(rawValue: sizePresetRaw) ?? .balanced }
        set { sizePresetRaw = newValue.rawValue }
    }

    var equalizerColorMode: EqualizerColorMode {
        get { EqualizerColorMode(rawValue: equalizerColorModeRaw) ?? .artwork }
        set { equalizerColorModeRaw = newValue.rawValue }
    }

    func refreshLaunchAtLoginStatus() {
        guard Bundle.main.bundleIdentifier != nil else {
            launchAtLogin = false
            loginItemStatusMessage = "Install PulseNotch.app in /Applications to enable Launch at Login."
            return
        }
        let status = SMAppService.mainApp.status
        launchAtLogin = (status == .enabled)
        if status == .requiresApproval {
            loginItemStatusMessage = "Approve PulseNotch in System Settings → General → Login Items."
        } else {
            loginItemStatusMessage = ""
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard Bundle.main.bundleIdentifier != nil else {
            launchAtLogin = false
            loginItemStatusMessage = "Install PulseNotch.app in /Applications to enable Launch at Login."
            return
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refreshLaunchAtLoginStatus()
        } catch {
            loginItemStatusMessage = "Could not update login item: \(error.localizedDescription)"
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        }
    }

    func resetDefaults() {
        expandDelay = NotchMetrics.expandDelay
        collapseDelay = NotchMetrics.collapseDelay
        defaultTab = .music
        clickOutsideToCollapse = true
        showAmbientGlow = true
        showMusicInCollapsed = true
        showTimerInCollapsed = true
        showCalendarInCollapsed = true
        sizePreset = .balanced
        equalizerColorMode = .artwork
        autoShowLockPlayer = true
        lockPlayerExpandArtwork = false
    }
}
