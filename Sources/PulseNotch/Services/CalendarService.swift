import AppKit
import EventKit
import Foundation
import SwiftUI

struct NotchCalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let calendarColor: Color
    let meetingURL: URL?

    var isHappeningNow: Bool {
        let now = Date()
        return startDate <= now && endDate > now
    }

    var timeRangeText: String {
        if isAllDay { return "All day" }
        let fmt = DateFormatter()
        fmt.timeStyle = .short
        return "\(fmt.string(from: startDate)) – \(fmt.string(from: endDate))"
    }

    var countdownText: String {
        let now = Date()
        if isAllDay { return "Today" }
        if isHappeningNow {
            let mins = max(1, Int(ceil(endDate.timeIntervalSince(now) / 60.0)))
            return "Now · \(mins)m left"
        }
        let secs = startDate.timeIntervalSince(now)
        if secs < 60 { return "Starting" }
        let mins = Int(ceil(secs / 60.0))
        if mins < 60 { return "in \(mins)m" }
        let hours = mins / 60
        let remMins = mins % 60
        if remMins == 0 { return "in \(hours)h" }
        return "in \(hours)h \(remMins)m"
    }

    var shortCountdown: String? {
        guard !isAllDay else { return nil }
        let now = Date()
        if isHappeningNow { return "LIVE" }
        let mins = Int(ceil(startDate.timeIntervalSince(now) / 60.0))
        if mins > 0 && mins <= 30 {
            return "\(mins)m"
        }
        return nil
    }
}

@MainActor
final class CalendarService: ObservableObject {
    @Published var events: [NotchCalendarEvent] = []
    @Published var authorizationStatus: EKAuthorizationStatus
    @Published var isRequesting: Bool = false

    private let store = EKEventStore()
    private var timer: Timer?

    init() {
        self.authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        if isAuthorized {
            refreshEvents()
        }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshEvents()
            }
        }
    }

    deinit {
        timer?.invalidate()
    }

    var isAuthorized: Bool {
        authorizationStatus == .fullAccess
    }

    var isDenied: Bool {
        authorizationStatus == .denied || authorizationStatus == .restricted
    }

    var nextEvent: NotchCalendarEvent? {
        events.first { !$0.isAllDay } ?? events.first
    }

    var nextEventCountdownShort: String? {
        nextEvent?.shortCountdown
    }

    func requestAccess() {
        guard !isRequesting else { return }
        isRequesting = true
        Task {
            let granted = (try? await store.requestFullAccessToEvents()) ?? false
            await MainActor.run {
                self.isRequesting = false
                self.authorizationStatus = EKEventStore.authorizationStatus(for: .event)
                if granted || self.isAuthorized {
                    self.refreshEvents()
                }
            }
        }
    }

    func refreshEvents() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        guard isAuthorized else { return }

        let now = Date()
        let end = Calendar.current.date(byAdding: .hour, value: 36, to: now) ?? now.addingTimeInterval(86_400)
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
        let fetched = store.events(matching: predicate)
            .filter { $0.endDate > now }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return !lhs.isAllDay && rhs.isAllDay }
                return lhs.startDate < rhs.startDate
            }
            .prefix(6)

        events = fetched.map { event in
            let cgColor = event.calendar?.cgColor
            let color = cgColor.map { Color(nsColor: NSColor(cgColor: $0) ?? .systemBlue) } ?? .cyan
            return NotchCalendarEvent(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title ?? "Untitled Event",
                startDate: event.startDate,
                endDate: event.endDate,
                isAllDay: event.isAllDay,
                calendarColor: color,
                meetingURL: Self.extractMeetingURL(from: event)
            )
        }
    }

    func openCalendarApp() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    func openSystemCalendarSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    func joinMeeting(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    private static func extractMeetingURL(from event: EKEvent) -> URL? {
        if let url = event.url, isMeetingLink(url.absoluteString) {
            return url
        }
        let haystack = [event.location, event.notes].compactMap { $0 }.joined(separator: "\n")
        guard !haystack.isEmpty else { return nil }
        let pattern = #"https?://[^\s<>"]+"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(haystack.startIndex..<haystack.endIndex, in: haystack)
        for match in regex.matches(in: haystack, range: range) {
            guard let swiftRange = Range(match.range, in: haystack) else { continue }
            let candidate = String(haystack[swiftRange]).trimmingCharacters(in: CharacterSet(charactersIn: ".,);]"))
            if isMeetingLink(candidate), let url = URL(string: candidate) {
                return url
            }
        }
        return nil
    }

    private static func isMeetingLink(_ str: String) -> Bool {
        let lower = str.lowercased()
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "webex.com", "whereby.com", "cal.com", "facetime.apple.com"]
        return hosts.contains { lower.contains($0) }
    }
}
