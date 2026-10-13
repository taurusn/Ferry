import AppKit
import IOKit.ps
import IOKit.pwr_mgt
import FerryKit

/// Facts about this Mac for the welcome message and system status.
enum SystemInfo {
    static var model: String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var buf = [CChar](repeating: 0, count: max(size, 1))
        sysctlbyname("hw.model", &buf, &size, nil, 0)
        let id = String(decoding: buf.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self)
        if id.hasPrefix("Mac") && hasBattery { return "MacBook" }
        return id.isEmpty ? "Mac" : id
    }

    static var osVersion: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(v.majorVersion).\(v.minorVersion)" + (v.patchVersion > 0 ? ".\(v.patchVersion)" : "")
    }

    static var hasBattery: Bool { battery() != nil }

    /// Battery percent and charging state, nil on Macs without a battery.
    static func battery() -> (percent: Int, charging: Bool, onPower: Bool)? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType,
                  let cur = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            let charging = d[kIOPSIsChargingKey] as? Bool ?? false
            let onPower = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            return (cur * 100 / max, charging, onPower)
        }
        return nil
    }

    static var onPower: Bool {
        guard let b = battery() else { return true }
        return b.onPower
    }

    /// One entry per picture the Mac shows: a display that mirrors another is left out. Main thread only.
    @MainActor static func displays() -> [DisplayInfo] {
        NSScreen.screens.compactMap { screen in
            guard let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            let id = CGDirectDisplayID(n.uint32Value)
            guard CGDisplayMirrorsDisplay(id) == kCGNullDirectDisplay else { return nil }
            let b = CGDisplayBounds(id)
            return DisplayInfo(id: id, name: screen.localizedName, x: b.minX, y: b.minY, width: b.width, height: b.height,
                               scale: screen.backingScaleFactor, isMain: CGDisplayIsMain(id) != 0)
        }
    }

    static var hasBuiltInDisplay: Bool {
        NSScreen.screens.contains { s in
            guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
            return CGDisplayIsBuiltin(CGDirectDisplayID(n.uint32Value)) != 0
        }
    }

    static func capabilities() -> Capabilities {
        Capabilities(canPostEvents: CGPreflightPostEventAccess(), canReadAccessibility: AXIsProcessTrusted(),
                     canCaptureScreen: CGPreflightScreenCaptureAccess(), volumeAvailable: Audio.currentVolume().level != nil,
                     brightnessAvailable: hasBuiltInDisplay, hasBattery: hasBattery)
    }
}

/// Keeps the Mac from idling to sleep while a switch or a session needs it (PRD SYS-4, INT-5).
final class KeepAwake: @unchecked Sendable {
    private let lock = NSLock()
    private var assertion: IOPMAssertionID = 0
    private var reasons: Set<String> = []

    var isOn: Bool { lock.withLock { !reasons.isEmpty } }

    func set(_ on: Bool, reason: String) {
        lock.withLock {
            if on { reasons.insert(reason) } else { reasons.remove(reason) }
            if !reasons.isEmpty, assertion == 0 {
                IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                                            IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                            "Ferry: a phone asked to keep this Mac awake" as CFString, &assertion)
            } else if reasons.isEmpty, assertion != 0 {
                IOPMAssertionRelease(assertion)
                assertion = 0
            }
        }
    }
}
