import SwiftUI

struct TimerView: View {
    @EnvironmentObject var timer: TimerService

    private var accent: Color {
        timer.mode == .focus ? NotchTab.timer.accent : NotchTab.stats.accent
    }

    var body: some View {
        HStack(spacing: 24) {
            // Circular progress ring
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.11), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: CGFloat(timer.progress))
                    .stroke(accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.25), value: timer.progress)

                VStack(spacing: 2) {
                    Text(timer.formattedRemaining)
                        .font(.system(size: 26, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                    Text(timer.mode.rawValue.uppercased())
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(accent)
                }
            }
            .frame(width: 118, height: 118)
            .shadow(color: accent.opacity(timer.isRunning ? 0.24 : 0), radius: 14)

            // Controls & presets
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    ForEach(TimerMode.allCases) { mode in
                        Button {
                            timer.switchMode(mode)
                        } label: {
                            Text(mode.rawValue)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(timer.mode == mode ? .black : .white.opacity(0.7))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule()
                                        .fill(timer.mode == mode ? accent : Color.white.opacity(0.08))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    // Completed session dots
                    HStack(spacing: 4) {
                        ForEach(0..<min(4, timer.completedSessions), id: \.self) { _ in
                            Circle()
                                .fill(NotchTab.timer.accent)
                                .frame(width: 6, height: 6)
                        }
                        if timer.completedSessions > 0 {
                            Text("\(timer.completedSessions)")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                }

                // Quick duration presets
                HStack(spacing: 6) {
                    ForEach(TimerService.presets, id: \.self) { minutes in
                        let isSelected = timer.selectedPresetMinutes == minutes && !timer.isRunning
                        Button {
                            timer.selectPreset(minutes: minutes)
                        } label: {
                            Text("\(minutes)m")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(isSelected ? .white : .white.opacity(0.6))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.white.opacity(isSelected ? 0.16 : 0.06))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Primary actions
                HStack(spacing: 10) {
                    Button {
                        timer.toggleStartPause()
                    } label: {
                        Label(
                            timer.isRunning ? "Pause" : (timer.progress > 0 ? "Resume" : "Start"),
                            systemImage: timer.isRunning ? "pause.fill" : "play.fill"
                        )
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white))
                    }
                    .buttonStyle(.plain)

                    Button {
                        timer.reset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                    .help("Reset timer")
                }
            }
            Spacer(minLength: 0)
        }
    }
}
