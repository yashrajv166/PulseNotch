import SwiftUI

struct CalendarView: View {
    @EnvironmentObject var calendar: CalendarService

    var body: some View {
        if !calendar.isAuthorized {
            permissionCard
        } else if calendar.events.isEmpty {
            emptySchedule
        } else {
            scheduleContent
        }
    }

    private var permissionCard: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(NotchTab.calendar.accent.opacity(0.16))
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(NotchTab.calendar.accent)
            }
            .frame(width: 68, height: 68)

            VStack(alignment: .leading, spacing: 6) {
                Text(calendar.isDenied ? "Calendar access is disabled" : "See your next meeting")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Text(
                    calendar.isDenied
                        ? "Enable PulseNotch under System Settings → Privacy & Security → Calendars."
                        : "Connect macOS Calendar to show live meeting countdowns and quick Join buttons."
                )
                .font(.system(size: 11.5))
                .foregroundStyle(.white.opacity(0.58))
                .lineLimit(2)

                HStack(spacing: 8) {
                    if calendar.isDenied {
                        Button("Open Settings") {
                            calendar.openSystemCalendarSettings()
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.white))
                        .buttonStyle(.plain)
                    } else {
                        Button(calendar.isRequesting ? "Requesting..." : "Allow Calendar Access") {
                            calendar.requestAccess()
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.white))
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 2)
            }
            Spacer()
        }
    }

    private var emptySchedule: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.06))
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 26))
                    .foregroundStyle(NotchTab.stats.accent.opacity(0.85))
            }
            .frame(width: 64, height: 64)

            VStack(alignment: .leading, spacing: 4) {
                Text("Clear schedule ahead")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Text("No upcoming events in the next 36 hours.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()

            Button("Open Calendar") {
                calendar.openCalendarApp()
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white.opacity(0.75))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.white.opacity(0.09)))
            .buttonStyle(.plain)
        }
    }

    private var scheduleContent: some View {
        VStack(spacing: 8) {
            if let next = calendar.nextEvent {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(next.calendarColor)
                        .frame(width: 4, height: 38)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(next.title)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(next.countdownText)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(next.isHappeningNow ? .white : NotchTab.calendar.accent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule().fill(
                                        next.isHappeningNow
                                            ? Color.red.opacity(0.85)
                                            : NotchTab.calendar.accent.opacity(0.18)
                                    )
                                )
                        }
                        Text(next.timeRangeText)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.58))
                    }

                    Spacer()

                    if let meetingURL = next.meetingURL {
                        Button {
                            calendar.joinMeeting(meetingURL)
                        } label: {
                            Label("Join", systemImage: "video.fill")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.white))
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            calendar.openCalendarApp()
                        } label: {
                            Image(systemName: "arrow.up.forward.app")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.65))
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                        .help("Open Calendar")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.07))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.white.opacity(0.09), lineWidth: 0.75)
                        )
                )
            }

            // Upcoming events
            let remaining = calendar.events.dropFirst().prefix(3)
            if !remaining.isEmpty {
                VStack(spacing: 4) {
                    ForEach(Array(remaining)) { event in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(event.calendarColor)
                                .frame(width: 6, height: 6)
                            Text(event.title)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.82))
                                .lineLimit(1)
                            Spacer()
                            Text(event.timeRangeText)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }
}
