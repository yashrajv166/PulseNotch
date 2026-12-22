import AppKit
import Foundation
@preconcurrency import UserNotifications

enum TimerMode: String, CaseIterable, Identifiable {
    case focus = "Focus"
    case shortBreak = "Break"

    var id: String { rawValue }

    var defaultMinutes: Int {
        switch self {
        case .focus: return 25
        case .shortBreak: return 5
        }
    }
}

@MainActor
final class TimerService: ObservableObject {
    static let presets: [Int] = [5, 15, 25, 45]

    @Published var mode: TimerMode = .focus
    @Published var totalSeconds: Int = 25 * 60
    @Published var remainingSeconds: Int = 25 * 60
    @Published var isRunning: Bool = false
    @Published var completedSessions: Int = 0
    @Published var selectedPresetMinutes: Int = 25

    private var ticker: Timer?
    private var endDate: Date?

    deinit {
        ticker?.invalidate()
    }

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(1, max(0, 1.0 - (Double(remainingSeconds) / Double(totalSeconds))))
    }

    var formattedRemaining: String {
        let mins = remainingSeconds / 60
        let secs = remainingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    var compactRemaining: String {
        if remainingSeconds >= 60 {
            let mins = Int(ceil(Double(remainingSeconds) / 60.0))
            return "\(mins)m"
        }
        return "\(remainingSeconds)s"
    }

    func toggleStartPause() {
        if isRunning {
            pause()
        } else {
            start()
        }
    }

    func start() {
        guard !isRunning else { return }
        if remainingSeconds <= 0 {
            remainingSeconds = totalSeconds
        }
        endDate = Date().addingTimeInterval(TimeInterval(remainingSeconds))
        isRunning = true
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
    }

    func pause() {
        isRunning = false
        ticker?.invalidate()
        ticker = nil
        endDate = nil
    }

    func reset() {
        pause()
        remainingSeconds = totalSeconds
    }

    func selectPreset(minutes: Int) {
        pause()
        selectedPresetMinutes = minutes
        totalSeconds = minutes * 60
        remainingSeconds = totalSeconds
        mode = minutes <= 10 ? .shortBreak : .focus
    }

    func switchMode(_ newMode: TimerMode) {
        pause()
        mode = newMode
        selectedPresetMinutes = newMode.defaultMinutes
        totalSeconds = newMode.defaultMinutes * 60
        remainingSeconds = totalSeconds
    }

    private func tick() {
        guard let endDate else { return }
        let left = Int(ceil(endDate.timeIntervalSinceNow))
        if left <= 0 {
            remainingSeconds = 0
            pause()
            handleCompletion()
        } else if left != remainingSeconds {
            remainingSeconds = left
        }
    }

    private func handleCompletion() {
        NSSound(named: NSSound.Name("Glass"))?.play()
        if mode == .focus {
            completedSessions += 1
        }
        sendNotification(
            title: mode == .focus ? "Focus session complete" : "Break finished",
            body: mode == .focus ? "Time for a quick breather." : "Ready to jump back in?"
        )
        // Automatically queue the opposite mode
        let nextMode: TimerMode = mode == .focus ? .shortBreak : .focus
        mode = nextMode
        selectedPresetMinutes = nextMode.defaultMinutes
        totalSeconds = nextMode.defaultMinutes * 60
        remainingSeconds = totalSeconds
    }

    private func sendNotification(title: String, body: String) {
        // UNUserNotificationCenter crashes when launched via unbundled `swift run`
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let request = UNNotificationRequest(
                identifier: UUID().uuidString,
                content: content,
                trigger: nil
            )
            center.add(request)
        }
    }
}
