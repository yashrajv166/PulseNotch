import SwiftUI

struct TimerView: View {
    @EnvironmentObject var timer: TimerService

    private var accent: Color {
        timer.mode == .focus ? NotchTab.timer.accent : NotchTab.stats.accent
    }

    var body: some View {
        HStack(spacing: 30) {
            // Glowing circular progress ring
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.11), lineWidth: 8.5)
                Circle()
                    .trim(from: 0, to: CGFloat(timer.progress))
                    .stroke(
                        AngularGradient(
                            colors: [accent.opacity(0.75), accent],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 8.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.25), value: timer.progress)

                VStack(spacing: 2) {
                    Text(timer.formattedRemaining)
                        .font(.system(size: 29, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                    Text(timer.mode.rawValue.uppercased())
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(accent)
                }
            }
            .frame(width: 132, height: 132)
            .shadow(color: accent.opacity(timer.isRunning ? 0.30 : 0), radius: 16)

            // Controls & presets
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    ForEach(TimerMode.allCases) { mode in
                        Button {
                            timer.switchMode(mode)
                        } label: {
                            Text(mode.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(timer.mode == mode ? .black : .white.opacity(0.72))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(timer.mode == mode ? accent : Color.white.opacity(0.08))
                                )
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    HStack(spacing: 5) {
                        ForEach(0..<min(4, timer.completedSessions), id: \.self) { _ in
                            Circle()
                                .fill(NotchTab.timer.accent)
                                .frame(width: 6.5, height: 6.5)
                        }
                        if timer.completedSessions > 0 {
                            Text("\(timer.completedSessions) done")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                }

                // Quick duration presets
                HStack(spacing: 8) {
                    ForEach(TimerService.presets, id: \.self) { minutes in
                        let isSelected = timer.selectedPresetMinutes == minutes && !timer.isRunning
                        Button {
                            timer.selectPreset(minutes: minutes)
                        } label: {
                            Text("\(minutes)m")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(isSelected ? .white : .white.opacity(0.62))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.white.opacity(isSelected ? 0.16 : 0.06))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .stroke(Color.white.opacity(isSelected ? 0.22 : 0.06), lineWidth: 0.75)
                                        )
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Primary actions
                HStack(spacing: 12) {
                    Button {
                        timer.toggleStartPause()
                    } label: {
                        Label(
                            timer.isRunning ? "Pause" : (timer.progress > 0 ? "Resume" : "Start Focus"),
                            systemImage: timer.isRunning ? "pause.fill" : "play.fill"
                        )
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Color.white))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        timer.reset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.78))
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Reset timer")
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
    }
}
