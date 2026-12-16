@preconcurrency import Darwin
import Foundation
import IOKit
import IOKit.ps
import SystemConfiguration

public actor MacSystemMetricsCollector: SystemMetricsCollecting {
  private var previousCPUTicks: CPUTicks?
  private let readCPUHardware: @Sendable () -> CPUHardwareInfo?
  private var cpuHardwareWasRead = false
  private var cachedCPUHardware: CPUHardwareInfo?
  private var previousSystemDiskCounters: SystemMetricConversions.ByteCounters?
  private var previousNetworkCounters: SystemMetricConversions.ByteCounters?

  public init() {
    readCPUHardware = { MacCPUHardwareReader().read() }
  }

  init(readCPUHardware: @escaping @Sendable () -> CPUHardwareInfo?) {
    self.readCPUHardware = readCPUHardware
  }

  public func collect(at date: Date) async throws -> SystemMetricsSnapshot {
    if !cpuHardwareWasRead {
      cachedCPUHardware = readCPUHardware()
      cpuHardwareWasRead = true
    }
    let cpuResult = collectCPU(hardware: cachedCPUHardware, capturedAt: date)
    let cpu = cpuResult.snapshot
    let memory = collectMemory()
    let disks = collectDisks(at: date)
    let network = collectNetwork(at: date)
    let battery = collectBattery()
    let availability: [MonitorModuleID: MetricAvailability] = [
      .cpu: cpuResult.availability,
      .memory: memory.usedBytes == nil
        ? .unavailable(code: "memoryUnavailable") : .fresh(capturedAt: date),
      .disk: disks.isEmpty ? .unavailable(code: "diskUnavailable") : .fresh(capturedAt: date),
      .network: network.uploadBytesPerSecond == nil && network.downloadBytesPerSecond == nil
        ? .unavailable(code: "networkUnavailable") : .fresh(capturedAt: date),
      .battery: battery.level == nil
        ? .unavailable(code: "batteryUnavailable") : .fresh(capturedAt: date),
      .ai: .unavailable(code: "providerSnapshotUnavailable"),
    ]
    return SystemMetricsSnapshot(
      capturedAt: date,
      cpu: cpu,
      memory: memory,
      disks: disks,
      network: network,
      battery: battery,
      availability: availability
    )
  }

  private func collectCPU(
    hardware: CPUHardwareInfo?, capturedAt: Date
  ) -> (snapshot: SystemMetricsSnapshot.CPU, availability: MetricAvailability) {
    var numberOfCPUs: natural_t = 0
    var cpuInfo: processor_info_array_t?
    var numberOfCPUInfo: mach_msg_type_number_t = 0
    let result = host_processor_info(
      mach_host_self(),
      PROCESSOR_CPU_LOAD_INFO,
      &numberOfCPUs,
      &cpuInfo,
      &numberOfCPUInfo
    )
    guard result == KERN_SUCCESS, let cpuInfo else {
      return (
        .init(totalUsage: nil, perCoreUsage: [], hardware: hardware),
        .unavailable(code: "cpuUnavailable")
      )
    }
    defer {
      let address = vm_address_t(bitPattern: cpuInfo)
      let size = vm_size_t(numberOfCPUInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
      _ = vm_deallocate(mach_task_self_, address, size)
    }

    let stride = Int(CPU_STATE_MAX)
    var totalActive: UInt64 = 0
    var totalTicks: UInt64 = 0
    var currentPerCore: [(active: UInt64, total: UInt64)] = []
    for cpu in 0..<Int(numberOfCPUs) {
      let offset = cpu * stride
      let user = UInt64(max(0, cpuInfo[offset + Int(CPU_STATE_USER)]))
      let system = UInt64(max(0, cpuInfo[offset + Int(CPU_STATE_SYSTEM)]))
      let nice = UInt64(max(0, cpuInfo[offset + Int(CPU_STATE_NICE)]))
      let idle = UInt64(max(0, cpuInfo[offset + Int(CPU_STATE_IDLE)]))
      let active = user + system + nice
      let total = active + idle
      currentPerCore.append((active, total))
      totalActive += active
      totalTicks += total
    }

    let hadPreviousCPUTicks = previousCPUTicks != nil
    let perCore = currentPerCore.enumerated().compactMap { index, value -> MetricPercentage? in
      guard let previous = previousCPUTicks else { return nil }
      let previousPerCore = previous.perCore[index]
      let activeDelta =
        value.active >= previousPerCore.active ? value.active - previousPerCore.active : 0
      let totalDelta =
        value.total >= previousPerCore.total ? value.total - previousPerCore.total : 0
      guard totalDelta > 0 else { return nil }
      return MetricPercentage(Double(activeDelta) / Double(totalDelta) * 100)
    }
    let totalUsage: MetricPercentage?
    if let previous = previousCPUTicks {
      let activeDelta = totalActive >= previous.active ? totalActive - previous.active : 0
      let totalDelta = totalTicks >= previous.total ? totalTicks - previous.total : 0
      totalUsage =
        totalDelta > 0 ? MetricPercentage(Double(activeDelta) / Double(totalDelta) * 100) : nil
    } else {
      totalUsage = nil
    }
    previousCPUTicks = CPUTicks(active: totalActive, total: totalTicks, perCore: currentPerCore)
    let availability: MetricAvailability
    if totalUsage != nil {
      availability = .fresh(capturedAt: capturedAt)
    } else if hadPreviousCPUTicks {
      availability = .unavailable(code: "cpuUnavailable")
    } else {
      availability = .unavailable(code: "cpuWarmingUp")
    }
    return (
      .init(totalUsage: totalUsage, perCoreUsage: perCore, hardware: hardware),
      availability
    )
  }

  private func collectMemory() -> SystemMetricsSnapshot.Memory {
    let physicalMemory = ProcessInfo.processInfo.physicalMemory
    var statistics = vm_statistics64()
    var count = mach_msg_type_number_t(
      MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<natural_t>.stride)
    let result = withUnsafeMutablePointer(to: &statistics) { pointer in
      pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
        host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
      }
    }
    guard result == KERN_SUCCESS else {
      return MemorySnapshotBuilder.make(physicalMemory: physicalMemory, pageSize: nil, counters: nil)
    }
    var pageSizeValue: vm_size_t = 0
    guard host_page_size(mach_host_self(), &pageSizeValue) == KERN_SUCCESS else {
      return MemorySnapshotBuilder.make(physicalMemory: physicalMemory, pageSize: nil, counters: nil)
    }
    let memory = MemorySnapshotBuilder.make(
      physicalMemory: physicalMemory,
      pageSize: UInt64(pageSizeValue),
      counters: .init(
        active: UInt64(statistics.active_count),
        inactive: UInt64(statistics.inactive_count),
        wired: UInt64(statistics.wire_count),
        compressed: UInt64(statistics.compressor_page_count),
        purgeable: UInt64(statistics.purgeable_count),
        fileBacked: UInt64(statistics.external_page_count)
      )
    )
    guard memory.usedBytes != nil else { return memory }
    return .init(
      usedBytes: memory.usedBytes,
      freeBytes: memory.freeBytes,
      swapUsedBytes: collectSwapUsedBytes(),
      pressure: collectMemoryPressure(),
      totalBytes: memory.totalBytes,
      compressedBytes: memory.compressedBytes,
      wiredBytes: memory.wiredBytes
    )
  }

  private func collectSwapUsedBytes() -> UInt64? {
    var usage = xsw_usage()
    var size = MemoryLayout<xsw_usage>.size
    guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else { return nil }
    return SystemMetricConversions.swapUsedBytes(used: usage.xsu_used, total: usage.xsu_total)
  }

  private func collectMemoryPressure() -> String? {
    var level: Int32 = 0
    var size = MemoryLayout<Int32>.size
    guard
      sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0,
      size == MemoryLayout<Int32>.size
    else { return nil }
    return SystemMetricConversions.memoryPressure(sysctlValue: level)
  }

  private func collectDisks(at date: Date) -> [SystemMetricsSnapshot.DiskVolume] {
    let keys: Set<URLResourceKey> = [
      .volumeNameKey,
      .volumeTotalCapacityKey,
      .volumeAvailableCapacityKey,
    ]
    let systemVolume = URL(fileURLWithPath: "/", isDirectory: true)
    guard let values = try? systemVolume.resourceValues(forKeys: keys),
      let disk = DiskSnapshotBuilder.make(
        name: values.volumeName ?? "System disk",
        totalCapacity: values.volumeTotalCapacity,
        availableCapacity: values.volumeAvailableCapacity)
    else { return [] }

    let counters = collectSystemDiskCounters(at: date)
    let rates = counters.flatMap {
      SystemMetricConversions.transferRates(current: $0, previous: previousSystemDiskCounters)
    }
    if let counters {
      previousSystemDiskCounters = counters
    }
    return [
      .init(
        name: disk.name,
        usedBytes: disk.usedBytes,
        freeBytes: disk.freeBytes,
        readBytesPerSecond: rates?.readBytesPerSecond,
        writeBytesPerSecond: rates?.writeBytesPerSecond,
        totalBytes: disk.totalBytes
      )
    ]
  }

  private func collectNetwork(at date: Date) -> SystemMetricsSnapshot.Network {
    var head: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&head) == 0, let head else {
      return .init(
        uploadBytesPerSecond: nil, downloadBytesPerSecond: nil, localIPAddresses: [],
        publicIPAddress: nil)
    }
    defer { freeifaddrs(head) }

    var cursor: UnsafeMutablePointer<ifaddrs>? = head
    var incoming: UInt64 = 0
    var outgoing: UInt64 = 0
    var trafficInterfaces = Set<String>()
    var addresses: [SystemMetricConversions.LocalAddress] = []
    let primaryInterface = primaryInterfaceName()
    while let interface = cursor {
      let value = interface.pointee
      if let data = value.ifa_data?.assumingMemoryBound(to: if_data.self).pointee,
        value.ifa_addr?.pointee.sa_family == UInt8(AF_LINK)
      {
        incoming &+= UInt64(max(data.ifi_ibytes, 0))
        outgoing &+= UInt64(max(data.ifi_obytes, 0))
        if let name = value.ifa_name {
          trafficInterfaces.insert(String(cString: name))
        }
      }
      if let address = value.ifa_addr,
        let interfaceName = value.ifa_name,
        address.pointee.sa_family == UInt8(AF_INET) || address.pointee.sa_family == UInt8(AF_INET6),
        let host = numericAddress(address),
        !isLoopbackOrLinkLocal(host),
        (value.ifa_flags & UInt32(IFF_UP)) != 0
      {
        addresses.append(
          .init(
            interface: String(cString: interfaceName),
            address: host,
            isIPv4: address.pointee.sa_family == UInt8(AF_INET)
          ))
      }
      cursor = value.ifa_next
    }

    let counters = SystemMetricConversions.ByteCounters(
      readBytes: incoming,
      writeBytes: outgoing,
      capturedAt: date,
      sourceIDs: trafficInterfaces
    )
    let rates = SystemMetricConversions.transferRates(current: counters, previous: previousNetworkCounters)
    previousNetworkCounters = counters
    return .init(
      uploadBytesPerSecond: rates?.writeBytesPerSecond,
      downloadBytesPerSecond: rates?.readBytesPerSecond,
      localIPAddresses: SystemMetricConversions.orderedLocalAddresses(addresses, primaryInterface: primaryInterface),
      publicIPAddress: nil,
      interfaceNames: trafficInterfaces.sorted()
    )
  }

  private func collectBattery() -> SystemMetricsSnapshot.Battery {
    let blob = IOPSCopyPowerSourcesInfo().takeRetainedValue()
    guard let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else {
      return .init(level: nil, isCharging: nil, health: nil)
    }
    for source in sources {
      guard
        let description = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue()
          as? [String: Any],
        let current = (description[kIOPSCurrentCapacityKey as String] as? NSNumber)?.doubleValue,
        let maximum = (description[kIOPSMaxCapacityKey as String] as? NSNumber)?.doubleValue,
        maximum > 0
      else { continue }
      return .init(
        level: MetricPercentage(current / maximum * 100),
        powerState: Self.batteryPowerState(fromPowerSourceDescription: description),
        health: collectBatteryHealth()
      )
    }
    return .init(level: nil, isCharging: nil, health: nil)
  }

  /// Maps an IOPS power source description to a power state. AC power that is not charging
  /// (full, optimized hold, weak adapter) is "plugged in", not "on battery".
  static func batteryPowerState(
    fromPowerSourceDescription description: [String: Any]
  ) -> BatteryPowerState? {
    let isCharging = (description[kIOPSIsChargingKey as String] as? NSNumber)?.boolValue
    let state = description[kIOPSPowerSourceStateKey as String] as? String
    switch state {
    case kIOPSACPowerValue:
      return isCharging == true ? .charging : .pluggedIn
    case kIOPSBatteryPowerValue:
      return .onBattery
    case nil:
      return isCharging == true ? .charging : nil
    default:
      return nil
    }
  }

  private func numericAddress(_ pointer: UnsafeMutablePointer<sockaddr>) -> String? {
    var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
    let length = socklen_t(pointer.pointee.sa_len)
    let result = host.withUnsafeMutableBufferPointer { buffer in
      getnameinfo(
        pointer, length, buffer.baseAddress, socklen_t(buffer.count), nil, 0, NI_NUMERICHOST)
    }
    guard result == 0 else { return nil }
    return String(decoding: host.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
      .split(separator: "%", maxSplits: 1, omittingEmptySubsequences: true)
      .first
      .map(String.init)
  }

  private func isLoopbackOrLinkLocal(_ value: String) -> Bool {
    value == "127.0.0.1" || value == "::1" || value.hasPrefix("169.254.")
      || value.lowercased().hasPrefix("fe80:")
  }

  private func collectSystemDiskCounters(at date: Date) -> SystemMetricConversions.ByteCounters? {
    var fileSystem = statfs()
    guard statfs("/", &fileSystem) == 0 else { return nil }
    let source = withUnsafePointer(to: fileSystem.f_mntfromname) { pointer in
      pointer.withMemoryRebound(to: CChar.self, capacity: Int(MNAMELEN)) {
        String(cString: $0)
      }
    }
    guard source.hasPrefix("/dev/disk") else { return nil }
    let bsdName = String(source.dropFirst("/dev/".count))
    var matching = IOServiceMatching("IOMedia") as NSMutableDictionary
    matching["BSD Name"] = bsdName
    let media = IOServiceGetMatchingService(kIOMainPortDefault, matching)
    guard media != 0 else { return nil }
    defer { IOObjectRelease(media) }

    var iterator: io_iterator_t = 0
    let options = IOOptionBits(kIORegistryIterateParents | kIORegistryIterateRecursively)
    guard IORegistryEntryCreateIterator(media, kIOServicePlane, options, &iterator) == KERN_SUCCESS
    else { return nil }
    defer { IOObjectRelease(iterator) }

    while true {
      let entry = IOIteratorNext(iterator)
      guard entry != 0 else { break }
      defer { IOObjectRelease(entry) }
      guard IOObjectConformsTo(entry, "IOBlockStorageDriver") != 0,
        let statistics = IORegistryEntryCreateCFProperty(
          entry, "Statistics" as CFString, kCFAllocatorDefault, 0
        )?.takeRetainedValue() as? [String: Any],
        let read = (statistics["Bytes (Read)"] as? NSNumber)?.uint64Value,
        let write = (statistics["Bytes (Write)"] as? NSNumber)?.uint64Value
      else { continue }
      return .init(
        readBytes: read,
        writeBytes: write,
        capturedAt: date,
        sourceIDs: ["systemDisk"]
      )
    }
    return nil
  }

  private func collectBatteryHealth() -> MetricPercentage? {
    let battery = IOServiceGetMatchingService(
      kIOMainPortDefault,
      IOServiceMatching("AppleSmartBattery")
    )
    guard battery != 0 else { return nil }
    defer { IOObjectRelease(battery) }
    // Only the keys health needs, and `BatteryData` where macOS 27.2 moved them: not the whole
    // property table, which is copied on every refresh. Each value is a retained CF object that
    // `takeRetainedValue` hands to ARC, so it is released on every path.
    var properties: [String: Any] = [:]
    for key in ["NominalChargeCapacity", "AppleRawMaxCapacity", "DesignCapacity", "BatteryData"] {
      if let value = IORegistryEntryCreateCFProperty(battery, key as CFString, kCFAllocatorDefault, 0)?
        .takeRetainedValue()
      {
        properties[key] = value
      }
    }
    let capacities = SystemMetricConversions.batteryCapacities(from: properties)
    return SystemMetricConversions.batteryHealth(
      fullChargeCapacity: capacities.fullCharge,
      designCapacity: capacities.design
    )
  }

  private func primaryInterfaceName() -> String? {
    let state = SCDynamicStoreCopyValue(
      nil,
      "State:/Network/Global/IPv4" as CFString
    ) as? [String: Any]
    return state?["PrimaryInterface"] as? String
  }
}

extension MacSystemMetricsCollector {
  fileprivate struct CPUTicks {
    let active: UInt64
    let total: UInt64
    let perCore: [(active: UInt64, total: UInt64)]
  }
}
