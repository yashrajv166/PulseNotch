import SwiftUI

private final class LockPlayerUIState: ObservableObject {
    @Published var isHeroArtworkExpanded: Bool = false
    @Published var isScrubbing: Bool = false
    @Published var scrubValue: Double = 0
    var didApplyInitialState: Bool = false
}

struct LockScreenPlayerView: View {
    @EnvironmentObject var media: MediaService
    @StateObject private var ui = LockPlayerUIState()
    let initialExpandedArtwork: Bool
    let onDismiss: () -> Void

    init(initialExpandedArtwork: Bool = false, onDismiss: @escaping () -> Void) {
        self.initialExpandedArtwork = initialExpandedArtwork
        self.onDismiss = onDismiss
    }

    private var accent: Color {
        media.artworkAccent ?? NotchTab.music.accent
    }

    private var hasTrack: Bool {
        media.source != .none && !media.trackTitle.isEmpty
    }

    var body: some View {
        ZStack {
            // Deep atmospheric iPhone Lock Screen background driven by album art tint
            Color(red: 0.03, green: 0.03, blue: 0.05)

            if let artwork = media.artwork {
                Image(nsImage: artwork)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .blur(radius: 90)
                    .scaleEffect(1.35)
                    .opacity(0.42)
                    .animation(.easeInOut(duration: 0.6), value: media.trackTitle)
            }

            RadialGradient(
                colors: [
                    accent.opacity(0.32),
                    accent.opacity(0.08),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.48),
                startRadius: 40,
                endRadius: 560
            )
            .animation(.easeInOut(duration: 0.6), value: accent)

            // Subtle dark vignette for crisp white typography
            LinearGradient(
                colors: [Color.black.opacity(0.35), Color.black.opacity(0.18), Color.black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )

            // Top-right close button
            VStack {
                HStack {
                    Spacer()
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.white.opacity(0.12)))
                            .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 0.75))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 46)
                    .padding(.trailing, 34)
                }
                Spacer()
            }

            // Main iPhone-style Lock Screen stack
            VStack(spacing: ui.isHeroArtworkExpanded ? 26 : 36) {
                // Big live clock & date
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(spacing: 4) {
                        Text(formatDate(context.date))
                            .font(.system(size: ui.isHeroArtworkExpanded ? 17 : 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.84))
                        Text(formatClock(context.date))
                            .font(.system(size: ui.isHeroArtworkExpanded ? 64 : 96, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.28), radius: 18, y: 6)
                    }
                }
                .animation(.spring(response: 0.42, dampingFraction: 0.82), value: ui.isHeroArtworkExpanded)

                // Hero expanded album art (tap artwork to toggle just like iPhone Lock Screen!)
                if ui.isHeroArtworkExpanded && hasTrack {
                    artworkView(size: 272, radius: 26)
                        .shadow(color: .black.opacity(0.55), radius: 34, y: 16)
                        .scaleEffect(media.isPlaying ? 1.0 : 0.92)
                        .animation(.spring(response: 0.42, dampingFraction: 0.76), value: media.isPlaying)
                        .onTapGesture {
                            withAnimation(.spring(response: 0.40, dampingFraction: 0.82)) {
                                ui.isHeroArtworkExpanded = false
                            }
                        }
                        .transition(.scale(scale: 0.78).combined(with: .opacity))
                }

                // Frosted iPhone Lock Screen Now Playing pill card
                if hasTrack {
                    lockMediaCard
                        .frame(maxWidth: 440)
                } else {
                    noMusicPill
                }

                Text("Press Esc or click outside to close")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.top, 6)
            }
            .padding(.horizontal, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .contentShape(Rectangle())
        .onTapGesture {
            onDismiss()
        }
        .onAppear {
            if !ui.didApplyInitialState {
                ui.didApplyInitialState = true
                ui.isHeroArtworkExpanded = initialExpandedArtwork
            }
        }
    }

    private var lockMediaCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                if !ui.isHeroArtworkExpanded {
                    artworkView(size: 56, radius: 12)
                        .shadow(color: accent.opacity(0.35), radius: 12, y: 4)
                        .onTapGesture {
                            withAnimation(.spring(response: 0.40, dampingFraction: 0.82)) {
                                ui.isHeroArtworkExpanded = true
                            }
                        }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(media.trackTitle)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text([media.artist, media.album].filter { !$0.isEmpty }.joined(separator: " — "))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                }

                Spacer()

                EqualizerBars(isPlaying: media.isPlaying, color: .white.opacity(0.92), barCount: 4, barHeight: 16)
                    .frame(width: 20, height: 18)
            }

            // Progress bar
            VStack(spacing: 6) {
                GeometryReader { geo in
                    let ratio = ui.isScrubbing ? ui.scrubValue : media.progress
                    let thumbX = max(0, min(geo.size.width, geo.size.width * ratio))
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.22))
                            .frame(height: 6)
                        Capsule()
                            .fill(Color.white.opacity(0.92))
                            .frame(width: thumbX, height: 6)
                    }
                    .frame(height: 12)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                ui.isScrubbing = true
                                ui.scrubValue = min(1, max(0, value.location.x / max(1, geo.size.width)))
                            }
                            .onEnded { value in
                                let target = min(1, max(0, value.location.x / max(1, geo.size.width)))
                                ui.isScrubbing = false
                                media.seek(to: target * media.duration)
                            }
                    )
                }
                .frame(height: 12)

                HStack {
                    Text(formatTime(ui.isScrubbing ? ui.scrubValue * media.duration : media.position))
                    Spacer()
                    Text(media.source.rawValue)
                        .foregroundStyle(.white.opacity(0.5))
                    Spacer()
                    Text("-\(formatTime(max(0, media.duration - (ui.isScrubbing ? ui.scrubValue * media.duration : media.position))))")
                }
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.62))
            }

            // Tactile transport buttons
            HStack(spacing: 42) {
                Button { media.previousTrack() } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)

                Button { media.playPause() } label: {
                    Image(systemName: media.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 56)
                        .background(Circle().fill(Color.white.opacity(0.16)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)

                Button { media.nextTrack() } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Color.black.opacity(0.32))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.20), lineWidth: 0.9)
                )
        )
        .shadow(color: .black.opacity(0.38), radius: 28, y: 12)
        // Prevent taps inside the card from dismissing the overlay
        .onTapGesture {}
    }

    private var noMusicPill: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white.opacity(0.65))
            Text("Play Spotify or Apple Music to show live artwork & controls")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color.black.opacity(0.28)))
                .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.85))
        )
        .onTapGesture {}
    }

    @ViewBuilder
    private func artworkView(size: CGFloat, radius: CGFloat) -> some View {
        ZStack {
            if let artwork = media.artwork {
                Image(nsImage: artwork)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(
                    colors: [accent.opacity(0.85), Color.purple.opacity(0.55)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.34, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 0.9)
        )
    }

    private func formatClock(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        return fmt.string(from: date)
    }

    private func formatDate(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "EEEE, d MMMM"
        return fmt.string(from: date)
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
