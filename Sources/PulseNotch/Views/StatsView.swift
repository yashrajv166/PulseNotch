import SwiftUI

struct StatsView: View {
    @EnvironmentObject var stats: SystemStatsService

    var body: some View {
        HStack(spacing: 12) {
            StatSparkCard(
                title: "CPU",
                valueText: "\(Int(round(stats.cpuUsage)))%",
                subtitle: "Active load",
                accent: cpuColor,
                history: stats.cpuHistory
            )

            StatSparkCard(
                title: "Memory",
                valueText: "\(Int(round(stats.memoryUsage)))%",
                subtitle: String(format: "%.1f / %.0f GB", stats.memoryUsedGB, stats.memoryTotalGB),
                accent: NotchTab.calendar.accent,
                history: stats.memoryHistory
            )

            BatteryStatCard(
                hasBattery: stats.hasBattery,
                percent: stats.batteryPercent,
                isCharging: stats.isCharging,
                isPluggedIn: stats.isPluggedIn
            )
        }
    }

    private var cpuColor: Color {
        if stats.cpuUsage >= 80 { return Color.red }
        if stats.cpuUsage >= 55 { return NotchTab.timer.accent }
        return NotchTab.stats.accent
    }
}

private struct StatSparkCard: View {
    let title: String
    let valueText: String
    let subtitle: String
    let accent: Color
    let history: [Double]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                Circle()
                    .fill(accent)
                    .frame(width: 6, height: 6)
            }

            Text(valueText)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)

            SparklineView(values: history, color: accent)
                .frame(height: 36)

            Text(subtitle)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.45))
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                )
        )
    }
}

private struct BatteryStatCard: View {
    let hasBattery: Bool
    let percent: Int
    let isCharging: Bool
    let isPluggedIn: Bool

    private var accent: Color {
        if isCharging { return NotchTab.stats.accent }
        if percent <= 20 && hasBattery { return Color.red }
        if percent <= 40 && hasBattery { return NotchTab.timer.accent }
        return NotchTab.stats.accent
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Power")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                Image(systemName: isCharging ? "bolt.fill" : (hasBattery ? "battery.100" : "powerplug.fill"))
                    .font(.system(size: 11))
                    .foregroundStyle(accent)
            }

            Spacer(minLength: 0)

            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: CGFloat(hasBattery ? percent : 100) / 100.0)
                    .stroke(accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.4), value: percent)

                VStack(spacing: 0) {
                    Text(hasBattery ? "\(percent)%" : "AC")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 68, height: 68)

            Text(statusText)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.45))
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                )
        )
    }

    private var statusText: String {
        if !hasBattery { return "Desktop power" }
        if isCharging { return "Charging" }
        if isPluggedIn { return "Plugged in" }
        return "On battery"
    }
}

private struct SparklineView: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let maxVal = max(100, values.max() ?? 100)
            let count = max(1, values.count - 1)
            let stepX = geo.size.width / CGFloat(count)

            let linePath = Path { path in
                for (index, val) in values.enumerated() {
                    let x = CGFloat(index) * stepX
                    let y = geo.size.height * (1 - CGFloat(min(maxVal, max(0, val)) / maxVal))
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }

            let fillPath = Path { path in
                path.addPath(linePath)
                path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                path.addLine(to: CGPoint(x: 0, y: geo.size.height))
                path.closeSubpath()
            }

            ZStack {
                fillPath.fill(
                    LinearGradient(
                        colors: [color.opacity(0.32), color.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                linePath.stroke(color, style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
