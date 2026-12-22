import AppKit
import Combine
import Foundation
import SwiftUI

enum MediaSource: String {
    case spotify = "Spotify"
    case appleMusic = "Apple Music"
    case none = "Not Playing"

    var bundleID: String {
        switch self {
        case .spotify: return "com.spotify.client"
        case .appleMusic: return "com.apple.Music"
        case .none: return ""
        }
    }
}

struct MediaSnapshot {
    var source: MediaSource = .none
    var title: String = ""
    var artist: String = ""
    var album: String = ""
    var isPlaying: Bool = false
    var position: TimeInterval = 0
    var duration: TimeInterval = 0
    var artworkURL: String = ""
}

/// Controls Spotify and Apple Music using public Apple Events (zero private frameworks).
/// Never launches a player that isn't already running.
@MainActor
final class MediaService: ObservableObject {
    @Published var source: MediaSource = .none
    @Published var trackTitle: String = ""
    @Published var artist: String = ""
    @Published var album: String = ""
    @Published var isPlaying: Bool = false
    @Published var position: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var artwork: NSImage?
    @Published var artworkAccent: Color?

    private var timer: Timer?
    private var lastArtworkKey: String = ""
    private var isPolling: Bool = false
    private let scriptQueue = DispatchQueue(label: "com.local.PulseNotch.media", qos: .utility)

    init() {
        startPolling()
    }

    deinit {
        timer?.invalidate()
    }

    func startPolling() {
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.poll()
            }
        }
    }

    func playPause() {
        guard source != .none else { return }
        isPlaying.toggle()
        let script = source == .spotify
            ? "tell application \"Spotify\" to playpause"
            : "tell application \"Music\" to playpause"
        runCommand(script)
    }

    func nextTrack() {
        guard source != .none else { return }
        let script = source == .spotify
            ? "tell application \"Spotify\" to next track"
            : "tell application \"Music\" to next track"
        runCommand(script)
    }

    func previousTrack() {
        guard source != .none else { return }
        let script = source == .spotify
            ? "tell application \"Spotify\" to previous track"
            : "tell application \"Music\" to previous track"
        runCommand(script)
    }

    func seek(to newPosition: TimeInterval) {
        guard source != .none, duration > 0 else { return }
        let clamped = max(0, min(duration, newPosition))
        position = clamped
        let formatted = String(format: "%.2f", clamped)
        let script = source == .spotify
            ? "tell application \"Spotify\" to set player position to \(formatted)"
            : "tell application \"Music\" to set player position to \(formatted)"
        runCommand(script)
    }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, position / duration))
    }

    private func runCommand(_ sourceScript: String) {
        scriptQueue.async { [weak self] in
            var error: NSDictionary?
            NSAppleScript(source: sourceScript)?.executeAndReturnError(&error)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                Task { @MainActor [weak self] in
                    self?.poll()
                }
            }
        }
    }

    private func poll() {
        guard !isPolling else { return }
        isPolling = true

        let spotifyRunning = !NSRunningApplication.runningApplications(
            withBundleIdentifier: MediaSource.spotify.bundleID
        ).isEmpty
        let musicRunning = !NSRunningApplication.runningApplications(
            withBundleIdentifier: MediaSource.appleMusic.bundleID
        ).isEmpty

        guard spotifyRunning || musicRunning else {
            applySnapshot(MediaSnapshot())
            isPolling = false
            return
        }

        scriptQueue.async { [weak self] in
            var best = MediaSnapshot()

            if spotifyRunning, let snap = Self.fetchSpotifySnapshot() {
                best = snap
            }
            if !best.isPlaying, musicRunning, let musicSnap = Self.fetchMusicSnapshot() {
                if musicSnap.isPlaying || best.source == .none {
                    best = musicSnap
                }
            }

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.applySnapshot(best)
                self.isPolling = false
            }
        }
    }

    private func applySnapshot(_ snap: MediaSnapshot) {
        source = snap.source
        trackTitle = snap.title
        artist = snap.artist
        album = snap.album
        isPlaying = snap.isPlaying
        position = snap.position
        duration = snap.duration

        let artKey = "\(snap.source.rawValue)|\(snap.title)|\(snap.artist)|\(snap.artworkURL)"
        if artKey != lastArtworkKey {
            lastArtworkKey = artKey
            if snap.source == .none || snap.title.isEmpty {
                artwork = nil
                artworkAccent = nil
            } else if snap.source == .spotify, let url = URL(string: snap.artworkURL), !snap.artworkURL.isEmpty {
                fetchRemoteArtwork(from: url, expectedKey: artKey)
            } else if snap.source == .appleMusic {
                fetchAppleMusicArtwork(expectedKey: artKey)
            } else {
                artwork = nil
                artworkAccent = nil
            }
        }
    }

    private func fetchRemoteArtwork(from url: URL, expectedKey: String) {
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data, let image = NSImage(data: data) else { return }
            let tint = Self.extractAccentColor(from: image)
            Task { @MainActor [weak self] in
                guard let self, self.lastArtworkKey == expectedKey else { return }
                self.artwork = image
                self.artworkAccent = tint
            }
        }.resume()
    }

    private func fetchAppleMusicArtwork(expectedKey: String) {
        scriptQueue.async { [weak self] in
            let script = """
            tell application "Music"
                if exists artwork 1 of current track then
                    return raw data of artwork 1 of current track
                end if
            end tell
            """
            var error: NSDictionary?
            guard let descriptor = NSAppleScript(source: script)?.executeAndReturnError(&error) else {
                return
            }
            let data = descriptor.data
            guard !data.isEmpty, let image = NSImage(data: data) else { return }
            let tint = Self.extractAccentColor(from: image)
            Task { @MainActor [weak self] in
                guard let self, self.lastArtworkKey == expectedKey else { return }
                self.artwork = image
                self.artworkAccent = tint
            }
        }
    }

    /// Fast 8x8 downsampled average color extraction for the Dynamic Island ambient glow.
    private nonisolated static func extractAccentColor(from image: NSImage) -> Color? {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 8,
                pixelsHigh: 8,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
              ) else {
            return nil
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        bitmap.draw(in: NSRect(x: 0, y: 0, width: 8, height: 8))
        NSGraphicsContext.restoreGraphicsState()

        var rTotal: Double = 0
        var gTotal: Double = 0
        var bTotal: Double = 0
        var count: Double = 0

        for y in 0..<8 {
            for x in 0..<8 {
                if let c = rep.colorAt(x: x, y: y) {
                    let r = Double(c.redComponent)
                    let g = Double(c.greenComponent)
                    let b = Double(c.blueComponent)
                    let maxC = max(r, g, b)
                    let minC = min(r, g, b)
                    // Favor vibrant pixels over near-black / near-white backgrounds
                    let sat = maxC > 0 ? (maxC - minC) / maxC : 0
                    let weight = 0.25 + sat * 1.5
                    rTotal += r * weight
                    gTotal += g * weight
                    bTotal += b * weight
                    count += weight
                }
            }
        }

        guard count > 0 else { return nil }
        let avgR = rTotal / count
        let avgG = gTotal / count
        let avgB = bTotal / count
        // Boost slightly so dark artwork still produces a tasteful glow
        let boost = max(0.55, max(avgR, avgG, avgB))
        let scale = boost > 0 ? min(1.35, 0.85 / boost) : 1.0
        return Color(
            red: min(1.0, avgR * scale),
            green: min(1.0, avgG * scale),
            blue: min(1.0, avgB * scale)
        )
    }

    private nonisolated static func fetchSpotifySnapshot() -> MediaSnapshot? {
        let script = """
        tell application "Spotify"
            set pState to player state as string
            if pState is "stopped" then return "STOPPED"
            set tName to name of current track
            set tArtist to artist of current track
            set tAlbum to album of current track
            set tDur to (duration of current track) / 1000.0
            set tPos to player position
            set tArt to artwork url of current track
            return pState & "|||" & tName & "|||" & tArtist & "|||" & tAlbum & "|||" & (tDur as string) & "|||" & (tPos as string) & "|||" & tArt
        end tell
        """
        var error: NSDictionary?
        guard let output = NSAppleScript(source: script)?.executeAndReturnError(&error).stringValue,
              output != "STOPPED" else {
            return nil
        }
        let parts = output.components(separatedBy: "|||")
        guard parts.count >= 7 else { return nil }
        return MediaSnapshot(
            source: .spotify,
            title: parts[1],
            artist: parts[2],
            album: parts[3],
            isPlaying: parts[0].lowercased() == "playing",
            position: parseLocalizedDouble(parts[5]),
            duration: parseLocalizedDouble(parts[4]),
            artworkURL: parts[6]
        )
    }

    private nonisolated static func fetchMusicSnapshot() -> MediaSnapshot? {
        let script = """
        tell application "Music"
            set pState to player state as string
            if pState is "stopped" then return "STOPPED"
            set tName to name of current track
            set tArtist to artist of current track
            set tAlbum to album of current track
            set tDur to duration of current track
            set tPos to player position
            return pState & "|||" & tName & "|||" & tArtist & "|||" & tAlbum & "|||" & (tDur as string) & "|||" & (tPos as string)
        end tell
        """
        var error: NSDictionary?
        guard let output = NSAppleScript(source: script)?.executeAndReturnError(&error).stringValue,
              output != "STOPPED" else {
            return nil
        }
        let parts = output.components(separatedBy: "|||")
        guard parts.count >= 6 else { return nil }
        return MediaSnapshot(
            source: .appleMusic,
            title: parts[1],
            artist: parts[2],
            album: parts[3],
            isPlaying: parts[0].lowercased() == "playing",
            position: parseLocalizedDouble(parts[5]),
            duration: parseLocalizedDouble(parts[4]),
            artworkURL: ""
        )
    }

    private nonisolated static func parseLocalizedDouble(_ raw: String) -> TimeInterval {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        return Double(normalized) ?? 0
    }
}
