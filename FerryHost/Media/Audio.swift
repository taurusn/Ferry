import CoreAudio
import Foundation
import FerryKit

/// Output volume and devices through Core Audio, after checking what each device exposes (PRD MED-2, MED-4).
enum Audio {
    static func defaultOutput() -> AudioDeviceID? {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id) == noErr, id != 0 else { return nil }
        return id
    }

    static func name(_ id: AudioDeviceID) -> String {
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName, mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &name) == noErr, let n = name else { return "Output" }
        return n.takeRetainedValue() as String
    }

    /// The elements that carry volume on this device: the main element, else channels 1 and 2.
    private static func volumeElements(_ id: AudioDeviceID) -> [AudioObjectPropertyElement] {
        if settable(id, kAudioDevicePropertyVolumeScalar, kAudioObjectPropertyElementMain) { return [kAudioObjectPropertyElementMain] }
        let channels = [AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)].filter { settable(id, kAudioDevicePropertyVolumeScalar, $0) }
        return channels
    }

    private static func settable(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: AudioObjectPropertyElement) -> Bool {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
        guard AudioObjectHasProperty(id, &addr) else { return false }
        var s: DarwinBoolean = false
        return AudioObjectIsPropertySettable(id, &addr, &s) == noErr && s.boolValue
    }

    private static func getFloat(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: AudioObjectPropertyElement) -> Float? {
        var v = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &v) == noErr else { return nil }
        return v
    }

    static func currentVolume() -> VolumeState {
        guard let id = defaultOutput() else { return VolumeState(level: nil, muted: nil, deviceName: "No output") }
        let elements = volumeElements(id)
        let levels = elements.compactMap { getFloat(id, kAudioDevicePropertyVolumeScalar, $0) }
        let level = levels.isEmpty ? nil : levels.reduce(0, +) / Float(levels.count)
        var muted: Bool?
        if settable(id, kAudioDevicePropertyMute, kAudioObjectPropertyElementMain) {
            var m = UInt32(0)
            var size = UInt32(MemoryLayout<UInt32>.size)
            var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput,
                                                  mElement: kAudioObjectPropertyElementMain)
            if AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &m) == noErr { muted = m != 0 }
        }
        return VolumeState(level: level, muted: muted, deviceName: name(id))
    }

    /// Sets the output level 0...1 on every volume element; fails when the device has none.
    static func setVolume(_ level: Float) -> Bool {
        guard let id = defaultOutput() else { return false }
        let elements = volumeElements(id)
        guard !elements.isEmpty else { return false }
        var v = Float32(min(max(level, 0), 1))
        for e in elements {
            var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar, mScope: kAudioDevicePropertyScopeOutput, mElement: e)
            AudioObjectSetPropertyData(id, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
        }
        if v > 0, currentVolume().muted == true { _ = setMuted(false) }
        return true
    }

    static func setMuted(_ muted: Bool) -> Bool {
        guard let id = defaultOutput(), settable(id, kAudioDevicePropertyMute, kAudioObjectPropertyElementMain) else { return false }
        var m = UInt32(muted ? 1 : 0)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput,
                                              mElement: kAudioObjectPropertyElementMain)
        return AudioObjectSetPropertyData(id, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &m) == noErr
    }

    static func outputDevices() -> [OutputDevice] {
        var size = UInt32(0)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &ids) == noErr else { return [] }
        let current = defaultOutput()
        return ids.filter(hasOutput).map { id in
            OutputDevice(id: id, name: name(id), isDefault: id == current, hasVolume: !volumeElements(id).isEmpty)
        }
    }

    private static func hasOutput(_ id: AudioDeviceID) -> Bool {
        var size = UInt32(0)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: kAudioDevicePropertyScopeOutput,
                                              mElement: kAudioObjectPropertyElementMain)
        return AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr && size > 0
    }

    static func setDefaultOutput(_ id: AudioDeviceID) -> Bool {
        var dev = id
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        return AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil,
                                          UInt32(MemoryLayout<AudioDeviceID>.size), &dev) == noErr
    }
}
