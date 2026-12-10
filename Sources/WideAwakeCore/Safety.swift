import Foundation

public struct PowerSnapshot: Equatable, Codable, Sendable {
    public var hasBattery: Bool
    public var batteryPercent: Int?
    public var onExternalPower: Bool
    public var isCharging: Bool
    public var lowPowerMode: Bool

    public init(hasBattery: Bool, batteryPercent: Int?, onExternalPower: Bool, isCharging: Bool, lowPowerMode: Bool = false) {
        self.hasBattery = hasBattery
        self.batteryPercent = batteryPercent
        self.onExternalPower = onExternalPower
        self.isCharging = isCharging
        self.lowPowerMode = lowPowerMode
    }

    public static let desktop = PowerSnapshot(hasBattery: false, batteryPercent: nil, onExternalPower: true, isCharging: false)

    var onBattery: Bool { hasBattery && !onExternalPower }
}

public struct SafetySettings: Codable, Equatable, Sendable {
    /// On battery at or below this level every session ends, so the Mac can sleep and keep your work. 0 turns it off.
    public var batteryFloorPercent: Int
    /// On battery at or below this level lid-closed mode pauses. 0 turns it off.
    public var lidBatteryFloorPercent: Int
    /// Lid-closed mode only while plugged in.
    public var lidRequiresPower: Bool
    /// Lid-closed mode pauses at or above this heat level. nil turns it off.
    public var lidThermalCutoff: ThermalLevel?

    public init(batteryFloorPercent: Int = 10, lidBatteryFloorPercent: Int = 20, lidRequiresPower: Bool = false, lidThermalCutoff: ThermalLevel? = .serious) {
        self.batteryFloorPercent = batteryFloorPercent
        self.lidBatteryFloorPercent = lidBatteryFloorPercent
        self.lidRequiresPower = lidRequiresPower
        self.lidThermalCutoff = lidThermalCutoff
    }

    public static let `default` = SafetySettings()
}

public struct SafetyVerdict: Equatable, Sendable {
    /// Set when every session must end now.
    public var endAll: SafetyReason?
    /// Set while lid-closed mode must stay off; sessions keep running without it.
    public var lidPaused: SafetyReason?

    public static let clear = SafetyVerdict(endAll: nil, lidPaused: nil)
}

/// Decides when to end sessions or pause lid-closed mode. Battery pauses release only after
/// the charge climbs `hysteresis` points above the floor (or the Mac is plugged in), so the
/// lid mode does not flap on and off around the threshold.
public struct SafetyMonitor: Sendable {
    public var settings: SafetySettings
    public var hysteresis: Int = 3
    private var lidBatteryPaused = false

    public init(settings: SafetySettings = .default) {
        self.settings = settings
    }

    public mutating func evaluate(power: PowerSnapshot, thermal: ThermalLevel) -> SafetyVerdict {
        var verdict = SafetyVerdict.clear

        if power.onBattery, let percent = power.batteryPercent,
           settings.batteryFloorPercent > 0, percent <= settings.batteryFloorPercent {
            verdict.endAll = .batteryFloor(percent: percent)
        }

        if settings.lidRequiresPower, power.onBattery {
            verdict.lidPaused = .lidNeedsPower
        } else if let cutoff = settings.lidThermalCutoff, thermal >= cutoff {
            verdict.lidPaused = .thermal(thermal)
        }

        if power.onBattery, let percent = power.batteryPercent, settings.lidBatteryFloorPercent > 0 {
            let floor = settings.lidBatteryFloorPercent
            if percent <= floor || (lidBatteryPaused && percent < floor + hysteresis) {
                lidBatteryPaused = true
                if verdict.lidPaused == nil { verdict.lidPaused = .lidBatteryFloor(percent: percent) }
            } else {
                lidBatteryPaused = false
            }
        } else {
            lidBatteryPaused = false
        }
        return verdict
    }
}
