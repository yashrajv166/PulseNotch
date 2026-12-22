import AppKit
import SwiftUI

private enum SettingsSection: String, CaseIterable, Identifiable {
    case general = "General"
    case appearance = "Appearance"
    case lockScreen = "Lock & Shortcuts"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .appearance: return "sparkles"
        case .lockScreen: return "lock.display"
        }
    }
}

private final class SettingsNavState: ObservableObject {
    @Published var selectedSection: SettingsSection = .general
}

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var state: NotchState
    @EnvironmentObject var lockController: LockScreenController
    @StateObject private var nav = SettingsNavState()

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $nav.selectedSection) { section in
                Label(section.title, systemImage: section.symbol)
                    .tag(section)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 165, ideal: 175, max: 200)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch nav.selectedSection {
                    case .general:
                        generalSection
                    case .appearance:
                        appearanceSection
                    case .lockScreen:
                        lockScreenSection
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 610, height: 430)
        .preferredColorScheme(.dark)
        .onAppear {
            settings.refreshLaunchAtLoginStatus()
        }
    }

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsHeader(
                title: "General",
                subtitle: "Startup, hover timing, and interaction behavior."
            )

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Launch PulseNotch at Login", isOn: Binding(
                        get: { settings.launchAtLogin },
                        set: { settings.setLaunchAtLogin($0) }
                    ))
                    if !settings.loginItemStatusMessage.isEmpty {
                        Text(settings.loginItemStatusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    HStack {
                        Text("Default Tab")
                        Spacer()
                        Picker("", selection: $settings.defaultTabRaw) {
                            ForEach(NotchTab.allCases) { tab in
                                Label(tab.title, systemImage: tab.symbol).tag(tab.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 150)
                    }

                    Divider()

                    Toggle("Click outside to collapse", isOn: $settings.clickOutsideToCollapse)
                    Toggle("Pin notch open", isOn: Binding(
                        get: { state.isPinned },
                        set: { newValue in
                            if state.isPinned != newValue { state.togglePin() }
                        }
                    ))
                }
                .padding(8)
            }

            GroupBox("Hover Timing") {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Expand delay")
                            Spacer()
                            Text(String(format: "%.2fs", settings.expandDelay))
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $settings.expandDelay, in: 0.0...0.30, step: 0.01)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Collapse grace delay")
                            Spacer()
                            Text(String(format: "%.2fs", settings.collapseDelay))
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $settings.collapseDelay, in: 0.08...0.60, step: 0.02)
                    }
                }
                .padding(8)
            }

            if NSScreen.screens.count > 1 {
                GroupBox("Display") {
                    HStack {
                        Text("Active monitor")
                        Spacer()
                        Picker("", selection: Binding(
                            get: { state.selectedDisplayID ?? 0 },
                            set: { newID in
                                if let screen = NSScreen.screens.first(where: { $0.displayID == newID }) {
                                    state.selectScreen(screen)
                                }
                            }
                        )) {
                            ForEach(NSScreen.screens, id: \.self) { screen in
                                Text(screen.localizedName + (screen.safeAreaInsets.top > 0 ? " (Notch)" : ""))
                                    .tag(screen.displayID ?? 0)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 220)
                    }
                    .padding(8)
                }
            }

            HStack {
                Button("Reset to Defaults") {
                    settings.resetDefaults()
                }
                Spacer()
                Button("Quit PulseNotch") {
                    NSApp.terminate(nil)
                }
                .foregroundStyle(.red)
            }
            .padding(.top, 2)
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsHeader(
                title: "Appearance",
                subtitle: "Customize the Dynamic Island look, glow, and collapsed wings."
            )

            GroupBox("Expanded Island") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Island size")
                        Spacer()
                        Picker("", selection: $settings.sizePresetRaw) {
                            ForEach(NotchSizePreset.allCases) { preset in
                                Text(preset.title).tag(preset.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 230)
                    }

                    Divider()

                    Toggle("Ambient album-art glow", isOn: $settings.showAmbientGlow)

                    Divider()

                    HStack {
                        Text("Equalizer bar color")
                        Spacer()
                        Picker("", selection: $settings.equalizerColorModeRaw) {
                            ForEach(EqualizerColorMode.allCases) { mode in
                                Text(mode.title).tag(mode.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 160)
                    }
                }
                .padding(8)
            }

            GroupBox("Collapsed Notch Wings") {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Show album artwork & live music lines", isOn: $settings.showMusicInCollapsed)
                    Toggle("Show running timer countdown", isOn: $settings.showTimerInCollapsed)
                    Toggle("Show upcoming meeting badge (within 30m)", isOn: $settings.showCalendarInCollapsed)
                }
                .padding(8)
            }

            HStack {
                Spacer()
                Button("Preview Expanded Notch") {
                    state.expand(tab: settings.defaultTab)
                }
            }
        }
    }

    private var lockScreenSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingsHeader(
                title: "Lock Screen & Shortcuts",
                subtitle: "Configure the iPhone-style StandBy / Lock Screen music player and hotkeys."
            )

            GroupBox("Lock Style Music Player") {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Auto-show on screensaver / lock when music is playing", isOn: $settings.autoShowLockPlayer)
                    Toggle("Start with expanded poster artwork", isOn: $settings.lockPlayerExpandArtwork)

                    Text("macOS protects the password-entry Lock Screen shield with private system APIs. PulseNotch uses public APIs, so this overlay appears over screensavers, wherever macOS allows on lock transitions, and anytime on demand.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        Button("Preview Lock Style Player") {
                            lockController.show()
                        }
                        .buttonStyle(.borderedProminent)
                        Spacer()
                    }
                }
                .padding(8)
            }

            GroupBox("Keyboard Shortcuts") {
                VStack(spacing: 8) {
                    shortcutRow("Switch tabs (when notch is open)", keys: "1 – 6")
                    shortcutRow("Collapse notch / dismiss Lock Player", keys: "Esc")
                    shortcutRow("Play / Pause (in Lock Player)", keys: "Space")
                    shortcutRow("Open Settings", keys: "⌘ ,")
                }
                .padding(8)
            }

            GroupBox("About") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("PulseNotch")
                            .font(.headline)
                        Text("Pure-black Dynamic Island for macOS · v1.1.0")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Open GitHub") {
                        if let url = URL(string: "https://github.com/yashrajv166/PulseNotch") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }
                .padding(8)
            }
        }
    }

    private func settingsHeader(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 20, weight: .bold))
            Text(subtitle)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
        }
    }

    private func shortcutRow(_ label: String, keys: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5))
            Spacer()
            Text(keys)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.white.opacity(0.10)))
        }
    }
}

private extension SettingsSection {
    var title: String { rawValue }
}
