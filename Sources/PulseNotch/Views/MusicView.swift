import SwiftUI

private final class MusicScrubState: ObservableObject {
    @Published var isScrubbing: Bool = false
    @Published var scrubValue: Double = 0
}

struct MusicView: View {
    @EnvironmentObject var media: MediaService
    @StateObject private var scrub = MusicScrubState()

    var body: some View {
        if media.source == .none && media.trackTitle.isEmpty {
            emptyState
        } else {
            playerContent
        }
    }

    private var emptyState: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.06))
                Image(systemName: "waveform")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(.white.opacity(0.35))
            }
            .frame(width: 78, height: 78)

            VStack(alignment: .leading, spacing: 5) {
                Text("Nothing playing right now")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Play something in Spotify or Apple Music and controls will appear right here.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)
            }
            Spacer()
        }
    }

    private var playerContent: some View {
        HStack(spacing: 16) {
            // Album artwork
            ZStack {
                if let artwork = media.artwork {
                    Image(nsImage: artwork)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    LinearGradient(
                        colors: [NotchTab.music.accent.opacity(0.65), Color.purple.opacity(0.45)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "music.note")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .frame(width: 96, height: 96)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 0.75)
            )
            .shadow(color: NotchTab.music.accent.opacity(media.isPlaying ? 0.25 : 0), radius: 12, y: 4)

            // Track info + controls + scrubber
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(media.trackTitle.isEmpty ? "Unknown Track" : media.trackTitle)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text([media.artist, media.album].filter { !$0.isEmpty }.joined(separator: " — "))
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.62))
                            .lineLimit(1)
                    }
                    Spacer()
                    EqualizerBars(isPlaying: media.isPlaying, color: NotchTab.music.accent)
                        .frame(width: 14, height: 12)
                        .padding(.top, 3)
                }

                // Scrubber bar
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        let displayProgress = scrub.isScrubbing ? scrub.scrubValue : media.progress
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.14))
                                .frame(height: 5)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [NotchTab.music.accent, .white.opacity(0.9)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(0, geo.size.width * displayProgress), height: 5)
                        }
                        .frame(height: 12)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    scrub.isScrubbing = true
                                    scrub.scrubValue = min(1, max(0, value.location.x / max(1, geo.size.width)))
                                }
                                .onEnded { value in
                                    let ratio = min(1, max(0, value.location.x / max(1, geo.size.width)))
                                    scrub.isScrubbing = false
                                    media.seek(to: ratio * media.duration)
                                }
                        )
                    }
                    .frame(height: 12)

                    HStack {
                        Text(formatTime(scrub.isScrubbing ? scrub.scrubValue * media.duration : media.position))
                        Spacer()
                        Text(media.source.rawValue)
                            .foregroundStyle(.white.opacity(0.4))
                        Spacer()
                        Text(formatTime(media.duration))
                    }
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.5))
                }

                // Transport buttons
                HStack(spacing: 22) {
                    Spacer()
                    Button { media.previousTrack() } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)

                    Button { media.playPause() } label: {
                        Image(systemName: media.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(Color.white))
                    }
                    .buttonStyle(.plain)

                    Button { media.nextTrack() } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
