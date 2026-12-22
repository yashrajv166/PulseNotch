import Darwin
import Foundation
import IOKit.ps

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

    private var previousCPUTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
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
        let cpu = readCPUUsage()
        cpuUsage = cpu
        cpuHistory.append(cpu)
        if cpuHistory.count > 24 { cpuHistory.removeFirst() }

        let mem = readMemoryUsage()
        memoryUsage = mem.percent
        memoryUsedGB = mem.usedGB
        memoryTotalGB = mem.totalGB
        memoryHistory.append(mem.percent)
        if memoryHistory.count > 24 { memoryHistory.removeFirst() }

        let bat = readBattery()
        hasBattery = bat.hasBattery
        batteryPercent = bat.percent
        isCharging = bat.isCharging
        isPluggedIn = bat.isPluggedIn
    }

    private func readCPUUsage() -> Double {
        var cpuInfo = host_cpu_load_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &cpuInfo) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return cpuUsage }

        let user = UInt64(cpuInfo.cpu_ticks.0)
        let system = UInt64(cpuInfo.cpu_ticks.1)
        let idle = UInt64(cpuInfo.cpu_ticks.2)
        let nice = UInt64(cpuInfo.cpu_ticks.3)

        defer {
            previousCPUTicks = (user, system, idle, nice)
        }

        guard let prev = previousCPUTicks else { return 0 }

        let userDelta = user >= prev.user ? user - prev.user : 0
        let sysDelta = system >= prev.system ? system - prev.system : 0
        let idleDelta = idle >= prev.idle ? idle - prev.idle : 0
        let niceDelta = nice >= prev.nice ? nice - prev.nice : 0

        let total = userDelta + sysDelta + idleDelta + niceDelta
        guard total > 0 else { return cpuUsage }
        let busy = userDelta + sysDelta + niceDelta
        return min(100, max(0, (Double(busy) / Double(total)) * 100.0))
    }

    private func readMemoryUsage() -> (percent: Double, usedGB: Double, totalGB: Double) {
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
            return (memoryUsage, memoryUsedGB, totalGB)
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

    private func readBattery() -> (hasBattery: Bool, percent: Int, isCharging: Bool, isPluggedIn: Bool) {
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
