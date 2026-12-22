import Darwin
import Foundation
import IOKit.ps

private struct RawStatsSample {
    let cpu: Double
    let memPercent: Double
    let memUsedGB: Double
    let memTotalGB: Double
    let hasBattery: Bool
    let batteryPercent: Int
    let isCharging: Bool
    let isPluggedIn: Bool
    let nextCPUTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
}

@MainActor
final class SystemStatsService: ObservableObject {
    @Published var cpuUsage: Double = 0
    @Published var memoryUsage: Double = 0
    @Published var memoryUsedGB: Double = 0
    @Published var memoryTotalGB: Double = 0
    @Published var batteryPercent: Int = 100
    @Published var isCharging: Bool = false
    @Published var isPluggedIn: Bool = false
    @Published var hasBattery: Bool = false
    @Published var cpuHistory: [Double] = Array(repeating: 0, count: 24)
    @Published var memoryHistory: [Double] = Array(repeating: 0, count: 24)

    private let pollQueue = DispatchQueue(label: "com.local.PulseNotch.stats", qos: .utility)
    private var previousCPUTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
    private var isSampling: Bool = false
    private var timer: Timer?

    init() {
        memoryTotalGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0
        sample()
        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.sample()
            }
        }
    }

    deinit {
        timer?.invalidate()
    }

    func sample() {
        guard !isSampling else { return }
        isSampling = true
        let prevTicks = previousCPUTicks
        let fallbackCPU = cpuUsage
        let fallbackMemPct = memoryUsage
        let fallbackMemUsed = memoryUsedGB

        pollQueue.async { [weak self] in
            let cpuResult = Self.readCPUUsage(previous: prevTicks, fallback: fallbackCPU)
            let memResult = Self.readMemoryUsage(fallbackPct: fallbackMemPct, fallbackUsed: fallbackMemUsed)
            let batResult = Self.readBattery()

            let sample = RawStatsSample(
                cpu: cpuResult.usage,
                memPercent: memResult.percent,
                memUsedGB: memResult.usedGB,
                memTotalGB: memResult.totalGB,
                hasBattery: batResult.hasBattery,
                batteryPercent: batResult.percent,
                isCharging: batResult.isCharging,
                isPluggedIn: batResult.isPluggedIn,
                nextCPUTicks: cpuResult.ticks
            )

            Task { @MainActor [weak self] in
                guard let self else { return }
                if let ticks = sample.nextCPUTicks {
                    self.previousCPUTicks = ticks
                }
                self.cpuUsage = sample.cpu
                self.cpuHistory.append(sample.cpu)
                if self.cpuHistory.count > 24 { self.cpuHistory.removeFirst() }

                self.memoryUsage = sample.memPercent
                self.memoryUsedGB = sample.memUsedGB
                self.memoryTotalGB = sample.memTotalGB
                self.memoryHistory.append(sample.memPercent)
                if self.memoryHistory.count > 24 { self.memoryHistory.removeFirst() }

                self.hasBattery = sample.hasBattery
                self.batteryPercent = sample.batteryPercent
                self.isCharging = sample.isCharging
                self.isPluggedIn = sample.isPluggedIn
                self.isSampling = false
            }
        }
    }

    private nonisolated static func readCPUUsage(
        previous: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?,
        fallback: Double
    ) -> (usage: Double, ticks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?) {
        var cpuInfo = host_cpu_load_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &cpuInfo) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (fallback, previous) }

        let user = UInt64(cpuInfo.cpu_ticks.0)
        let system = UInt64(cpuInfo.cpu_ticks.1)
        let idle = UInt64(cpuInfo.cpu_ticks.2)
        let nice = UInt64(cpuInfo.cpu_ticks.3)
        let current = (user, system, idle, nice)

        guard let prev = previous else { return (0, current) }

        let userDelta = user >= prev.user ? user - prev.user : 0
        let sysDelta = system >= prev.system ? system - prev.system : 0
        let idleDelta = idle >= prev.idle ? idle - prev.idle : 0
        let niceDelta = nice >= prev.nice ? nice - prev.nice : 0

        let total = userDelta + sysDelta + idleDelta + niceDelta
        guard total > 0 else { return (fallback, current) }
        let busy = userDelta + sysDelta + niceDelta
        return (min(100, max(0, (Double(busy) / Double(total)) * 100.0)), current)
    }

    private nonisolated static func readMemoryUsage(
        fallbackPct: Double,
        fallbackUsed: Double
    ) -> (percent: Double, usedGB: Double, totalGB: Double) {
        let totalBytes = Double(ProcessInfo.processInfo.physicalMemory)
        let totalGB = totalBytes / 1_073_741_824.0

        var vmStats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return (fallbackPct, fallbackUsed, totalGB)
        }

        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)

        let active = UInt64(vmStats.active_count)
        let wired = UInt64(vmStats.wire_count)
        let compressed = UInt64(vmStats.compressor_page_count)
        let usedBytes = Double(active + wired + compressed) * Double(pageSize)
        let usedGB = usedBytes / 1_073_741_824.0
        let pct = totalBytes > 0 ? min(100, max(0, (usedBytes / totalBytes) * 100.0)) : 0
        return (pct, usedGB, totalGB)
    }

    private nonisolated static func readBattery() -> (hasBattery: Bool, percent: Int, isCharging: Bool, isPluggedIn: Bool) {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              !sources.isEmpty else {
            return (false, 100, false, true)
        }

        for source in sources {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 0
            let maxCap = desc[kIOPSMaxCapacityKey] as? Int ?? 100
            let charging = desc[kIOPSIsChargingKey] as? Bool ?? false
            let state = desc[kIOPSPowerSourceStateKey] as? String ?? ""
            let pluggedIn = state == kIOPSACPowerValue
            let percent = maxCap > 0 ? Int(round(Double(current) / Double(maxCap) * 100.0)) : current
            return (true, min(100, max(0, percent)), charging, pluggedIn)
        }
        return (false, 100, false, true)
    }
}
