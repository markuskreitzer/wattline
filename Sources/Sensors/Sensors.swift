import Foundation
import IOKit
import IOKit.ps

typealias Fields = [String: Any]
enum Registry {
    struct RegistryProperties {
        let battery: Fields
        var packs: [Fields] = []
    }
    static func readRegistryProperties() -> RegistryProperties? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }
        guard let battery = properties(of: service) else { return nil }

        var packs: [[String: Any]] = []
        var iterator: io_iterator_t = 0
        if IORegistryEntryGetChildIterator(service, kIOServicePlane, &iterator) == KERN_SUCCESS {
            defer { IOObjectRelease(iterator) }
            while case let child = IOIteratorNext(iterator), child != IO_OBJECT_NULL {
                defer { IOObjectRelease(child) }
                if IOObjectConformsTo(child, "AppleSmartBatteryPack") != 0,
                    let pack = properties(of: child)
                {
                    packs.append(pack)
                }
            }
        }
        return RegistryProperties(battery: battery, packs: packs)
    }

    private static func properties(of entry: io_registry_entry_t) -> [String: Any]? {
        var propsUnmanaged: Unmanaged<CFMutableDictionary>?
        let result = IORegistryEntryCreateCFProperties(entry, &propsUnmanaged, kCFAllocatorDefault, 0)
        let properties = propsUnmanaged?.takeRetainedValue()
        guard result == KERN_SUCCESS else { return nil }
        return properties as? [String: Any]
    }

    static func source() -> Fields {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return [:] }
        for s in sources {
            if let data = IOPSGetPowerSourceDescription(info, s)?.takeUnretainedValue() as? Fields,
                data["Type"] as? String == "InternalBattery"
            {
                return data
            }
        }
        return [:]
    }
}

extension Dictionary where Key == String, Value == Any {
    func int(_ name: String) -> Int? { (self[name] as? NSNumber)?.intValue }
    func num(_ name: String, _ scale: Double = 1) -> Double? {
        guard let x = int(name) else { return nil }
        return Double(Int32(truncatingIfNeeded: x)) / scale
    }
    func dict(_ name: String) -> Fields { self[name] as? Fields ?? [:] }
}

struct Health {
    var capacity: String?
    var condition: String?
    static func get() -> Health {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        p.arguments = ["SPPowerDataType", "-json", "-timeout", "12"]
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do {
            try p.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            guard let root = try JSONSerialization.jsonObject(with: data) as? Fields,
                let rows = root["SPPowerDataType"] as? [Fields]
            else { return Health() }
            for item in rows {
                let h = item.dict("sppower_battery_health_info")
                if !h.isEmpty {
                    let value = h["sppower_battery_health"] as? String
                    return Health(
                        capacity: h["sppower_battery_health_maximum_capacity"] as? String,
                        condition: value == "Good" ? "Normal" : value)
                }
            }
        } catch {}
        return Health()
    }
}

func valid(_ number: Double?, _ range: ClosedRange<Double>) -> Double? {
    guard let x = number, x.isFinite, range.contains(x) else { return nil }
    return x
}
func fmt(_ x: Double?, _ unit: String = " W", digits: Int = 1, signed: Bool = false) -> String {
    guard let x, x.isFinite else { return "—" }
    let n = String(format: "%.*f", digits, abs(x))
    let sign = Double(n) == 0 ? "" : (x < 0 ? "−" : (signed ? "+" : ""))
    return sign + n + unit
}
func minutesText(_ m: Int?) -> String {
    guard let m, m > 0, m < 1440 else { return "—" }
    return m < 60 ? "\(m)m" : "\(m/60)h \(m%60)m"
}

struct Point: Codable {
    var at: Double, stamp: Double, level: Int
    var net: Double?, load: Double?, watts: Double?
    var ac: Bool, mah: Int?
}

struct Snapshot {
    var point: Point
    var pack: Fields, battery: Fields, lifetime: Fields, adapter: Fields
    var cycles: Int?, rated: Int?, full: Int?, design: Int?, nominal: Int?
    var volts: Double?, amps: Double?, temperature: Double?
    var inputVolts: Double?, inputAmps: Double?, measuredLoad: Double?
    var smc: Bool, lowPower: Bool, charging: Bool, charged: Bool
    var timeFull: Int?, timeEmpty: Int?, osTime: Int?, slow: Bool
    var level: Int { point.level }
    var ac: Bool { point.ac }
    var net: Double? { point.net }
    var displayPower: Double? = nil
    var draining: Bool { (displayPower ?? net ?? 0) < -0.25 }
    var filling: Bool { ac && ((displayPower ?? net).map { $0 > 0.25 } ?? charging) }
    var state: String {
        if !ac { return "On battery" }
        if draining { return "Draining on AC" }
        if filling { return slow ? "Slow charging" : "Charging" }
        return charged || level == 100 ? "Fully charged" : "Plugged in · idle"
    }
    var eta: Int? {
        if ac && !filling { return nil }
        let gauge = ac ? timeFull : timeEmpty
        if let gauge, (1..<1440).contains(gauge) { return gauge }
        guard let osTime, (1..<1440).contains(osTime), !(ac && osTime == 1200) else { return nil }
        return osTime
    }
    var etaText: String {
        if ac && !filling { return draining ? "Using battery" : "On AC power" }
        guard let eta else { return "Estimating…" }
        return minutesText(eta) + (ac ? " to full" : " left")
    }
    static func read() -> Snapshot? {
        guard let rr = Registry.readRegistryProperties() else { return nil }
        return decode(
            rr, source: Registry.source(), meter: readMeters(), now: Date().timeIntervalSince1970,
            lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }
    static func decode(_ rr: Registry.RegistryProperties, source ps: Fields, meter: Meter, now: Double, lowPower: Bool)
        -> Snapshot?
    {
        let d = rr.battery, b = d.dict("BatteryData")
        guard d["BatteryInstalled"] as? Bool != false,
            let level = ps.int("Current Capacity") ?? d.int("CurrentCapacity"), (0...100).contains(level)
        else { return nil }
        let ac =
            d["AppleRawExternalConnected"] as? Bool ?? d["ExternalConnected"] as? Bool
            ?? (ps["Power Source State"] as? String == "AC Power")
        let packs = rr.packs.map { $0.dict("BatteryData") }
        let pack = packs.first ?? [:], t = d.dict("PowerTelemetryData")
        var adapter = d.dict("AdapterDetails")
        if adapter.isEmpty { adapter = (d["AppleRawAdapterDetails"] as? [Fields])?.first ?? [:] }
        let v = valid(meter.volts, 5...30), a = valid(meter.amps, -30...30)
        let live = v != nil && a != nil
        let volts = live ? v : valid(d.num("Voltage", 1000), 5...30)
        let amps = live ? a : valid(d.num("InstantAmperage", 1000) ?? d.num("Amperage", 1000), -30...30)
        var net = volts.flatMap { volt in amps.map { volt * $0 } }
        if !live { net = valid(t.num("BatteryPower", 1000), -300...300) ?? net }
        let input = ac ? (valid(meter.input, 0.05...350) ?? valid(t.num("SystemPowerIn", 1000), 0...350)) : 0.0
        let measuredLoad = valid(meter.system, 0.01...350) ?? valid(t.num("SystemLoad", 1000), 0...350)
        if net == nil, let input, let measuredLoad { net = input - measuredLoad }
        let load = input.flatMap { w in net.flatMap { valid(w - $0, 0...350) } } ?? measuredLoad
        let point = Point(
            at: now, stamp: d.num("UpdateTime") ?? now, level: level, net: net, load: load, watts: input, ac: ac,
            mah: b.int("RemainingCapacity") ?? d.int("AppleRawCurrentCapacity"))
        let temp =
            d.num("Temperature", 100)
            ?? packs.compactMap { $0.num("Temperature", 100) ?? $0.num("VirtualTemperature", 100) }.max()
        return Snapshot(
            point: point, pack: pack, battery: b, lifetime: pack.dict("LifetimeData"), adapter: ac ? adapter : [:],
            cycles: d.int("CycleCount"), rated: d.int("DesignCycleCount9C"),
            full: b.int("FullChargeCapacity") ?? d.int("AppleRawMaxCapacity"),
            design: b.int("DesignCapacity") ?? d.int("DesignCapacity"),
            nominal: b.int("NominalChargeCapacity") ?? d.int("NominalChargeCapacity"),
            volts: volts, amps: amps, temperature: valid(temp, -30...100),
            inputVolts: ac ? t.num("SystemVoltageIn", 1000) : nil, inputAmps: ac ? t.num("SystemCurrentIn", 1000) : nil,
            measuredLoad: measuredLoad, smc: live, lowPower: lowPower,
            charging: ps["Is Charging"] as? Bool ?? d["IsCharging"] as? Bool ?? false,
            charged: d["FullyCharged"] as? Bool ?? false,
            timeFull: d.int("AvgTimeToFull"), timeEmpty: d.int("AvgTimeToEmpty"),
            osTime: ps.int(ac ? "Time to Full Charge" : "Time to Empty"),
            slow: (d.dict("ChargerData").int("SlowChargingReason") ?? 0) != 0)
    }
}

func trend(_ history: [Point], full: Int?) -> Double? {
    guard let last = history.last, let full, full > 0 else { return nil }
    var unique = [Point]()
    var prev = last
    for p in history.reversed() {
        if p.ac != last.ac || last.at - p.at > 900 || prev.at - p.at > 60 { break }
        if p.mah != nil && p.stamp != unique.last?.stamp && p.stamp <= p.at + 5 && p.at - p.stamp < 180 {
            unique.append(p)
        }
        prev = p
    }
    guard unique.count >= 3, let a = unique.first, let b = unique.last, a.stamp - b.stamp >= 100 else { return nil }
    let mean = unique.map { $0.stamp }.reduce(0, +) / Double(unique.count)
    var xy = 0.0, xx = 0.0
    for p in unique {
        let x = p.stamp - mean
        xy += x * Double(p.mah ?? 0)
        xx += x * x
    }
    return valid(xy / xx * 360000 / Double(full), -300...300)
}

func timeAverage(_ points: [Point], key: KeyPath<Point, Double?>) -> Double? {
    var total = 0.0, elapsed = 0.0
    for (a, b) in zip(points, points.dropFirst()) {
        let dt = b.at - a.at
        if dt > 0 && dt <= 45, let x = a[keyPath: key], let y = b[keyPath: key] {
            elapsed += dt
            total += dt * (x + y) / 2
        }
    }
    if elapsed > 0 { return total / elapsed }
    return points.last?[keyPath: key]
}
