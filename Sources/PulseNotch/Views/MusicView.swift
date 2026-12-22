import SwiftUI

private final class MusicScrubState: ObservableObject {
    @Published var isScrubbing: Bool = false
    @Published var isHoveringBar: Bool = false
    @Published var scrubValue: Double = 0
}

struct MusicView: View {
    @EnvironmentObject var media: MediaService
    @StateObject private var scrub = MusicScrubState()

    private var accent: Color {
        media.artworkAccent ?? NotchTab.music.accent
    }

    var body: some View {
        if media.source == .none && media.trackTitle.isEmpty {
            emptyState
        } else {
            playerContent
        }
    }

    private var emptyState: some View {
        HStack(spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.22), Color.white.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.10), lineWidth: 0.75)
                    )
                Image(systemName: "waveform")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .frame(width: 102, height: 102)

            VStack(alignment: .leading, spacing: 6) {
                Text("Nothing playing right now")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Start a track in Spotify or Apple Music and live album artwork, ambient glow, and controls will appear right here.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(.horizontal, 6)
    }

    private var playerContent: some View {
        HStack(spacing: 20) {
            // Album artwork with ambient glow
            ZStack {
                if let artwork = media.artwork {
                    Image(nsImage: artwork)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    LinearGradient(
                        colors: [accent.opacity(0.75), Color.purple.opacity(0.50)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "music.note")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
            .frame(width: 112, height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 0.85)
            )
            .shadow(color: accent.opacity(media.isPlaying ? 0.42 : 0.14), radius: 18, y: 6)
            .scaleEffect(media.isPlaying ? 1.0 : 0.94)
            .animation(.spring(response: 0.36, dampingFraction: 0.72), value: media.isPlaying)

            // Info, scrubber, transport controls
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(media.trackTitle.isEmpty ? "Unknown Track" : media.trackTitle)
                            .font(.system(size: 16.5, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text([media.artist, media.album].filter { !$0.isEmpty }.joined(separator: "  ·  "))
                            .font(.system(size: 12.5))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(media.source.rawValue)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(accent.opacity(0.16)))
                }

                // Interactive scrubber
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        let displayProgress = scrub.isScrubbing ? scrub.scrubValue : media.progress
                        let barHeight: CGFloat = (scrub.isHoveringBar || scrub.isScrubbing) ? 6 : 4.5
                        let thumbX = max(0, min(geo.size.width, geo.size.width * displayProgress))

                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.16))
                                .frame(height: barHeight)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [accent, .white.opacity(0.95)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: thumbX, height: barHeight)

                            if scrub.isHoveringBar || scrub.isScrubbing {
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: 11, height: 11)
                                    .shadow(color: .black.opacity(0.45), radius: 3, y: 1)
                                    .offset(x: thumbX - 5.5)
                            }
                        }
                        .frame(height: 14)
                        .contentShape(Rectangle())
                        .animation(.easeOut(duration: 0.14), value: barHeight)
                        .onHover { scrub.isHoveringBar = $0 }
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
                    .frame(height: 14)

                    HStack {
                        Text(formatTime(scrub.isScrubbing ? scrub.scrubValue * media.duration : media.position))
                        Spacer()
                        Text("-\(formatTime(max(0, media.duration - (scrub.isScrubbing ? scrub.scrubValue * media.duration : media.position))))")
                    }
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.48))
                }

                // Transport controls
                HStack(spacing: 28) {
                    Spacer()
                    Button { media.previousTrack() } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.86))
                            .frame(width: 34, height: 34)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Button { media.playPause() } label: {
                        Image(systemName: media.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(Color.white))
                            .shadow(color: .white.opacity(0.18), radius: 8)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Button { media.nextTrack() } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.86))
                            .frame(width: 34, height: 34)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
