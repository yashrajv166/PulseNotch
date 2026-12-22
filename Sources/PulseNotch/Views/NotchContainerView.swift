import SwiftUI
import UniformTypeIdentifiers

struct NotchContainerView: View {
    @EnvironmentObject var state: NotchState
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var media: MediaService
    @EnvironmentObject var shelf: FileShelfService
    @EnvironmentObject var clipboard: ClipboardService
    @EnvironmentObject var stats: SystemStatsService
    @EnvironmentObject var timer: TimerService
    @EnvironmentObject var calendar: CalendarService

    @Namespace private var tabNamespace

    private var hasMediaActivity: Bool {
        settings.showMusicInCollapsed && (media.isPlaying || !media.trackTitle.isEmpty)
    }

    private var isMusicPlayingVisible: Bool {
        settings.showMusicInCollapsed && media.isPlaying
    }

    private var isTimerVisible: Bool {
        settings.showTimerInCollapsed && timer.isRunning
    }

    private var visibleCalendarCountdown: String? {
        settings.showCalendarInCollapsed ? calendar.nextEventCountdownShort : nil
    }

    private var hasRightStatus: Bool {
        isTimerVisible || visibleCalendarCountdown != nil
    }

    private var showLeftEar: Bool {
        hasMediaActivity
    }

    private var showRightEar: Bool {
        hasRightStatus || isMusicPlayingVisible
    }

    private var expandedWidth: CGFloat {
        settings.sizePreset.width
    }

    private var expandedHeight: CGFloat {
        settings.sizePreset.height
    }

    private var equalizerColor: Color {
        switch settings.equalizerColorMode {
        case .artwork:
            return media.artworkAccent ?? NotchTab.music.accent
        case .accent:
            return NotchTab.music.accent
        case .white:
            return .white
        }
    }

    private var wingWidth: CGFloat {
        state.geometry.collapsedWingWidth(
            showingLeftEar: showLeftEar,
            showingRightEar: showRightEar
        )
    }

    private var collapsedWidth: CGFloat {
        state.geometry.collapsedWidth(
            showingLeftEar: showLeftEar,
            showingRightEar: showRightEar
        )
    }

    private var islandWidth: CGFloat {
        state.isExpanded ? expandedWidth : collapsedWidth
    }

    private var islandHeight: CGFloat {
        state.isExpanded ? expandedHeight : state.geometry.notchHeight
    }

    private var usesPill: Bool {
        !state.geometry.hasNotch && !state.isExpanded
    }

    private var topEarRadius: CGFloat {
        state.isExpanded ? 16 : (state.geometry.hasNotch ? 9 : 0)
    }

    private var bottomCornerRadius: CGFloat {
        state.isExpanded ? 26 : (state.geometry.hasNotch ? 13 : 15)
    }

    private var activeGlowColor: Color {
        if state.activeTab == .music, let artTint = media.artworkAccent {
            return artTint
        }
        return state.activeTab.accent
    }

    private var currentShape: NotchShape {
        NotchShape(
            topCornerRadius: topEarRadius,
            bottomCornerRadius: bottomCornerRadius,
            usesPillCorners: usesPill
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            ZStack(alignment: .top) {
                // Single pure-black island backdrop with subtle ambient glow
                ZStack(alignment: .top) {
                    Color.black

                    if settings.showAmbientGlow {
                        RadialGradient(
                            colors: [
                                activeGlowColor.opacity(state.contentVisible ? 0.24 : 0),
                                activeGlowColor.opacity(state.contentVisible ? 0.06 : 0),
                                Color.clear
                            ],
                            center: UnitPoint(x: 0.5, y: 0.08),
                            startRadius: 12,
                            endRadius: 310
                        )
                        .allowsHitTesting(false)
                        .animation(.easeInOut(duration: 0.35), value: activeGlowColor)
                    }
                }
                .drawingGroup()

                // Keep both layers mounted for buttery-smooth asymmetric open/close (zero unmount pop)
                collapsedContent
                    .frame(width: collapsedWidth, height: state.geometry.notchHeight)
                    .opacity(state.isExpanded ? 0 : 1)
                    .animation(
                        state.isExpanded
                            ? .easeOut(duration: 0.08)
                            : .easeIn(duration: 0.16).delay(0.14),
                        value: state.isExpanded
                    )
                    .allowsHitTesting(!state.isExpanded)

                expandedContent
                    .frame(
                        width: expandedWidth,
                        height: expandedHeight,
                        alignment: .top
                    )
                    .opacity(state.contentVisible ? 1 : 0)
                    .scaleEffect(state.contentVisible ? 1.0 : 0.955, anchor: .top)
                    .offset(y: state.contentVisible ? 0 : -6)
                    .allowsHitTesting(state.isExpanded)
            }
            .frame(width: islandWidth, height: islandHeight, alignment: .top)
            .clipShape(currentShape)
            .overlay(
                currentShape
                    .stroke(
                        state.isDragTargeted
                            ? NotchTab.shelf.accent.opacity(0.95)
                            : Color.white.opacity(state.isExpanded ? 0.13 : 0),
                        lineWidth: state.isDragTargeted ? 1.75 : 0.75
                    )
                    .allowsHitTesting(false)
            )
            .shadow(
                color: .black.opacity(state.isExpanded ? 0.52 : 0),
                radius: state.isExpanded ? 18 : 0,
                y: state.isExpanded ? 10 : 0
            )
            .padding(.top, state.isExpanded ? 0 : state.geometry.topOffset)
            .contentShape(currentShape)
            .onDrop(of: [UTType.fileURL], isTargeted: Binding(
                get: { state.isDragTargeted },
                set: { state.setDragTargeted($0) }
            )) { providers in
                let handled = shelf.handleDrop(providers: providers)
                state.setDragTargeted(false)
                if handled { state.expand(tab: .shelf) }
                return handled
            }
        }
        .frame(width: NotchMetrics.panelWidth, height: NotchMetrics.panelHeight, alignment: .top)
        .preferredColorScheme(.dark)
    }

    // MARK: - Collapsed notch with symmetric live wings (never hidden behind camera cutout!)

    private var collapsedContent: some View {
        HStack(spacing: 0) {
            // Left wing: album artwork (plus compact equalizer if right wing is busy with timer/meeting)
            HStack(spacing: 5) {
                if hasMediaActivity {
                    MiniArtworkDot(image: media.artwork)
                    if isMusicPlayingVisible && hasRightStatus {
                        EqualizerBars(
                            isPlaying: true,
                            color: equalizerColor,
                            barCount: 3,
                            barHeight: 11
                        )
                        .frame(width: 11, height: 11)
                    }
                }
            }
            .frame(width: wingWidth, alignment: .center)

            // Center cutout strictly aligned to physical hardware camera notch
            Color.clear
                .frame(width: state.geometry.notchWidth + 10)

            // Right wing: live music waveform lines (just like iPhone Dynamic Island!) OR timer / meeting badge
            HStack(spacing: 4) {
                if isTimerVisible {
                    Image(systemName: "timer")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(NotchTab.timer.accent)
                    Text(timer.compactRemaining)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(NotchTab.timer.accent)
                } else if let countdown = visibleCalendarCountdown, !isMusicPlayingVisible {
                    Circle()
                        .fill(countdown == "LIVE" ? Color.red : NotchTab.calendar.accent)
                        .frame(width: 5, height: 5)
                    Text(countdown)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.92))
                } else if isMusicPlayingVisible {
                    EqualizerBars(
                        isPlaying: true,
                        color: equalizerColor,
                        barCount: 4,
                        barHeight: 14
                    )
                    .frame(width: 18, height: 14)
                } else if let countdown = visibleCalendarCountdown {
                    Circle()
                        .fill(countdown == "LIVE" ? Color.red : NotchTab.calendar.accent)
                        .frame(width: 5, height: 5)
                    Text(countdown)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
            .frame(width: wingWidth, alignment: .center)
        }
        .frame(height: state.geometry.notchHeight)
        .contentShape(Rectangle())
        .onTapGesture {
            state.expand()
        }
    }

    // MARK: - Expanded notch-safe layout (zero overlap with camera cutout)

    private var expandedContent: some View {
        VStack(spacing: 0) {
            // 1. Hardware Notch Row — center stays completely empty behind the physical camera notch
            HStack(spacing: 0) {
                // Left wing beside the camera notch
                HStack(spacing: 8) {
                    Circle()
                        .fill(activeGlowColor)
                        .frame(width: 6, height: 6)
                    Text(state.activeTab.title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.88))
                    if media.isPlaying {
                        EqualizerBars(
                            isPlaying: true,
                            color: equalizerColor,
                            barCount: 4,
                            barHeight: 11
                        )
                        .frame(width: 16, height: 11)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 30)
                .frame(maxWidth: .infinity, alignment: .leading)

                // Hardware camera notch clear zone
                Color.clear
                    .frame(width: max(188, state.geometry.notchWidth + 16))

                // Right wing beside the camera notch
                HStack(spacing: 6) {
                    Spacer(minLength: 0)

                    if timer.isRunning && state.activeTab != .timer {
                        Button {
                            state.selectTab(.timer)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "timer")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text(timer.formattedRemaining)
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                            }
                            .foregroundStyle(NotchTab.timer.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(NotchTab.timer.accent.opacity(0.18)))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        state.togglePin()
                    } label: {
                        Image(systemName: state.isPinned ? "pin.fill" : "pin")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(state.isPinned ? NotchTab.stats.accent : .white.opacity(0.62))
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.white.opacity(state.isPinned ? 0.16 : 0.08)))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help(state.isPinned ? "Unpin notch" : "Pin notch open")

                    Button {
                        state.collapse(force: true)
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(.white.opacity(0.65))
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Collapse (Esc)")
                }
                .padding(.trailing, 30)
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(height: max(36, state.geometry.notchHeight + 2))

            // 2. Full-width Tab Strip BELOW the hardware notch (every tab visible & easily clickable!)
            HStack(spacing: 4) {
                ForEach(NotchTab.allCases) { tab in
                    let isActive = state.activeTab == tab
                    Button {
                        state.selectTab(tab)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.symbol)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(isActive ? tab.accent : .white.opacity(0.58))
                            Text(tab.title)
                                .font(.system(size: 11.5, weight: isActive ? .semibold : .medium))
                                .foregroundStyle(isActive ? .white : .white.opacity(0.62))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background {
                            if isActive {
                                Capsule()
                                    .fill(Color.white.opacity(0.14))
                                    .overlay(
                                        Capsule()
                                            .stroke(tab.accent.opacity(0.32), lineWidth: 0.75)
                                    )
                                    .matchedGeometryEffect(id: "activeTabPill", in: tabNamespace)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.055))
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                    )
            )
            .padding(.horizontal, 30)
            .padding(.top, 4)

            // 3. Active Module Area
            Group {
                switch state.activeTab {
                case .music:
                    MusicView()
                case .shelf:
                    ShelfView()
                case .clipboard:
                    ClipboardView()
                case .stats:
                    StatsView()
                case .timer:
                    TimerView()
                case .calendar:
                    CalendarView()
                }
            }
            .id(state.activeTab)
            .transition(.opacity.combined(with: .scale(scale: 0.985)))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 32)
            .padding(.top, 12)
            .padding(.bottom, 18)
        }
    }
}

private struct MiniArtworkDot: View {
    let image: NSImage?

    var body: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 19, height: 19)
                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(NotchTab.music.accent.opacity(0.30))
                Image(systemName: "music.note")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(NotchTab.music.accent)
            }
            .frame(width: 19, height: 19)
        }
    }
}

struct EqualizerBars: View {
    let isPlaying: Bool
    let color: Color
    var barCount: Int = 4
    var barHeight: CGFloat = 13

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.06, paused: !isPlaying)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2) {
                ForEach(0..<barCount, id: \.self) { index in
                    let speed = 5.4 + Double(index % 3) * 1.65
                    let offset = Double(index) * 1.7
                    let wave = sin(time * speed + offset)
                    let factor = isPlaying ? (0.28 + 0.72 * (wave * 0.5 + 0.5)) : 0.24
                    Capsule()
                        .fill(color)
                        .frame(width: 2.5, height: max(3, CGFloat(factor) * barHeight))
                }
            }
        }
    }
}
