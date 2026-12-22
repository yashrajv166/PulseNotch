import SwiftUI

struct StatsView: View {
    @EnvironmentObject var stats: SystemStatsService

    var body: some View {
        HStack(spacing: 14) {
            StatSparkCard(
                title: "CPU",
                valueText: "\(Int(round(stats.cpuUsage)))%",
                subtitle: cpuSubtitle,
                accent: cpuColor,
                history: stats.cpuHistory
            )

            StatSparkCard(
                title: "Memory",
                valueText: "\(Int(round(stats.memoryUsage)))%",
                subtitle: String(format: "%.1f / %.0f GB used", stats.memoryUsedGB, stats.memoryTotalGB),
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

    private var cpuSubtitle: String {
        if stats.cpuUsage >= 80 { return "Heavy load" }
        if stats.cpuUsage >= 45 { return "Moderate load" }
        return "Running cool"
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
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                Circle()
                    .fill(accent)
                    .frame(width: 6, height: 6)
            }

            Text(valueText)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)

            SmoothSparklineView(values: history, color: accent)
                .frame(maxHeight: .infinity)

            Text(subtitle)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.48))
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.09), lineWidth: 0.75)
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
                Text("POWER")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                Image(systemName: isCharging ? "bolt.fill" : (hasBattery ? "battery.100" : "powerplug.fill"))
                    .font(.system(size: 11))
                    .foregroundStyle(accent)
            }

            Spacer(minLength: 0)

            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.11), lineWidth: 7.5)
                Circle()
                    .trim(from: 0, to: CGFloat(hasBattery ? percent : 100) / 100.0)
                    .stroke(accent, style: StrokeStyle(lineWidth: 7.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.4), value: percent)

                Text(hasBattery ? "\(percent)%" : "AC")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
            .frame(width: 78, height: 78)

            Spacer(minLength: 0)

            Text(statusText)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.48))
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.09), lineWidth: 0.75)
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

private struct SmoothSparklineView: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let maxVal = max(100, values.max() ?? 100)
            let count = max(1, values.count - 1)
            let stepX = geo.size.width / CGFloat(count)
            let points: [CGPoint] = values.enumerated().map { index, val in
                let x = CGFloat(index) * stepX
                let y = geo.size.height * (1 - CGFloat(min(maxVal, max(0, val)) / maxVal))
                return CGPoint(x: x, y: y)
            }

            let linePath = Path { path in
                guard let first = points.first else { return }
                path.move(to: first)
                for i in 1..<points.count {
                    let prev = points[i - 1]
                    let curr = points[i]
                    let midX = (prev.x + curr.x) / 2
                    path.addCurve(
                        to: curr,
                        control1: CGPoint(x: midX, y: prev.y),
                        control2: CGPoint(x: midX, y: curr.y)
                    )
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
                        colors: [color.opacity(0.30), color.opacity(0.01)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                linePath.stroke(color, style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
