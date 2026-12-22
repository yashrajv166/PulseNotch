import SwiftUI
import UniformTypeIdentifiers

struct NotchContainerView: View {
    @EnvironmentObject var state: NotchState
    @EnvironmentObject var media: MediaService
    @EnvironmentObject var shelf: FileShelfService
    @EnvironmentObject var clipboard: ClipboardService
    @EnvironmentObject var stats: SystemStatsService
    @EnvironmentObject var timer: TimerService
    @EnvironmentObject var calendar: CalendarService

    @Namespace private var tabNamespace

    private var showLeftEar: Bool {
        media.isPlaying || !media.trackTitle.isEmpty
    }

    private var showRightEar: Bool {
        timer.isRunning || calendar.nextEventCountdownShort != nil
    }

    private var collapsedWidth: CGFloat {
        state.geometry.collapsedWidth(
            showingLeftEar: showLeftEar,
            showingRightEar: showRightEar
        )
    }

    private var islandWidth: CGFloat {
        state.isExpanded ? NotchMetrics.expandedWidth : collapsedWidth
    }

    private var islandHeight: CGFloat {
        state.isExpanded ? NotchMetrics.expandedHeight : state.geometry.notchHeight
    }

    private var usesPill: Bool {
        !state.geometry.hasNotch && !state.isExpanded
    }

    private var topEarRadius: CGFloat {
        state.isExpanded ? 14 : (state.geometry.hasNotch ? 8 : 0)
    }

    private var bottomCornerRadius: CGFloat {
        state.isExpanded ? 24 : (state.geometry.hasNotch ? 12 : 15)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            islandBody
                .frame(width: islandWidth, height: islandHeight, alignment: .top)
                .background(
                    NotchShape(
                        topCornerRadius: topEarRadius,
                        bottomCornerRadius: bottomCornerRadius,
                        usesPillCorners: usesPill
                    )
                    .fill(Color.black)
                    .shadow(
                        color: .black.opacity(state.isExpanded ? 0.52 : 0),
                        radius: state.isExpanded ? 22 : 0,
                        y: state.isExpanded ? 10 : 0
                    )
                )
                .overlay(
                    NotchShape(
                        topCornerRadius: topEarRadius,
                        bottomCornerRadius: bottomCornerRadius,
                        usesPillCorners: usesPill
                    )
                    .stroke(
                        state.isDragTargeted
                            ? NotchTab.shelf.accent.opacity(0.9)
                            : Color.white.opacity(state.isExpanded ? 0.11 : 0),
                        lineWidth: state.isDragTargeted ? 1.5 : 0.75
                    )
                )
                .clipShape(
                    NotchShape(
                        topCornerRadius: topEarRadius,
                        bottomCornerRadius: bottomCornerRadius,
                        usesPillCorners: usesPill
                    )
                )
                .padding(.top, state.isExpanded ? 0 : state.geometry.topOffset)
                .contentShape(Rectangle())
                .onHover { hovering in
                    if hovering {
                        state.scheduleExpand()
                    } else {
                        state.scheduleCollapse()
                    }
                }
                .onTapGesture {
                    if !state.isExpanded {
                        state.expand()
                    }
                }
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

    @ViewBuilder
    private var islandBody: some View {
        if state.isExpanded {
            expandedContent
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
        } else {
            collapsedContent
                .transition(.opacity)
        }
    }

    private var collapsedContent: some View {
        HStack(spacing: 0) {
            // Left ear
            HStack(spacing: 5) {
                if showLeftEar {
                    MiniArtworkDot(image: media.artwork)
                    if media.isPlaying {
                        EqualizerBars(isPlaying: true, color: NotchTab.music.accent)
                            .frame(width: 12, height: 11)
                    }
                }
            }
            .frame(width: showLeftEar ? NotchMetrics.earHorizontalPadding : 14, alignment: .leading)
            .padding(.leading, showLeftEar ? 14 : 0)

            // Hardware notch spacer
            Spacer(minLength: state.geometry.notchWidth - 28)

            // Right ear
            HStack(spacing: 4) {
                if timer.isRunning {
                    Image(systemName: "timer")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(NotchTab.timer.accent)
                    Text(timer.compactRemaining)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(NotchTab.timer.accent)
                } else if let countdown = calendar.nextEventCountdownShort {
                    Circle()
                        .fill(countdown == "LIVE" ? Color.red : NotchTab.calendar.accent)
                        .frame(width: 5, height: 5)
                    Text(countdown)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .frame(width: showRightEar ? NotchMetrics.earHorizontalPadding : 14, alignment: .trailing)
            .padding(.trailing, showRightEar ? 14 : 0)
        }
        .frame(height: state.geometry.notchHeight)
    }

    private var expandedContent: some View {
        VStack(spacing: 8) {
            // Top chrome bar with tabs + pin/close controls
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    ForEach(NotchTab.allCases) { tab in
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                state.activeTab = tab
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: tab.symbol)
                                    .font(.system(size: 11, weight: .semibold))
                                if state.activeTab == tab {
                                    Text(tab.title)
                                        .font(.system(size: 11, weight: .semibold))
                                }
                            }
                            .foregroundStyle(state.activeTab == tab ? .white : .white.opacity(0.55))
                            .padding(.horizontal, state.activeTab == tab ? 10 : 8)
                            .padding(.vertical, 5)
                            .background {
                                if state.activeTab == tab {
                                    Capsule()
                                        .fill(Color.white.opacity(0.14))
                                        .matchedGeometryEffect(id: "activeTab", in: tabNamespace)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .help(tab.title)
                    }
                }

                Spacer()

                if timer.isRunning && state.activeTab != .timer {
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            state.activeTab = .timer
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "timer")
                                .font(.system(size: 10, weight: .semibold))
                            Text(timer.formattedRemaining)
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        }
                        .foregroundStyle(NotchTab.timer.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(NotchTab.timer.accent.opacity(0.16)))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    state.togglePin()
                } label: {
                    Image(systemName: state.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(state.isPinned ? NotchTab.stats.accent : .white.opacity(0.55))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.white.opacity(state.isPinned ? 0.14 : 0.06)))
                }
                .buttonStyle(.plain)
                .help(state.isPinned ? "Unpin notch" : "Pin notch open")

                Button {
                    state.collapse(force: true)
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.white.opacity(0.06)))
                }
                .buttonStyle(.plain)
                .help("Collapse (Esc)")
            }
            .padding(.horizontal, 26)
            .padding(.top, max(12, state.geometry.hasNotch ? 10 : 12))

            // Active tab panel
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
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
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
                .frame(width: 18, height: 18)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(NotchTab.music.accent.opacity(0.28))
                Image(systemName: "music.note")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(NotchTab.music.accent)
            }
            .frame(width: 18, height: 18)
        }
    }
}

struct EqualizerBars: View {
    let isPlaying: Bool
    let color: Color

    @State private var animate = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                let heights: [CGFloat] = animate
                    ? [0.95, 0.45, 0.80]
                    : [0.35, 0.90, 0.40]
                RoundedRectangle(cornerRadius: 1)
                    .fill(color)
                    .frame(width: 2.5, height: max(3, (isPlaying ? heights[index] : 0.25) * 11))
                    .animation(
                        isPlaying
                            ? .easeInOut(duration: 0.42 + Double(index) * 0.12).repeatForever(autoreverses: true)
                            : .easeOut(duration: 0.2),
                        value: animate
                    )
            }
        }
        .onAppear { animate = isPlaying }
        .onChange(of: isPlaying) { _, playing in animate = playing }
    }
}
