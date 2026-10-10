// Ferry screen spike: ScreenCaptureKit -> VideoToolbox encode -> VideoToolbox decode, measured.
// Throwaway. Never writes a frame, screenshot or bitstream to disk; it prints numbers only.
// Build: ./build.sh   Run: build/screenspike <mode>   (modes listed in main below)

@preconcurrency import ScreenCaptureKit
@preconcurrency import VideoToolbox
@preconcurrency import CoreMedia
@preconcurrency import CoreVideo
import Foundation

// MARK: - Time, stats, small utilities

let timebase: mach_timebase_info_data_t = {
    var t = mach_timebase_info_data_t()
    mach_timebase_info(&t)
    return t
}()

@inline(__always) func now() -> UInt64 { mach_absolute_time() }

/// Milliseconds from a to b (negative if b is before a).
func msBetween(_ a: UInt64, _ b: UInt64) -> Double {
    Double(Int64(bitPattern: b &- a)) * Double(timebase.numer) / Double(timebase.denom) / 1_000_000
}

func ticks(ms: Double) -> UInt64 {
    UInt64(ms * 1_000_000 * Double(timebase.denom) / Double(timebase.numer))
}

struct Box<T>: @unchecked Sendable { let v: T }

final class Locked<T>: @unchecked Sendable {
    private var value: T
    private let lock = NSLock()
    init(_ v: T) { value = v }
    @discardableResult func with<R>(_ f: (inout T) -> R) -> R {
        lock.lock(); defer { lock.unlock() }
        return f(&value)
    }
}

final class Log: @unchecked Sendable {
    private let lines = Locked<[String]>([])
    func callAsFunction(_ s: String) {
        print(s); fflush(stdout)
        lines.with { $0.append(s) }
    }
    func dump(to path: String) {
        let text = lines.with { $0.joined(separator: "\n") } + "\n"
        try? text.write(toFile: path, atomically: true, encoding: .utf8)
    }
}
let log = Log()

struct SpikeError: Error, CustomStringConvertible {
    let description: String
    init(_ s: String) { description = s }
}

struct Dist: CustomStringConvertible {
    let n: Int, min: Double, p50: Double, p95: Double, p99: Double, max: Double, mean: Double
    init?(_ xs: [Double]) {
        guard !xs.isEmpty else { return nil }
        let s = xs.sorted()
        func q(_ p: Double) -> Double { s[Swift.min(s.count - 1, Int((Double(s.count - 1) * p).rounded()))] }
        n = s.count; min = s[0]; p50 = q(0.5); p95 = q(0.95); p99 = q(0.99); max = s[s.count - 1]
        mean = s.reduce(0, +) / Double(s.count)
    }
    var description: String {
        String(format: "n=%d min=%.2f p50=%.2f p95=%.2f p99=%.2f max=%.2f mean=%.2f", n, min, p50, p95, p99, max, mean)
    }
}
func dist(_ xs: [Double]) -> String { Dist(xs)?.description ?? "n=0" }

func fourcc(_ c: UInt32) -> String {
    let b = [UInt8((c >> 24) & 0xFF), UInt8((c >> 16) & 0xFF), UInt8((c >> 8) & 0xFF), UInt8(c & 0xFF)]
    return String(bytes: b, encoding: .ascii) ?? "\(c)"
}

func fmtRect(_ r: CGRect?) -> String {
    guard let r else { return "nil" }
    return String(format: "(%.0f,%.0f %.0fx%.0f)", r.origin.x, r.origin.y, r.width, r.height)
}

func close(_ a: CGRect, _ b: CGRect, tol: CGFloat = 1.5) -> Bool {
    abs(a.minX - b.minX) <= tol && abs(a.minY - b.minY) <= tol && abs(a.width - b.width) <= tol && abs(a.height - b.height) <= tol
}

struct SplitMix {
    var s: UInt64
    mutating func next() -> UInt64 {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

func copyProp(_ s: VTSession, _ k: CFString) -> String {
    var v: CFTypeRef?
    let st = withUnsafeMutablePointer(to: &v) { VTSessionCopyProperty(s, key: k, allocator: nil, valueOut: UnsafeMutableRawPointer($0)) }
    if st != noErr { return "unsupported(\(st))" }
    guard let v else { return "nil" }
    return "\(v)".replacingOccurrences(of: "\n", with: " ")
}

// MARK: - Parameter sets and NAL helpers

let H264 = kCMVideoCodecType_H264
let HEVC = kCMVideoCodecType_HEVC

func parameterSets(_ fd: CMFormatDescription, codec: CMVideoCodecType) -> (sets: [Data], nalLen: Int32) {
    var count = 0
    var nalLen: Int32 = 0
    var sets: [Data] = []
    if codec == H264 {
        CMVideoFormatDescriptionGetH264ParameterSetAtIndex(fd, parameterSetIndex: 0, parameterSetPointerOut: nil,
            parameterSetSizeOut: nil, parameterSetCountOut: &count, nalUnitHeaderLengthOut: &nalLen)
        for i in 0..<count {
            var p: UnsafePointer<UInt8>?
            var n = 0
            CMVideoFormatDescriptionGetH264ParameterSetAtIndex(fd, parameterSetIndex: i, parameterSetPointerOut: &p,
                parameterSetSizeOut: &n, parameterSetCountOut: nil, nalUnitHeaderLengthOut: nil)
            if let p { sets.append(Data(bytes: p, count: n)) }
        }
    } else {
        CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(fd, parameterSetIndex: 0, parameterSetPointerOut: nil,
            parameterSetSizeOut: nil, parameterSetCountOut: &count, nalUnitHeaderLengthOut: &nalLen)
        for i in 0..<count {
            var p: UnsafePointer<UInt8>?
            var n = 0
            CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(fd, parameterSetIndex: i, parameterSetPointerOut: &p,
                parameterSetSizeOut: &n, parameterSetCountOut: nil, nalUnitHeaderLengthOut: nil)
            if let p { sets.append(Data(bytes: p, count: n)) }
        }
    }
    return (sets, nalLen)
}

/// What the phone does: build a format description from raw parameter set NAL units alone.
func formatDescription(fromParameterSets sets: [Data], codec: CMVideoCodecType) -> (CMFormatDescription?, OSStatus) {
    let bufs: [UnsafeMutablePointer<UInt8>] = sets.map { d in
        let p = UnsafeMutablePointer<UInt8>.allocate(capacity: max(d.count, 1))
        d.copyBytes(to: p, count: d.count)
        return p
    }
    defer { bufs.forEach { $0.deallocate() } }
    let ptrs: [UnsafePointer<UInt8>] = bufs.map { UnsafePointer($0) }
    let sizes = sets.map { $0.count }
    var fd: CMFormatDescription?
    let st: OSStatus
    if codec == H264 {
        st = CMVideoFormatDescriptionCreateFromH264ParameterSets(allocator: kCFAllocatorDefault, parameterSetCount: sets.count,
            parameterSetPointers: ptrs, parameterSetSizes: sizes, nalUnitHeaderLength: 4, formatDescriptionOut: &fd)
    } else {
        st = CMVideoFormatDescriptionCreateFromHEVCParameterSets(allocator: kCFAllocatorDefault, parameterSetCount: sets.count,
            parameterSetPointers: ptrs, parameterSetSizes: sizes, nalUnitHeaderLength: 4, extensions: nil, formatDescriptionOut: &fd)
    }
    return (fd, st)
}

func nalType(_ first: UInt8, codec: CMVideoCodecType) -> Int {
    codec == H264 ? Int(first & 0x1F) : Int((first >> 1) & 0x3F)
}

/// NAL unit types inside a 4-byte length-prefixed (AVCC / HVCC) sample.
func nalTypes(_ data: Data, codec: CMVideoCodecType) -> [Int] {
    var types: [Int] = []
    data.withUnsafeBytes { raw in
        let b = raw.bindMemory(to: UInt8.self)
        var i = 0
        while i + 4 <= b.count {
            let len = Int(b[i]) << 24 | Int(b[i + 1]) << 16 | Int(b[i + 2]) << 8 | Int(b[i + 3])
            i += 4
            guard len > 0, i + len <= b.count else { types.append(-1); break }
            types.append(nalType(b[i], codec: codec))
            i += len
        }
    }
    return types
}

func stripEmulationPrevention(_ d: Data) -> [UInt8] {
    var out: [UInt8] = []
    var zeros = 0
    for x in d {
        if zeros >= 2 && x == 3 { zeros = 0; continue }
        out.append(x)
        zeros = (x == 0) ? zeros + 1 : 0
    }
    return out
}

func describeParameterSets(_ sets: [Data], codec: CMVideoCodecType) -> String {
    var parts: [String] = []
    for s in sets {
        guard let first = s.first else { continue }
        let t = nalType(first, codec: codec)
        if codec == H264 {
            let names = [7: "SPS", 8: "PPS"]
            var desc = "\(names[t] ?? "nal\(t)")(\(s.count)B)"
            if t == 7, s.count >= 4 {
                let b = [UInt8](s)
                let profile = Int(b[1]), cons = Int(b[2]), level = Int(b[3])
                var pname = "profile_idc=\(profile)"
                switch profile {
                case 66: pname = (cons & 0x40) != 0 ? "Constrained Baseline" : "Baseline"
                case 77: pname = "Main"
                case 100: pname = (cons & 0x0C) == 0x0C ? "Constrained High" : ((cons & 0x08) != 0 ? "Progressive High" : "High")
                default: break
                }
                desc += String(format: " %@ (profile_idc=%d constraint=0x%02X) level=%.1f", pname, profile, cons, Double(level) / 10)
            }
            parts.append(desc)
        } else {
            let names = [32: "VPS", 33: "SPS", 34: "PPS", 39: "SEI"]
            var desc = "\(names[t] ?? "nal\(t)")(\(s.count)B)"
            if t == 33 {
                let b = stripEmulationPrevention(s)
                if b.count > 14 {
                    let maxSubLayers = Int((b[2] >> 1) & 0x07) + 1
                    let tier = Int((b[3] >> 5) & 1)
                    let profile = Int(b[3] & 0x1F)
                    let level = Int(b[14])
                    let pname = [1: "Main", 2: "Main10", 3: "MainStillPicture", 4: "RExt"][profile] ?? "profile_idc=\(profile)"
                    desc += String(format: " %@ tier=%@ level=%.1f max_sub_layers=%d", pname, tier == 0 ? "Main" : "High", Double(level) / 30, maxSubLayers)
                }
            }
            parts.append(desc)
        }
    }
    return parts.joined(separator: ", ")
}

// MARK: - Encoder

struct EncConfig: Sendable {
    var name: String
    var codec: CMVideoCodecType
    var profile: String?
    var lowLatency = true
    var prioritizeSpeed = false
    var bitrate = 8_000_000
    var fps = 60
    var width: Int32 = 1920
    var height: Int32 = 1080
    var requireHW: Bool? = nil   // true: RequireHardwareAcceleratedVideoEncoder; false: EnableHardwareAcceleratedVideoEncoder=false
    var tagColor = false         // set BT.709 colour properties on the session
}

func cpuMs() -> Double {
    var ru = rusage()
    getrusage(RUSAGE_SELF, &ru)
    return Double(ru.ru_utime.tv_sec + ru.ru_stime.tv_sec) * 1000 + Double(ru.ru_utime.tv_usec + ru.ru_stime.tv_usec) / 1000
}

let h264LL = EncConfig(name: "H.264 High LLRC", codec: H264, profile: kVTProfileLevel_H264_High_AutoLevel as String)
let hevcLL = EncConfig(name: "HEVC Main LLRC", codec: HEVC, profile: kVTProfileLevel_HEVC_Main_AutoLevel as String)

struct EncRec: Sendable {
    var origin: UInt64      // capture displayTime, or synthetic frame-ready time
    var delivered: UInt64   // SCStream callback time (same as origin for synthetic)
    var submit: UInt64
    var out: UInt64 = 0
    var size = 0
    var key = false
    var forced = false
    var dependedOn = true
    var status: OSStatus = 0
    var dropped = false
    var nals: [Int] = []
}

struct WireFrame: Sendable {
    let index: Int
    let key: Bool
    let params: [Data]?   // parameter sets travel with every keyframe
    let payload: Data     // 4-byte length-prefixed NAL units, exactly as the encoder produced them
    let ptsValue: Int64
    let ptsScale: Int32
    let encOut: UInt64
}

final class Encoder: @unchecked Sendable {
    let cfg: EncConfig
    let session: VTCompressionSession
    let setup: [String]
    let recs = Locked<[Int: EncRec]>([:])
    let lastParams = Locked<[Data]>([])
    let paramSetChanges = Locked<Int>(0)
    let firstFD = Locked<Box<CMFormatDescription>?>(nil)
    let paramDesc = Locked<String>("")
    nonisolated(unsafe) var sink: (@Sendable (WireFrame) -> Void)?

    init(_ cfg: EncConfig, quiet: Bool = false) throws {
        self.cfg = cfg
        var lines: [String] = []
        var spec: [CFString: Any] = [:]
        if cfg.lowLatency { spec[kVTVideoEncoderSpecification_EnableLowLatencyRateControl] = kCFBooleanTrue }
        if cfg.requireHW == true { spec[kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder] = kCFBooleanTrue }
        if cfg.requireHW == false { spec[kVTVideoEncoderSpecification_EnableHardwareAcceleratedVideoEncoder] = kCFBooleanFalse }
        let src: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            kCVPixelBufferWidthKey: Int(cfg.width), kCVPixelBufferHeightKey: Int(cfg.height),
            kCVPixelBufferIOSurfacePropertiesKey: [String: Any]()]
        var out: VTCompressionSession?
        let st = VTCompressionSessionCreate(allocator: nil, width: cfg.width, height: cfg.height, codecType: cfg.codec,
            encoderSpecification: spec as CFDictionary, imageBufferAttributes: src as CFDictionary,
            compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &out)
        guard st == noErr, let s = out else { throw SpikeError("VTCompressionSessionCreate(\(cfg.name)) failed: \(st)") }
        lines.append("VTCompressionSessionCreate \(fourcc(cfg.codec)) \(cfg.width)x\(cfg.height) lowLatencyRC=\(cfg.lowLatency) hwSpec=\(cfg.requireHW.map { $0 ? "require" : "disabled" } ?? "default") -> ok")
        func set(_ k: CFString, _ v: CFTypeRef, _ label: String) {
            let r = VTSessionSetProperty(s, key: k, value: v)
            lines.append("  set \(label) -> \(r == noErr ? "ok" : "ERROR \(r)")")
        }
        set(kVTCompressionPropertyKey_RealTime, kCFBooleanTrue, "RealTime=true")
        set(kVTCompressionPropertyKey_AllowFrameReordering, kCFBooleanFalse, "AllowFrameReordering=false")
        if let p = cfg.profile { set(kVTCompressionPropertyKey_ProfileLevel, p as CFString, "ProfileLevel=\(p)") }
        set(kVTCompressionPropertyKey_AverageBitRate, NSNumber(value: cfg.bitrate), "AverageBitRate=\(cfg.bitrate)")
        set(kVTCompressionPropertyKey_ExpectedFrameRate, NSNumber(value: cfg.fps), "ExpectedFrameRate=\(cfg.fps)")
        set(kVTCompressionPropertyKey_MaxKeyFrameInterval, NSNumber(value: 36_000), "MaxKeyFrameInterval=36000")
        set(kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration, NSNumber(value: 600), "MaxKeyFrameIntervalDuration=600")
        if cfg.prioritizeSpeed {
            set(kVTCompressionPropertyKey_PrioritizeEncodingSpeedOverQuality, kCFBooleanTrue, "PrioritizeEncodingSpeedOverQuality=true")
        }
        if cfg.tagColor {
            set(kVTCompressionPropertyKey_ColorPrimaries, kCVImageBufferColorPrimaries_ITU_R_709_2, "ColorPrimaries=709")
            set(kVTCompressionPropertyKey_TransferFunction, kCVImageBufferTransferFunction_ITU_R_709_2, "TransferFunction=709")
            set(kVTCompressionPropertyKey_YCbCrMatrix, kCVImageBufferYCbCrMatrix_ITU_R_709_2, "YCbCrMatrix=709")
        }
        let pr = VTCompressionSessionPrepareToEncodeFrames(s)
        lines.append("  PrepareToEncodeFrames -> \(pr)")
        let readback: [(String, CFString)] = [
            ("UsingHardwareAcceleratedVideoEncoder", kVTCompressionPropertyKey_UsingHardwareAcceleratedVideoEncoder),
            ("EncoderID", kVTCompressionPropertyKey_EncoderID),
            ("ProfileLevel", kVTCompressionPropertyKey_ProfileLevel),
            ("RealTime", kVTCompressionPropertyKey_RealTime),
            ("AllowFrameReordering", kVTCompressionPropertyKey_AllowFrameReordering),
            ("AverageBitRate", kVTCompressionPropertyKey_AverageBitRate),
            ("MaxKeyFrameInterval", kVTCompressionPropertyKey_MaxKeyFrameInterval),
            ("MaxFrameDelayCount", kVTCompressionPropertyKey_MaxFrameDelayCount),
            ("BaseLayerFrameRateFraction", kVTCompressionPropertyKey_BaseLayerFrameRateFraction),
            ("PrioritizeEncodingSpeedOverQuality", kVTCompressionPropertyKey_PrioritizeEncodingSpeedOverQuality),
        ]
        for (label, k) in readback { lines.append("  get \(label) = \(copyProp(s, k))") }
        session = s
        setup = lines
    }

    func encode(_ pb: CVPixelBuffer, pts: CMTime, index: Int, origin: UInt64, delivered: UInt64, forceKey: Bool) {
        let props: CFDictionary? = forceKey ? [kVTEncodeFrameOptionKey_ForceKeyFrame: kCFBooleanTrue!] as CFDictionary : nil
        let t = now()
        recs.with { $0[index] = EncRec(origin: origin, delivered: delivered, submit: t, forced: forceKey) }
        let st = VTCompressionSessionEncodeFrame(session, imageBuffer: pb, presentationTimeStamp: pts, duration: .invalid,
                                                 frameProperties: props, infoFlagsOut: nil) { [self] status, flags, sb in
            self.output(index: index, status: status, flags: flags, sb: sb)
        }
        if st != noErr { recs.with { $0[index]?.status = st } }
    }

    private func output(index: Int, status: OSStatus, flags: VTEncodeInfoFlags, sb: CMSampleBuffer?) {
        let t = now()
        guard status == noErr, let sb else {
            recs.with { $0[index]?.status = status; $0[index]?.dropped = flags.contains(.frameDropped); $0[index]?.out = t }
            return
        }
        let size = CMSampleBufferGetTotalSampleSize(sb)
        var key = true
        var dependedOn = true
        if let arr = CMSampleBufferGetSampleAttachmentsArray(sb, createIfNecessary: false) as? [[CFString: Any]], let a = arr.first {
            key = !((a[kCMSampleAttachmentKey_NotSync] as? Bool) ?? false)
            dependedOn = (a[kCMSampleAttachmentKey_IsDependedOnByOthers] as? Bool) ?? true
        }
        var params: [Data]? = nil
        if key, let fd = CMSampleBufferGetFormatDescription(sb) {
            let ps = parameterSets(fd, codec: cfg.codec).sets
            params = ps
            let changed = lastParams.with { last -> Bool in
                let c = !last.isEmpty && last != ps
                last = ps
                return c
            }
            if changed { paramSetChanges.with { $0 += 1 } }
            firstFD.with { if $0 == nil { $0 = Box(v: fd) } }
            paramDesc.with { if $0.isEmpty { $0 = describeParameterSets(ps, codec: cfg.codec) } }
        }
        var payload = Data()
        if let bb = CMSampleBufferGetDataBuffer(sb) {
            let len = CMBlockBufferGetDataLength(bb)
            payload = Data(count: len)
            payload.withUnsafeMutableBytes { _ = CMBlockBufferCopyDataBytes(bb, atOffset: 0, dataLength: len, destination: $0.baseAddress!) }
        }
        let nals = nalTypes(payload, codec: cfg.codec)
        recs.with { r in
            r[index]?.out = t; r[index]?.size = size; r[index]?.key = key
            r[index]?.dependedOn = dependedOn; r[index]?.nals = nals
        }
        let pts = CMSampleBufferGetPresentationTimeStamp(sb)
        sink?(WireFrame(index: index, key: key, params: params, payload: payload, ptsValue: pts.value, ptsScale: pts.timescale, encOut: t))
    }

    func finish() {
        VTCompressionSessionCompleteFrames(session, untilPresentationTimeStamp: .invalid)
    }

    func invalidate() { VTCompressionSessionInvalidate(session) }

    /// Returns summary lines; durationS is the wall time frames were submitted over.
    func summary(durationS: Double) -> [String] {
        let all = recs.with { $0 }.values.sorted { $0.submit < $1.submit }
        let ok = all.filter { $0.status == noErr && $0.out != 0 && $0.size > 0 }
        let errors = all.filter { $0.status != noErr }
        let dropped = all.filter { $0.dropped }.count
        let lat = ok.map { msBetween($0.submit, $0.out) }
        let keys = ok.filter { $0.key }
        let pf = ok.filter { !$0.key }
        let unrequested = keys.filter { !$0.forced }.count
        let forcedNotKey = ok.filter { $0.forced && !$0.key }.count
        let nonRef = ok.filter { !$0.dependedOn }.count
        let bytes = ok.reduce(0) { $0 + $1.size }
        var keyNals: [Int: Int] = [:], pNals: [Int: Int] = [:]
        for r in keys { for n in r.nals { keyNals[n, default: 0] += 1 } }
        for r in pf { for n in r.nals { pNals[n, default: 0] += 1 } }
        var lines: [String] = []
        lines.append("encoder[\(cfg.name)]: submitted=\(all.count) ok=\(ok.count) errors=\(errors.count)\(errors.first.map { " (first status \($0.status))" } ?? "") dropped=\(dropped)")
        lines.append("  encode latency ms (submit -> output callback): \(dist(lat))")
        lines.append("  keyframes=\(keys.count) (unrequested=\(unrequested), forced-but-not-key=\(forcedNotKey)) sizes kB: \(dist(keys.map { Double($0.size) / 1000 }))")
        lines.append("  P-frames=\(pf.count) sizes kB: \(dist(pf.map { Double($0.size) / 1000 }))")
        lines.append(String(format: "  bytes=%d avg bitrate over %.1fs = %.2f Mbps; frames not depended on by others=%d; parameter-set changes=%d",
                            bytes, durationS, Double(bytes) * 8 / durationS / 1e6, nonRef, paramSetChanges.with { $0 }))
        lines.append("  NAL types in keyframe samples: \(keyNals.sorted { $0.key < $1.key }); in P samples: \(pNals.sorted { $0.key < $1.key })")
        lines.append("  parameter sets: \(paramDesc.with { $0 })")
        return lines
    }
}

// MARK: - Receiver (what the phone does)

struct DecRec: Sendable {
    var submit: UInt64
    var out: UInt64 = 0
    var status: OSStatus = 0
    var w = 0
    var h = 0
}

func makeSampleBuffer(_ f: WireFrame, fd: CMFormatDescription) -> CMSampleBuffer? {
    let n = f.payload.count
    var bbOut: CMBlockBuffer?
    guard CMBlockBufferCreateWithMemoryBlock(allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: n,
            blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0, dataLength: n,
            flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &bbOut) == noErr, let bb = bbOut else { return nil }
    f.payload.withUnsafeBytes { _ = CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: bb, offsetIntoDestination: 0, dataLength: n) }
    var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: CMTime(value: f.ptsValue, timescale: f.ptsScale), decodeTimeStamp: .invalid)
    var size = n
    var sbOut: CMSampleBuffer?
    guard CMSampleBufferCreateReady(allocator: kCFAllocatorDefault, dataBuffer: bb, formatDescription: fd, sampleCount: 1,
            sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 1, sampleSizeArray: &size,
            sampleBufferOut: &sbOut) == noErr, let sb = sbOut else { return nil }
    if !f.key, let arr = CMSampleBufferGetSampleAttachmentsArray(sb, createIfNecessary: true), CFArrayGetCount(arr) > 0 {
        let dict = unsafeBitCast(CFArrayGetValueAtIndex(arr, 0), to: CFMutableDictionary.self)
        CFDictionarySetValue(dict, Unmanaged.passUnretained(kCMSampleAttachmentKey_NotSync).toOpaque(),
                             Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
    }
    return sb
}

final class Receiver: @unchecked Sendable {
    let codec: CMVideoCodecType
    let name: String
    let queue: DispatchQueue
    let requireKey: Bool
    private var fd: CMFormatDescription?
    private var session: VTDecompressionSession?
    private var params: [Data] = []
    private var haveKey = false
    let recs = Locked<[Int: DecRec]>([:])
    let notes = Locked<[String]>([])
    let skippedBeforeKey = Locked<Int>(0)
    let sessionsCreated = Locked<Int>(0)
    let fdRebuilds = Locked<Int>(0)
    nonisolated(unsafe) var onDecoded: (@Sendable (Int, CVPixelBuffer) -> Void)?

    init(codec: CMVideoCodecType, name: String, requireKey: Bool = true) {
        self.codec = codec
        self.name = name
        self.requireKey = requireKey
        queue = DispatchQueue(label: "rx.\(name)", qos: .userInteractive)
    }

    func note(_ s: String) { notes.with { $0.append(s) } }

    func receive(_ f: WireFrame) { queue.async { self.handle(f) } }

    var currentFD: CMFormatDescription? { fd }

    /// Runs on `queue` in streaming runs, or directly in offline tests.
    func handle(_ f: WireFrame, seedParams: [Data]? = nil) {
        if let ps = f.params ?? (fd == nil ? seedParams : nil), ps != params {
            let (newFD, st) = formatDescription(fromParameterSets: ps, codec: codec)
            guard st == noErr, let newFD else { note("CMVideoFormatDescriptionCreateFrom\(codec == H264 ? "H264" : "HEVC")ParameterSets failed: \(st)"); return }
            fdRebuilds.with { $0 += 1 }
            params = ps
            if let s = session, VTDecompressionSessionCanAcceptFormatDescription(s, formatDescription: newFD) {
                // same session continues
            } else {
                if let s = session { VTDecompressionSessionWaitForAsynchronousFrames(s); VTDecompressionSessionInvalidate(s) }
                createSession(newFD)
            }
            fd = newFD
        }
        if f.key { haveKey = true }
        if requireKey && !haveKey { skippedBeforeKey.with { $0 += 1 }; return }
        guard let fd, let session else { return }
        guard let sb = makeSampleBuffer(f, fd: fd) else { note("sample buffer build failed for frame \(f.index)"); return }
        let index = f.index
        let t = now()
        recs.with { $0[index] = DecRec(submit: t) }
        let st = VTDecompressionSessionDecodeFrame(session, sampleBuffer: sb, flags: [._EnableAsynchronousDecompression],
                                                   infoFlagsOut: nil) { [self] status, _, image, _, _ in
            let t2 = now()
            var w = 0, h = 0
            if let image { w = CVPixelBufferGetWidth(image); h = CVPixelBufferGetHeight(image) }
            self.recs.with { $0[index]?.out = t2; $0[index]?.status = status; $0[index]?.w = w; $0[index]?.h = h }
            if status == noErr, let image { self.onDecoded?(index, image) }
        }
        if st != noErr { recs.with { $0[index]?.status = st; $0[index]?.out = now() } }
    }

    private func createSession(_ fd: CMFormatDescription) {
        let attrs: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            kCVPixelBufferIOSurfacePropertiesKey: [String: Any]()]
        let spec: [CFString: Any] = [kVTVideoDecoderSpecification_EnableHardwareAcceleratedVideoDecoder: kCFBooleanTrue!]
        var s: VTDecompressionSession?
        let st = VTDecompressionSessionCreate(allocator: nil, formatDescription: fd, decoderSpecification: spec as CFDictionary,
                                              imageBufferAttributes: attrs as CFDictionary, outputCallback: nil, decompressionSessionOut: &s)
        guard st == noErr, let s else { note("VTDecompressionSessionCreate failed: \(st)"); return }
        let r = VTSessionSetProperty(s, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
        note("VTDecompressionSessionCreate ok; set RealTime=true -> \(r == noErr ? "ok" : "\(r)"); UsingHardwareAcceleratedVideoDecoder=\(copyProp(s, kVTDecompressionPropertyKey_UsingHardwareAcceleratedVideoDecoder))")
        session = s
        sessionsCreated.with { $0 += 1 }
    }

    func drain() {
        queue.sync {}
        if let s = session { VTDecompressionSessionWaitForAsynchronousFrames(s) }
    }

    func drainSync() { if let s = session { VTDecompressionSessionWaitForAsynchronousFrames(s) } }

    func invalidate() { if let s = session { VTDecompressionSessionInvalidate(s) } }

    func summary() -> [String] {
        let all = recs.with { $0 }.values
        let ok = all.filter { $0.status == noErr && $0.out != 0 }
        let bad = all.filter { $0.status != noErr }
        let sizes = Set(ok.map { "\($0.w)x\($0.h)" })
        var lines = ["decoder[\(name)]: decoded ok=\(ok.count) errors=\(bad.count)\(bad.first.map { " (first status \($0.status))" } ?? "") skippedBeforeKey=\(skippedBeforeKey.with { $0 }) sessions=\(sessionsCreated.with { $0 }) formatDescriptionsBuiltFromParameterSets=\(fdRebuilds.with { $0 }) outputSizes=\(sizes.sorted())"]
        lines.append("  decode latency ms (submit -> output handler): \(dist(ok.map { msBetween($0.submit, $0.out) }))")
        for n in notes.with({ $0 }) { lines.append("  note: \(n)") }
        return lines
    }
}

// MARK: - Synthetic frames

enum Pattern: String, Sendable { case gradient, scroll }

final class Synth: @unchecked Sendable {
    static let W = 1920, H = 1080
    let pattern: Pattern
    private var yRow = [UInt8](repeating: 0, count: 1024 + 1920)
    private var cRow = [UInt8](repeating: 0, count: 512 + 960)
    private let texH = 4320
    private var texY: [UInt8] = []
    private var texUV: [UInt8] = []

    init(_ p: Pattern) {
        pattern = p
        for k in 0..<yRow.count { let v = k & 1023; let tri = v < 512 ? v : 1023 - v; yRow[k] = UInt8(16 + tri * 219 / 511) }
        for k in 0..<cRow.count { let v = k & 511; let tri = v < 256 ? v : 511 - v; cRow[k] = UInt8(16 + tri * 224 / 255) }
        if p == .scroll { buildTexture() }
    }

    /// Text-like page: dark 1-2 px strokes in 7x11 glyph cells on white, 18 px lines, some coloured lines and picture blocks.
    private func buildTexture() {
        let W = Synth.W
        texY = [UInt8](repeating: 235, count: W * texH)
        texUV = [UInt8](repeating: 128, count: W * texH / 2)
        var rng = SplitMix(s: 42)
        var y = 8
        while y + 14 < texH {
            var x = 16 + Int(rng.next() % 40)
            let lineEnd = W - 16 - Int(rng.next() % 600)
            let coloured = rng.next() % 9 == 0
            let ink: UInt8 = coloured ? 90 : 30
            while x + 7 < lineEnd {
                let word = 2 + Int(rng.next() % 9)
                for _ in 0..<word where x + 7 < lineEnd {
                    let strokes = 2 + Int(rng.next() % 3)
                    for _ in 0..<strokes {
                        if rng.next() & 1 == 0 {
                            let sx = x + Int(rng.next() % 6), sy = y + Int(rng.next() % 4), len = 5 + Int(rng.next() % 7)
                            for yy in sy..<min(sy + len, y + 11) { texY[yy * W + sx] = ink }
                        } else {
                            let sy = y + Int(rng.next() % 11), sx = x + Int(rng.next() % 3), len = 3 + Int(rng.next() % 4)
                            for xx in sx..<min(sx + len, x + 7) { texY[sy * W + xx] = ink }
                        }
                    }
                    if coloured {
                        for cy in (y / 2)..<((y + 11) / 2) {
                            for cx in (x / 2)..<((x + 7) / 2) { texUV[cy * W + 2 * cx] = 170; texUV[cy * W + 2 * cx + 1] = 100 }
                        }
                    }
                    x += 7
                }
                x += 7
            }
            y += 18
            if rng.next() % 25 == 0 && y + 220 < texH {
                let bx = Int(rng.next() % UInt64(W - 400)) & ~1
                for yy in y..<(y + 200) {
                    for xx in bx..<(bx + 360) { texY[yy * W + xx] = UInt8(40 + ((xx - bx) + (yy - y)) % 180) }
                }
                for cy in (y / 2)..<((y + 200) / 2) {
                    for cx in (bx / 2)..<((bx + 360) / 2) {
                        texUV[cy * W + 2 * cx] = UInt8(60 + (cx * 3) % 120); texUV[cy * W + 2 * cx + 1] = UInt8(80 + (cy * 2) % 100)
                    }
                }
                y += 210
            }
        }
    }

    private func tri(_ v: Int, _ m: Int) -> Int { let p = v % (2 * m); return p < m ? p : 2 * m - p }
    private func windowPos(_ t: Int) -> (Int, Int) { (tri(t * 6, 1320) & ~1, tri(t * 4, 680) & ~1) }

    func fillY(_ dst: UnsafeMutablePointer<UInt8>, stride: Int, t: Int) {
        let W = Synth.W, H = Synth.H
        switch pattern {
        case .gradient:
            yRow.withUnsafeBufferPointer { row in
                for r in 0..<H { memcpy(dst + r * stride, row.baseAddress! + ((r / 2 + 8 * t) & 1023), W) }
            }
            let (wx, wy) = windowPos(t)
            let shade = 120 + (t * 3) % 100
            for r in wy..<(wy + 400) { memset(dst + r * stride + wx, Int32(shade - (r - wy) / 4), 600) }
        case .scroll:
            let s = (t * 12) % texH
            texY.withUnsafeBufferPointer { tex in
                let base = tex.baseAddress!
                for r in 0..<H {
                    let d = dst + r * stride
                    if r < 60 { memcpy(d, base + r * W, W); continue }          // static toolbar
                    memcpy(d, base + r * W, 300)                                  // static sidebar
                    memcpy(d + 300, base + ((s + r) % texH) * W + 300, W - 300)   // scrolling page, 720 px/s
                }
            }
        }
    }

    func fillUV(_ dst: UnsafeMutablePointer<UInt8>, stride: Int, t: Int) {
        let W = Synth.W, H = Synth.H
        switch pattern {
        case .gradient:
            cRow.withUnsafeBufferPointer { row in
                let base = (4 * t) & 511
                for cy in 0..<(H / 2) {
                    let d = dst + cy * stride
                    let cr = row[(cy * 2 + 3 * t) & 511]
                    for cx in 0..<(W / 2) { d[2 * cx] = row[base + cx]; d[2 * cx + 1] = cr }
                }
            }
            let (wx, wy) = windowPos(t)
            for cy in (wy / 2)..<((wy + 400) / 2) { memset(dst + cy * stride + wx, 128, 600) }
        case .scroll:
            let s2 = ((t * 12) % texH) / 2
            let hh = texH / 2
            texUV.withUnsafeBufferPointer { tex in
                let base = tex.baseAddress!
                for cy in 0..<(H / 2) {
                    let d = dst + cy * stride
                    if cy < 30 { memcpy(d, base + cy * W, W); continue }
                    memcpy(d, base + cy * W, 300)
                    memcpy(d + 300, base + ((s2 + cy) % hh) * W + 300, W - 300)
                }
            }
        }
    }

    func fill(_ pb: CVPixelBuffer, t: Int) {
        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }
        fillY(CVPixelBufferGetBaseAddressOfPlane(pb, 0)!.assumingMemoryBound(to: UInt8.self), stride: CVPixelBufferGetBytesPerRowOfPlane(pb, 0), t: t)
        fillUV(CVPixelBufferGetBaseAddressOfPlane(pb, 1)!.assumingMemoryBound(to: UInt8.self), stride: CVPixelBufferGetBytesPerRowOfPlane(pb, 1), t: t)
    }
}

/// Luma PSNR of a decoded frame against the regenerated synthetic source (in memory only).
func psnrY(_ decoded: CVPixelBuffer, synth: Synth, t: Int) -> Double {
    let W = Synth.W, H = Synth.H
    var src = [UInt8](repeating: 0, count: W * H)
    src.withUnsafeMutableBufferPointer { synth.fillY($0.baseAddress!, stride: W, t: t) }
    CVPixelBufferLockBaseAddress(decoded, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(decoded, .readOnly) }
    guard CVPixelBufferGetWidth(decoded) == W, CVPixelBufferGetHeight(decoded) == H,
          let base = CVPixelBufferGetBaseAddressOfPlane(decoded, 0)?.assumingMemoryBound(to: UInt8.self) else { return -1 }
    let stride = CVPixelBufferGetBytesPerRowOfPlane(decoded, 0)
    var sse: UInt64 = 0
    src.withUnsafeBufferPointer { s in
        for r in 0..<H {
            let a = s.baseAddress! + r * W, b = base + r * stride
            var rowSum: UInt64 = 0
            for c in 0..<W { let d = Int32(a[c]) - Int32(b[c]); rowSum &+= UInt64(d * d) }
            sse &+= rowSum
        }
    }
    let mse = Double(sse) / Double(W * H)
    return mse == 0 ? 99 : 10 * log10(255 * 255 / mse)
}

/// Mean absolute horizontal + vertical luma gradient: higher means sharper detail survives.
func sharpness(_ pb: CVPixelBuffer) -> Double {
    CVPixelBufferLockBaseAddress(pb, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
    guard let base = CVPixelBufferGetBaseAddressOfPlane(pb, 0)?.assumingMemoryBound(to: UInt8.self) else { return -1 }
    let w = CVPixelBufferGetWidthOfPlane(pb, 0), h = CVPixelBufferGetHeightOfPlane(pb, 0), stride = CVPixelBufferGetBytesPerRowOfPlane(pb, 0)
    var sum: UInt64 = 0
    for r in 0..<(h - 1) {
        let a = base + r * stride, b = base + (r + 1) * stride
        var rowSum: UInt64 = 0
        for c in 0..<(w - 1) {
            rowSum &+= UInt64(abs(Int32(a[c + 1]) - Int32(a[c]))) &+ UInt64(abs(Int32(b[c]) - Int32(a[c])))
        }
        sum &+= rowSum
    }
    return Double(sum) / Double((w - 1) * (h - 1))
}

func attach709(_ pb: CVPixelBuffer) {
    CVBufferSetAttachment(pb, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2, .shouldPropagate)
    CVBufferSetAttachment(pb, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2, .shouldPropagate)
    CVBufferSetAttachment(pb, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2, .shouldPropagate)
}

func makePool() -> CVPixelBufferPool {
    let attrs: [CFString: Any] = [
        kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        kCVPixelBufferWidthKey: Synth.W, kCVPixelBufferHeightKey: Synth.H,
        kCVPixelBufferIOSurfacePropertiesKey: [String: Any]()]
    var pool: CVPixelBufferPool?
    CVPixelBufferPoolCreate(nil, nil, attrs as CFDictionary, &pool)
    return pool!
}

/// Joins encoder and decoder records into end-to-end numbers.
func pipelineLines(_ enc: Encoder, _ rx: Receiver, originLabel: String) -> [String] {
    let e = enc.recs.with { $0 }
    let d = rx.recs.with { $0 }
    var toEnc: [Double] = [], toDec: [Double] = [], toDeliver: [Double] = [], encToDec: [Double] = []
    var delToEnc: [Double] = [], delToDec: [Double] = []
    for (i, r) in e where r.status == noErr && r.out != 0 && r.size > 0 {
        toEnc.append(msBetween(r.origin, r.out))
        toDeliver.append(msBetween(r.origin, r.delivered))
        delToEnc.append(msBetween(r.delivered, r.out))
        if let dr = d[i], dr.status == noErr, dr.out != 0 {
            toDec.append(msBetween(r.origin, dr.out))
            encToDec.append(msBetween(r.out, dr.out))
            delToDec.append(msBetween(r.delivered, dr.out))
        }
    }
    var lines = ["pipeline (origin = \(originLabel)):"]
    if originLabel.contains("displayTime") {
        lines.append("  origin -> SCStream callback ms: \(dist(toDeliver))")
        lines.append("  SCStream callback -> encoder output ms: \(dist(delToEnc))")
        lines.append("  SCStream callback -> decoder output ms: \(dist(delToDec))")
    }
    lines.append("  origin -> encoder output ms: \(dist(toEnc))")
    lines.append("  encoder output -> decoder output ms (queue hop + sample buffer build + decode): \(dist(encToDec))")
    lines.append("  origin -> decoder output ms: \(dist(toDec))")
    return lines
}

// MARK: - Synthetic run

func runSynthetic(_ label: String, pattern: Pattern, enc: EncConfig, seconds: Double, paceFps: Double = 60) async throws {
    log("\n=== SYNTHETIC \(label): pattern=\(pattern.rawValue) \(enc.name) prioritizeSpeed=\(enc.prioritizeSpeed) lowLatency=\(enc.lowLatency) ExpectedFrameRate=\(enc.fps), \(Int(seconds)) s paced at \(Int(paceFps)) fps, 1920x1080 420v, forced keyframe every 300 frames ===")
    let encoder = try Encoder(enc)
    encoder.setup.forEach { log($0) }
    let rx = Receiver(codec: enc.codec, name: label)
    let synth = Synth(pattern)
    let psnr = Locked<[Double]>([])
    let psnrQ = DispatchQueue(label: "psnr", qos: .utility)
    rx.onDecoded = { idx, img in
        guard idx % 15 == 7 else { return }
        let b = Box(v: img)
        psnrQ.async { let v = psnrY(b.v, synth: synth, t: idx); psnr.with { $0.append(v) } }
    }
    encoder.sink = { rx.receive($0) }
    let pool = Box(v: makePool())
    let n = Int(seconds * paceFps)
    let fillMs = Locked<[Double]>([])
    let late = Locked<[Double]>([])
    let start = now() + ticks(ms: 100)
    let cpuStart = cpuMs()
    await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
        let th = Thread {
            for i in 0..<n {
                let target = start + ticks(ms: Double(i) * 1000.0 / paceFps)
                mach_wait_until(target)
                late.with { $0.append(msBetween(target, now())) }
                var pbOut: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil, pool.v, &pbOut)
                guard let pb = pbOut else { continue }
                attach709(pb)
                let t0 = now()
                synth.fill(pb, t: i)
                let t1 = now()
                fillMs.with { $0.append(msBetween(t0, t1)) }
                encoder.encode(pb, pts: CMTime(value: Int64(i), timescale: Int32(paceFps)), index: i, origin: t1, delivered: t1, forceKey: i % 300 == 0)
            }
            c.resume()
        }
        th.qualityOfService = .userInteractive
        th.start()
    }
    let wall = msBetween(start, now()) / 1000
    encoder.finish()
    rx.drain()
    let cpuUsed = cpuMs() - cpuStart
    psnrQ.sync {}
    encoder.summary(durationS: wall).forEach { log($0) }
    rx.summary().forEach { log($0) }
    pipelineLines(encoder, rx, originLabel: "synthetic frame filled, just before encode").forEach { log($0) }
    log("  luma PSNR dB of decoded vs source (every 15th frame): \(dist(psnr.with { $0 }))")
    log("  (sanity) fill ms: \(dist(fillMs.with { $0 })); pacing lateness ms: \(dist(late.with { $0 }))")
    log(String(format: "  process CPU over the run: %.0f%% of one core (includes synthetic fill, decode, PSNR sampling)", cpuUsed / (wall * 1000) * 100))
    encoder.invalidate()
    rx.invalidate()
}

// MARK: - Capture

final class Capture: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    struct Evt: Sendable {
        var t: UInt64
        var status = -1
        var displayTime: UInt64 = 0
        var screenRect: CGRect?
        var contentRect: CGRect?
        var boundingRect: CGRect?
        var contentScale = 0.0
        var scaleFactor = 0.0
        var dirtyCount = 0
        var dirtyArea = 0.0
        var hasImage = false
        var index = -1
        var w = 0
        var h = 0
        var ptsSeconds = 0.0
    }
    let encoder: Encoder?
    let events = Locked<[Evt]>([])
    let stopError = Locked<String?>(nil)
    let delegateNotes = Locked<[String]>([])
    let counter = Locked<Int>(0)
    let sharp = Locked<[(Int, Double)]>([])
    let firstBufferInfo = Locked<String?>(nil)
    let wantSharpness: Bool
    let keyOnRegionChange: Bool
    let surfaceMode: Int            // 0 plain, 1 lock/unlock before encode, 2 copy into own pool buffer before encode
    let prepMs = Locked<[Double]>([])
    private var pool: CVPixelBufferPool?
    private var lastRect: CGRect?   // touched only on q
    let q = DispatchQueue(label: "sck.out", qos: .userInteractive)

    init(encoder: Encoder?, wantSharpness: Bool = false, keyOnRegionChange: Bool = false, surfaceMode: Int = 0) {
        self.encoder = encoder
        self.wantSharpness = wantSharpness
        self.keyOnRegionChange = keyOnRegionChange
        self.surfaceMode = surfaceMode
        if surfaceMode == 2 { pool = makePool() }
    }

    private func prepare(_ pb: CVPixelBuffer) -> CVPixelBuffer {
        if surfaceMode == 0 { return pb }
        let t0 = now()
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer {
            CVPixelBufferUnlockBaseAddress(pb, .readOnly)
            prepMs.with { $0.append(msBetween(t0, now())) }
        }
        guard surfaceMode == 2, let pool else { return pb }
        var outPB: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &outPB)
        guard let out = outPB else { return pb }
        CVPixelBufferLockBaseAddress(out, [])
        for plane in 0..<2 {
            let src = CVPixelBufferGetBaseAddressOfPlane(pb, plane)!, dst = CVPixelBufferGetBaseAddressOfPlane(out, plane)!
            let ss = CVPixelBufferGetBytesPerRowOfPlane(pb, plane), ds = CVPixelBufferGetBytesPerRowOfPlane(out, plane)
            let rows = CVPixelBufferGetHeightOfPlane(pb, plane), w = min(ss, ds)
            for r in 0..<rows { memcpy(dst + r * ds, src + r * ss, w) }
        }
        CVPixelBufferUnlockBaseAddress(out, [])
        attach709(out)
        return out
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sb: CMSampleBuffer, of type: SCStreamOutputType) {
        let t = now()
        guard type == .screen else { return }
        var e = Evt(t: t)
        e.ptsSeconds = CMSampleBufferGetPresentationTimeStamp(sb).seconds
        if let arr = CMSampleBufferGetSampleAttachmentsArray(sb, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]], let a = arr.first {
            e.status = (a[.status] as? Int) ?? -1
            e.displayTime = (a[.displayTime] as? UInt64) ?? 0
            if let d = a[.screenRect] { e.screenRect = CGRect(dictionaryRepresentation: d as! CFDictionary) }
            if let d = a[.contentRect] { e.contentRect = CGRect(dictionaryRepresentation: d as! CFDictionary) }
            if let d = a[.boundingRect] { e.boundingRect = CGRect(dictionaryRepresentation: d as! CFDictionary) }
            e.contentScale = (a[.contentScale] as? Double) ?? 0
            e.scaleFactor = (a[.scaleFactor] as? Double) ?? 0
            if let rects = a[.dirtyRects] as? [Any] {
                e.dirtyCount = rects.count
                for r in rects {
                    var rect = CGRect.zero
                    if let v = r as? NSValue, String(cString: v.objCType).contains("CGRect") { rect = v.rectValue }
                    else if let rr = CGRect(dictionaryRepresentation: r as! CFDictionary) { rect = rr }
                    e.dirtyArea += Double(rect.width * rect.height)
                }
            }
        }
        if let pb = CMSampleBufferGetImageBuffer(sb) {
            e.hasImage = true
            e.w = CVPixelBufferGetWidth(pb)
            e.h = CVPixelBufferGetHeight(pb)
            firstBufferInfo.with { info in
                if info == nil {
                    let att = (CVBufferCopyAttachments(pb, .shouldPropagate) as? [String: Any]) ?? [:]
                    let keep = att.filter { $0.key.contains("Color") || $0.key.contains("Transfer") || $0.key.contains("YCbCr") || $0.key.contains("Chroma") }
                        .map { "\($0.key)=\($0.value is Data ? "<icc \(($0.value as! Data).count)B>" : "\($0.value)")" }.sorted()
                    info = "pixel buffer \(e.w)x\(e.h) \(fourcc(CVPixelBufferGetPixelFormatType(pb))) IOSurface=\(CVPixelBufferGetIOSurface(pb) != nil) attachments: \(keep.joined(separator: "; "))"
                }
            }
            if e.status == SCFrameStatus.complete.rawValue {
                let idx = counter.with { c -> Int in let v = c; c += 1; return v }
                e.index = idx
                var force = idx == 0
                if keyOnRegionChange, let r = e.screenRect, let last = lastRect, !close(r, last) { force = true }
                lastRect = e.screenRect
                let src = encoder == nil ? pb : prepare(pb)
                encoder?.encode(src, pts: CMSampleBufferGetPresentationTimeStamp(sb), index: idx,
                                origin: e.displayTime != 0 ? e.displayTime : t, delivered: t, forceKey: force)
                if wantSharpness { let s = sharpness(pb); sharp.with { $0.append((idx, s)) } }
            }
        }
        events.with { $0.append(e) }
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        stopError.with { $0 = "\(error)" }
    }
    func streamDidBecomeActive(_ stream: SCStream) { delegateNotes.with { $0.append("streamDidBecomeActive") } }
    func streamDidBecomeInactive(_ stream: SCStream) { delegateNotes.with { $0.append("streamDidBecomeInactive") } }
}

let statusNames = [0: "complete", 1: "idle", 2: "blank", 3: "suspended", 4: "started", 5: "stopped", -1: "no-status"]

func streamConfig(sourceRect: CGRect?, resolution: SCCaptureResolutionType = .automatic) -> SCStreamConfiguration {
    let c = SCStreamConfiguration()
    c.width = 1920
    c.height = 1080
    c.minimumFrameInterval = CMTime(value: 1, timescale: 60)
    c.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    c.queueDepth = 3
    c.showsCursor = true
    c.colorMatrix = kCVImageBufferYCbCrMatrix_ITU_R_709_2
    c.captureResolution = resolution
    if let r = sourceRect { c.sourceRect = r }
    return c
}

struct Target: @unchecked Sendable {
    let display: SCDisplay
    let filter: SCContentFilter
    var full: CGRect { CGRect(x: 0, y: 0, width: CGFloat(display.width), height: CGFloat(display.height)) }
}

func mainTarget() async throws -> Target {
    let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    let mainID = CGMainDisplayID()
    guard let d = content.displays.first(where: { $0.displayID == mainID }) ?? content.displays.first else { throw SpikeError("no display") }
    return Target(display: d, filter: SCContentFilter(display: d, excludingWindows: []))
}

enum ZoomMode: Sendable { case none, step500, pan }

struct RectUpdate: Sendable {
    var rect: CGRect
    var tCall: UInt64
    var tDone: UInt64 = 0
    var error: String?
}

func regionPath(_ k: Int) -> CGRect {
    let pts: [(CGFloat, CGFloat)] = [(0, 0), (480, 0), (960, 0), (960, 270), (960, 540), (480, 540), (0, 540), (0, 270), (480, 270)]
    let p = pts[k % pts.count]
    return CGRect(x: p.0, y: p.1, width: 960, height: 540)
}

func runCapture(_ label: String, enc: EncConfig?, seconds: Double, zoom: ZoomMode, target: Target, verbose: Bool = false, keyOnRegionChange: Bool = false, surfaceMode: Int = 0) async throws {
    log("\n=== CAPTURE \(label): \(enc?.name ?? "no encoder"), zoom=\(zoom), keyframe on region change=\(keyOnRegionChange), \(Int(seconds)) s; SCStream 1920x1080 420v minFrameInterval 1/60 queueDepth 3 ===")
    var encoder: Encoder? = nil
    var rx: Receiver? = nil
    if let enc {
        let e = try Encoder(enc)
        e.setup.forEach { log($0) }
        let r = Receiver(codec: enc.codec, name: label)
        e.sink = { r.receive($0) }
        encoder = e; rx = r
    }
    let cap = Capture(encoder: encoder, keyOnRegionChange: keyOnRegionChange, surfaceMode: surfaceMode)
    let stream = SCStream(filter: target.filter, configuration: streamConfig(sourceRect: nil), delegate: cap)
    try stream.addStreamOutput(cap, type: .screen, sampleHandlerQueue: cap.q)
    let tStartCall = now()
    let cpuStart = cpuMs()
    try await stream.startCapture()
    let tStarted = now()
    log(String(format: "startCapture() returned after %.1f ms", msBetween(tStartCall, tStarted)))
    var updates: [RectUpdate] = []
    let full = target.full
    switch zoom {
    case .none:
        try await Task.sleep(nanoseconds: UInt64(seconds * 1e9))
    case .step500:
        var i = 0, k = 0
        while msBetween(tStarted, now()) < seconds * 1000 - 500 {
            let next = tStarted + ticks(ms: Double(i + 1) * 500)
            let wait = msBetween(now(), next)
            if wait > 0 { try await Task.sleep(nanoseconds: UInt64(wait * 1e6)) }
            let rect: CGRect
            if i % 4 == 3 { rect = full } else { rect = regionPath(k); k += 1 }
            var u = RectUpdate(rect: rect, tCall: now())
            do { try await stream.updateConfiguration(streamConfig(sourceRect: rect)) } catch { u.error = "\(error)" }
            u.tDone = now()
            updates.append(u)
            i += 1
        }
        try await Task.sleep(nanoseconds: 500_000_000)
    case .pan:
        while msBetween(tStarted, now()) < seconds * 1000 {
            let el = msBetween(tStarted, now()) / 1000
            let ph = el * 2 * Double.pi / 8
            let cx = 960 + 400 * cos(ph), cy = 540 + 220 * sin(2 * ph)
            let rect = CGRect(x: (cx - 480).rounded(), y: (cy - 270).rounded(), width: 960, height: 540)
            var u = RectUpdate(rect: rect, tCall: now())
            do { try await stream.updateConfiguration(streamConfig(sourceRect: rect)) } catch { u.error = "\(error)" }
            u.tDone = now()
            updates.append(u)
            let wait = 33.3 - msBetween(u.tCall, now())
            if wait > 0 { try await Task.sleep(nanoseconds: UInt64(wait * 1e6)) }
        }
    }
    let tStopCall = now()
    try await stream.stopCapture()
    let tStopped = now()
    let wall = msBetween(tStarted, tStopCall) / 1000
    log(String(format: "stopCapture() took %.1f ms; capture wall time %.2f s", msBetween(tStopCall, tStopped), wall))
    encoder?.finish()
    rx?.drain()
    log(String(format: "process CPU over the run: %.1f%% of one core (capture callbacks + encode submit + decode)", (cpuMs() - cpuStart) / (wall * 1000) * 100))

    let ev = cap.events.with { $0 }
    if let info = cap.firstBufferInfo.with({ $0 }) { log(info) }
    var hist: [String: Int] = [:]
    for e in ev { hist[statusNames[e.status] ?? "\(e.status)", default: 0] += 1 }
    let complete = ev.filter { $0.status == 0 && $0.hasImage }
    log("frame statuses: \(hist.sorted { $0.key < $1.key }); with image buffer: \(ev.filter { $0.hasImage }.count); idle with image: \(ev.filter { $0.status == 1 && $0.hasImage }.count)")
    log(String(format: "complete frames: %d over %.2f s = %.2f fps delivered (all callbacks %.2f /s)", complete.count, wall, Double(complete.count) / wall, Double(ev.count) / wall))
    var gaps: [Double] = []
    for i in 1..<max(complete.count, 1) { gaps.append(msBetween(complete[i - 1].t, complete[i].t)) }
    log("  interval between complete frames ms: \(dist(gaps))")
    log("  displayTime -> callback ms (complete; negative = callback arrives before the frame's display time): \(dist(complete.filter { $0.displayTime != 0 }.map { msBetween($0.displayTime, $0.t) }))")
    log("  sample PTS -> callback ms (complete): \(dist(complete.map { (CMClockMakeHostTimeFromSystemUnits($0.t).seconds - $0.ptsSeconds) * 1000 }))")
    log("  sample PTS -> displayTime ms (complete): \(dist(complete.filter { $0.displayTime != 0 }.map { (CMClockMakeHostTimeFromSystemUnits($0.displayTime).seconds - $0.ptsSeconds) * 1000 }))")
    log("  dirty rects per complete frame: \(dist(complete.map { Double($0.dirtyCount) })); dirty area as % of 1920x1080 px: \(dist(complete.map { $0.dirtyArea / (1920 * 1080) * 100 }))")
    let scales = Set(complete.map { String(format: "contentScale=%.3f scaleFactor=%.1f", $0.contentScale, $0.scaleFactor) })
    log("  frame info seen: \(scales.sorted())")
    if surfaceMode != 0 { log("  surface prep (\(surfaceMode == 1 ? "lock/unlock" : "lock + copy into own buffer")) ms, before encode submit: \(dist(cap.prepMs.with { $0 }))") }
    if let err = cap.stopError.with({ $0 }) { log("STREAM ERROR (didStopWithError): \(err)") } else { log("no didStopWithError") }
    let dn = cap.delegateNotes.with { $0 }
    if !dn.isEmpty { log("delegate: \(dn)") }
    if verbose {
        for e in ev.prefix(400) {
            log(String(format: "  evt t=%.1fms status=%@ img=%@ %dx%d disp->cb=%.1fms screenRect=%@ contentRect=%@ boundingRect=%@ contentScale=%.3f scaleFactor=%.1f dirty=%d",
                       msBetween(tStarted, e.t), statusNames[e.status] ?? "?", e.hasImage ? "y" : "n", e.w, e.h,
                       e.displayTime == 0 ? -1 : msBetween(e.displayTime, e.t), fmtRect(e.screenRect), fmtRect(e.contentRect), fmtRect(e.boundingRect),
                       e.contentScale, e.scaleFactor, e.dirtyCount))
        }
    }

    if !updates.isEmpty {
        analyseUpdates(updates, events: ev, tStarted: tStarted, verbose: verbose || zoom == .step500)
    }
    if let encoder, let rx {
        encoder.summary(durationS: wall).forEach { log($0) }
        rx.summary().forEach { log($0) }
        pipelineLines(encoder, rx, originLabel: "SCStreamFrameInfo.displayTime").forEach { log($0) }
        if !updates.isEmpty {
            // Encoder behaviour around region changes: sizes of first frame after each change.
            let er = encoder.recs.with { $0 }
            var firstAfter: [Double] = [], keysAfter = 0
            for u in updates {
                let end = u.tCall + ticks(ms: 1000)
                if let e = complete.first(where: { $0.t > u.tCall && $0.t < end && $0.screenRect.map { close($0, u.rect) } == true }), let r = er[e.index] {
                    firstAfter.append(Double(r.size) / 1000)
                    if r.key { keysAfter += 1 }
                }
            }
            let others = complete.compactMap { er[$0.index] }.filter { r in !r.key }.map { Double($0.size) / 1000 }
            log("  encoder across region changes: first frame with new region sizes kB: \(dist(firstAfter)); of which keyframes: \(keysAfter); all P-frames kB: \(dist(others)); same VTCompressionSession throughout (no new session created)")
        }
        encoder.invalidate()
        rx.invalidate()
    }
}

func analyseUpdates(_ updates: [RectUpdate], events ev: [Capture.Evt], tStarted: UInt64, verbose: Bool) {
    let complete = ev.filter { $0.status == 0 && $0.hasImage }
    var callLat: [Double] = [], firstFrameFromCall: [Double] = [], firstFrameFromDone: [Double] = []
    var missed = 0, stale = 0, errors = 0
    var dispBeforeCall = 0
    for (i, u) in updates.enumerated() {
        callLat.append(msBetween(u.tCall, u.tDone))
        if u.error != nil { errors += 1 }
        let end = u.tCall + ticks(ms: 1000)
        let window = complete.filter { $0.t > u.tCall && $0.t < end }
        if let m = window.first(where: { $0.screenRect.map { close($0, u.rect) } == true }) {
            firstFrameFromCall.append(msBetween(u.tCall, m.t))
            firstFrameFromDone.append(msBetween(u.tDone, m.t))
            stale += window.filter { $0.t < m.t }.count
            if m.displayTime != 0 && m.displayTime < u.tCall { dispBeforeCall += 1 }
            if verbose {
                log(String(format: "  update %2d at %7.1f ms -> %@ : updateConfiguration %.1f ms, first matching frame +%.1f ms after call (%.1f ms after completion), stale frames before it=%d, frames in window=%d%@",
                           i, msBetween(tStarted, u.tCall), fmtRect(u.rect), msBetween(u.tCall, u.tDone), msBetween(u.tCall, m.t), msBetween(u.tDone, m.t),
                           window.filter { $0.t < m.t }.count, window.count, u.error.map { " ERROR \($0)" } ?? ""))
            }
        } else {
            missed += 1
            if verbose {
                log(String(format: "  update %2d at %7.1f ms -> %@ : updateConfiguration %.1f ms, NO frame with the new rect within 1 s (frames in window=%d)%@",
                           i, msBetween(tStarted, u.tCall), fmtRect(u.rect), msBetween(u.tCall, u.tDone), window.count, u.error.map { " ERROR \($0)" } ?? ""))
            }
        }
    }
    log("region updates: \(updates.count) issued, errors=\(errors), without a matching frame within 1 s=\(missed), stale frames (old rect) after a call=\(stale), matched frames whose displayTime predates the call=\(dispBeforeCall)")
    log("  updateConfiguration call -> completion ms: \(dist(callLat))")
    log("  updateConfiguration call -> first frame with new sourceRect ms: \(dist(firstFrameFromCall))")
    log("  completion handler -> first frame with new sourceRect ms: \(dist(firstFrameFromDone))")
    if updates.count > 1 {
        let span = msBetween(updates.first!.tCall, updates.last!.tCall) / 1000
        log(String(format: "  achieved update rate %.1f /s", Double(updates.count - 1) / max(span, 0.001)))
    }
}

// MARK: - Sharpness of region capture vs captureResolution

func runSharpness(target: Target) async throws {
    log("\n=== SHARPNESS: captureResolution x region (static screen, first complete frame per stream, luma gradient metric) ===")
    let region = CGRect(x: 480, y: 270, width: 960, height: 540)
    for (rname, rect) in [("full 1920x1080 pt", target.full), ("center 960x540 pt", region)] {
        for (mname, mode) in [("automatic", SCCaptureResolutionType.automatic), ("best", .best), ("nominal", .nominal)] {
            let cap = Capture(encoder: nil, wantSharpness: true)
            let stream = SCStream(filter: target.filter, configuration: streamConfig(sourceRect: rect, resolution: mode), delegate: cap)
            try stream.addStreamOutput(cap, type: .screen, sampleHandlerQueue: cap.q)
            try await stream.startCapture()
            try await Task.sleep(nanoseconds: 1_200_000_000)
            try await stream.stopCapture()
            let s = cap.sharp.with { $0 }
            let ev = cap.events.with { $0 }.filter { $0.status == 0 && $0.hasImage }
            let info = ev.first.map { String(format: "contentScale=%.3f scaleFactor=%.1f screenRect=%@ contentRect=%@", $0.contentScale, $0.scaleFactor, fmtRect($0.screenRect), fmtRect($0.contentRect)) } ?? "no frame"
            log(String(format: "  %@ / %@: sharpness=%@ (%d frames) %@", rname, mname,
                       s.first.map { String(format: "%.3f", $0.1) } ?? "n/a", s.count, info))
        }
    }
}

// MARK: - Profiles and encoder capabilities

func runInfo() async throws {
    log("\n=== INFO ===")
    log("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
    let mainID = CGMainDisplayID()
    if let mode = CGDisplayCopyDisplayMode(mainID) {
        log("main display \(mainID): mode \(mode.width)x\(mode.height) pt, \(mode.pixelWidth)x\(mode.pixelHeight) px, refresh \(mode.refreshRate) Hz; builtin=\(CGDisplayIsBuiltin(mainID) != 0) inMirrorSet=\(CGDisplayIsInMirrorSet(mainID) != 0)")
    }
    var ids = [CGDirectDisplayID](repeating: 0, count: 8)
    var n: UInt32 = 0
    CGGetOnlineDisplayList(8, &ids, &n)
    for id in ids.prefix(Int(n)) {
        let m = CGDisplayCopyDisplayMode(id)
        log("  online display \(id): builtin=\(CGDisplayIsBuiltin(id) != 0) active=\(CGDisplayIsActive(id) != 0) mirrors=\(CGDisplayMirrorsDisplay(id)) \(m.map { "\($0.pixelWidth)x\($0.pixelHeight)px @\($0.refreshRate)Hz" } ?? "")")
    }
    let t0 = now()
    let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    log(String(format: "SCShareableContent: %.1f ms, %d displays, %d on-screen windows", msBetween(t0, now()), content.displays.count, content.windows.count))
    for d in content.displays { log("  SCDisplay \(d.displayID): \(d.width)x\(d.height) pt frame=\(d.frame)") }

    var list: CFArray?
    VTCopyVideoEncoderList(nil, &list)
    for e in (list as? [[String: Any]]) ?? [] {
        guard let c = e[kVTVideoEncoderList_CodecType as String] as? UInt32, c == H264 || c == HEVC else { continue }
        log("encoder list: \(e[kVTVideoEncoderList_EncoderID as String] ?? "?") hw=\(e[kVTVideoEncoderList_IsHardwareAccelerated as String] ?? "?") supportedSelectionProperties=\((e[kVTVideoEncoderList_SupportedSelectionProperties as String] as? [String: Any])?.keys.sorted() ?? [])")
    }
    for (name, codec) in [("H.264", H264), ("HEVC", HEVC)] {
        for ll in [true, false] {
            var encID: CFString?
            var props: CFDictionary?
            let spec: CFDictionary? = ll ? [kVTVideoEncoderSpecification_EnableLowLatencyRateControl: kCFBooleanTrue!] as CFDictionary : nil
            let st = VTCopySupportedPropertyDictionaryForEncoder(width: 1920, height: 1080, codecType: codec, encoderSpecification: spec,
                                                                 encoderIDOut: &encID, supportedPropertiesOut: &props)
            log("\(name) lowLatencyRC=\(ll): VTCopySupportedPropertyDictionaryForEncoder -> \(st) encoderID=\(encID.map { $0 as String } ?? "nil")")
            guard let d = props as? [String: Any] else { continue }
            if let p = d[kVTCompressionPropertyKey_ProfileLevel as String] as? [String: Any],
               let values = p[kVTPropertySupportedValueListKey as String] as? [String] {
                log("  supported ProfileLevel values: \(values.sorted())")
            }
            let interesting = [kVTCompressionPropertyKey_PrioritizeEncodingSpeedOverQuality, kVTCompressionPropertyKey_BaseLayerFrameRateFraction,
                               kVTCompressionPropertyKey_MaxAllowedFrameQP, kVTCompressionPropertyKey_MinAllowedFrameQP,
                               kVTCompressionPropertyKey_DataRateLimits, kVTCompressionPropertyKey_ConstantBitRate,
                               kVTCompressionPropertyKey_ReferenceBufferCount, kVTCompressionPropertyKey_MaxFrameDelayCount,
                               kVTCompressionPropertyKey_SupportedPresetDictionaries, kVTCompressionPropertyKey_EnableLTR,
                               kVTCompressionPropertyKey_AllowFrameReordering, kVTCompressionPropertyKey_Quality].map { $0 as String }
            log("  supports: \(interesting.map { "\($0.replacingOccurrences(of: "kVTCompressionPropertyKey_", with: ""))=\(d[$0] != nil)" }.joined(separator: " "))")
        }
    }
    // macOS 26 presets, read from a live LLRC session.
    for cfg in [h264LL, hevcLL] {
        if let e = try? Encoder(cfg) {
            var v: CFTypeRef?
            let st = withUnsafeMutablePointer(to: &v) {
                VTSessionCopyProperty(e.session, key: kVTCompressionPropertyKey_SupportedPresetDictionaries, allocator: nil, valueOut: UnsafeMutableRawPointer($0))
            }
            if st == noErr, let presets = v as? [String: Any] {
                log("\(cfg.name): SupportedPresetDictionaries keys=\(presets.keys.sorted())")
                if let vc = presets[kVTCompressionPreset_VideoConferencing as String] as? [String: Any] {
                    log("  VideoConferencing preset: \(vc.map { "\($0.key.replacingOccurrences(of: "kVTCompressionPropertyKey_", with: ""))=\($0.value)" }.sorted().joined(separator: ", "))")
                }
            } else {
                log("\(cfg.name): SupportedPresetDictionaries -> \(st)")
            }
            e.invalidate()
        }
    }
}

func runProfiles() async throws {
    log("\n=== PROFILE PROBE: which profiles a low-latency session accepts and actually emits (30 synthetic frames each) ===")
    let synth = Synth(.gradient)
    let pool = makePool()
    let h264Profiles = [kVTProfileLevel_H264_High_AutoLevel, kVTProfileLevel_H264_Main_AutoLevel, kVTProfileLevel_H264_ConstrainedHigh_AutoLevel,
                        kVTProfileLevel_H264_ConstrainedBaseline_AutoLevel, kVTProfileLevel_H264_Baseline_AutoLevel].map { $0 as String }
    var cfgs: [EncConfig] = []
    for p in h264Profiles {
        cfgs.append(EncConfig(name: "H.264 LLRC \(p)", codec: H264, profile: p))
    }
    cfgs.append(EncConfig(name: "H.264 non-LLRC High", codec: H264, profile: kVTProfileLevel_H264_High_AutoLevel as String, lowLatency: false))
    cfgs.append(EncConfig(name: "HEVC LLRC Main", codec: HEVC, profile: kVTProfileLevel_HEVC_Main_AutoLevel as String))
    cfgs.append(EncConfig(name: "HEVC LLRC (no profile set)", codec: HEVC, profile: nil))
    cfgs.append(EncConfig(name: "HEVC non-LLRC Main", codec: HEVC, profile: kVTProfileLevel_HEVC_Main_AutoLevel as String, lowLatency: false))
    var c = h264LL; c.name = "H.264 High LLRC + RequireHardware"; c.requireHW = true; cfgs.append(c)
    c = h264LL; c.name = "H.264 High LLRC + EnableHardware=false"; c.requireHW = false; cfgs.append(c)
    c = hevcLL; c.name = "HEVC Main LLRC + RequireHardware"; c.requireHW = true; cfgs.append(c)
    c = hevcLL; c.name = "HEVC Main LLRC + EnableHardware=false"; c.requireHW = false; cfgs.append(c)
    c = EncConfig(name: "H.264 High non-LLRC + EnableHardware=false", codec: H264, profile: kVTProfileLevel_H264_High_AutoLevel as String, lowLatency: false, requireHW: false); cfgs.append(c)
    // 60 pre-filled frames so the CPU figure is encode only.
    var frames: [CVPixelBuffer] = []
    for i in 0..<60 {
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
        attach709(pb!)
        synth.fill(pb!, t: i)
        frames.append(pb!)
    }
    for cfg in cfgs {
        do {
            let e = try Encoder(cfg)
            let setLine = e.setup.first { $0.contains("ProfileLevel=") } ?? "(profile not set)"
            let hw = e.setup.first { $0.contains("UsingHardwareAcceleratedVideoEncoder") } ?? ""
            let got = e.setup.first { $0.contains("get ProfileLevel") } ?? ""
            let encID = e.setup.first { $0.contains("get EncoderID") } ?? ""
            let cpu0 = cpuMs(), w0 = now()
            for (i, pb) in frames.enumerated() {
                e.encode(pb, pts: CMTime(value: Int64(i), timescale: 60), index: i, origin: now(), delivered: now(), forceKey: i == 0)
                e.finish()   // one at a time, so latency is per frame
            }
            let cpu = cpuMs() - cpu0, wall = msBetween(w0, now())
            let recs = e.recs.with { $0 }.values
            let ok = recs.filter { $0.status == noErr && $0.size > 0 }
            let lat = ok.map { msBetween($0.submit, $0.out) }
            log("\(cfg.name): \(setLine.trimmingCharacters(in: .whitespaces)); \(got.trimmingCharacters(in: .whitespaces)); \(hw.trimmingCharacters(in: .whitespaces)); \(encID.trimmingCharacters(in: .whitespaces))")
            log(String(format: "    encoded %d/60; process CPU %.2f ms/frame (wall %.2f ms/frame); latency p50 %.2f ms; emitted: %@", ok.count, cpu / 60, wall / 60, Dist(lat)?.p50 ?? -1, e.paramDesc.with { $0 }))
            e.invalidate()
        } catch {
            log("\(cfg.name): \(error)")
        }
    }
}

// MARK: - Parameter sets alone: late join, and what happens without a keyframe

func runParamTest(_ cfg: EncConfig) async throws {
    log("\n=== PARAMETER-SET TEST \(cfg.name): 120 synthetic scroll frames, keyframes forced at 0 and 60 ===")
    let e = try Encoder(cfg)
    let wire = Locked<[WireFrame]>([])
    e.sink = { f in wire.with { $0.append(f) } }
    let synth = Synth(.scroll)
    let pool = makePool()
    for i in 0..<120 {
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
        attach709(pb!)
        synth.fill(pb!, t: i)
        e.encode(pb!, pts: CMTime(value: Int64(i), timescale: 60), index: i, origin: now(), delivered: now(), forceKey: i == 0 || i == 60)
        if i % 10 == 9 { e.finish() }
    }
    e.finish()
    let frames = wire.with { $0 }.sorted { $0.index < $1.index }
    let keys = frames.filter { $0.key }.map { $0.index }
    log("wire frames: \(frames.count), keyframes at \(keys), parameter sets on keyframes: \(frames.filter { $0.params != nil }.count)")
    guard let k0 = frames.first(where: { $0.index == 0 }), let ps0 = k0.params else { log("no keyframe 0"); return }
    log("parameter sets: \(describeParameterSets(ps0, codec: cfg.codec))")
    if let encFD = e.firstFD.with({ $0?.v }) {
        let (rebuilt, st) = formatDescription(fromParameterSets: ps0, codec: cfg.codec)
        log("rebuild format description from parameter sets alone -> \(st)")
        if let rebuilt {
            let d1 = CMVideoFormatDescriptionGetDimensions(encFD), d2 = CMVideoFormatDescriptionGetDimensions(rebuilt)
            log("  dimensions encoder=\(d1.width)x\(d1.height) rebuilt=\(d2.width)x\(d2.height); equal ignoring extensions: \(CMFormatDescriptionEqualIgnoringExtensionKeys(encFD, otherFormatDescription: rebuilt, extensionKeysToIgnore: nil, sampleDescriptionExtensionAtomKeysToIgnore: nil))")
            let x1 = (CMFormatDescriptionGetExtensions(encFD) as? [String: Any]) ?? [:]
            let x2 = (CMFormatDescriptionGetExtensions(rebuilt) as? [String: Any]) ?? [:]
            let colorKeys = ["CVImageBufferColorPrimaries", "CVImageBufferTransferFunction", "CVImageBufferYCbCrMatrix", "FullRangeVideo"]
            log("  encoder FD extension keys: \(x1.keys.sorted())")
            log("  rebuilt FD extension keys: \(x2.keys.sorted())")
            log("  colour: encoder \(colorKeys.map { "\($0)=\(x1[$0].map { "\($0)" } ?? "-")" }) | rebuilt \(colorKeys.map { "\($0)=\(x2[$0].map { "\($0)" } ?? "-")" })")
        }
    }
    func decodeRun(_ name: String, from start: Int, requireKey: Bool, seed: [Data]?) {
        let rx = Receiver(codec: cfg.codec, name: name, requireKey: requireKey)
        let psnr = Locked<[(Int, Double)]>([])
        rx.onDecoded = { idx, img in let v = psnrY(img, synth: synth, t: idx); psnr.with { $0.append((idx, v)) } }
        for f in frames where f.index >= start {
            rx.handle(f, seedParams: seed)
            rx.drainSync()
        }
        rx.drainSync()
        let recs = rx.recs.with { $0 }
        let ok = recs.values.filter { $0.status == noErr && $0.w > 0 }.count
        let bad = recs.filter { $0.value.status != noErr }.sorted { $0.key < $1.key }
        let p = psnr.with { $0 }.sorted { $0.0 < $1.0 }
        let firstOK = p.first.map { "first decoded #\($0.0) PSNR \(String(format: "%.1f", $0.1)) dB" } ?? "none decoded"
        let pv = p.map { $0.1 }
        log("  [\(name)] fed from frame \(start), requireKey=\(requireKey): decoded \(ok), errors \(bad.count)\(bad.first.map { " (first #\($0.key) status \($0.value.status))" } ?? ""), skipped before key \(rx.skippedBeforeKey.with { $0 }); \(firstOK); PSNR dB \(dist(pv))")
        rx.summary().filter { $0.contains("note") }.forEach { log("  " + $0) }
        rx.invalidate()
    }
    decodeRun("late join at keyframe 60, parameter sets from that keyframe only", from: 60, requireKey: true, seed: nil)
    decodeRun("join at P-frame 30, waits for keyframe", from: 30, requireKey: true, seed: nil)
    decodeRun("join at P-frame 30, decodes P-frames without a keyframe (parameter sets seeded)", from: 30, requireKey: false, seed: ps0)
    e.invalidate()
}

// MARK: - Window snapshot (to notice permission prompts without looking at the screen)

/// windowID -> "owner name / bundle id, layer, size" (no titles, no content).
func windowOwners() async -> [UInt32: String] {
    guard let c = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true) else { return [:] }
    var m: [UInt32: String] = [:]
    for w in c.windows {
        let app = w.owningApplication
        m[w.windowID] = "\(app?.applicationName ?? "?") [\(app?.bundleIdentifier ?? "")] layer=\(w.windowLayer) \(Int(w.frame.width))x\(Int(w.frame.height))"
    }
    return m
}

// MARK: - Main

@main
struct Main {
    static func main() async {
        let mode = CommandLine.arguments.dropFirst().first ?? "help"
        let logDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("logs").path
        try? FileManager.default.createDirectory(atPath: logDir, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "")
        log("screenspike mode=\(mode) at \(Date()) pid=\(getpid())")
        let before = await windowOwners()
        do {
            switch mode {
            case "info": try await runInfo()
            case "profiles": try await runProfiles()
            case "params":
                try await runParamTest(h264LL)
                try await runParamTest(hevcLL)
                var h = h264LL; h.name += " +colour tags"; h.tagColor = true
                var v = hevcLL; v.name += " +colour tags"; v.tagColor = true
                try await runParamTest(h)
                try await runParamTest(v)
            case "probe":
                let t = try await mainTarget()
                try await runCapture("probe", enc: nil, seconds: 4.5, zoom: .step500, target: t, verbose: true)
            case "sharp":
                try await runSharpness(target: try await mainTarget())
            case "static":
                let t = try await mainTarget()
                try await runCapture("static H.264", enc: h264LL, seconds: 20, zoom: .none, target: t)
                try await runCapture("static HEVC", enc: hevcLL, seconds: 20, zoom: .none, target: t)
            case "zoom":
                let t = try await mainTarget()
                try await runCapture("zoom 500ms H.264", enc: h264LL, seconds: 25, zoom: .step500, target: t)
            case "pan":
                let t = try await mainTarget()
                try await runCapture("pan 30Hz H.264", enc: h264LL, seconds: 20, zoom: .pan, target: t)
                try await runCapture("pan 30Hz HEVC", enc: hevcLL, seconds: 20, zoom: .pan, target: t)
            case "synth":
                let s = CommandLine.arguments.count > 2 ? Double(CommandLine.arguments[2]) ?? 25 : 25
                try await runSynthetic("gradient H.264", pattern: .gradient, enc: h264LL, seconds: s)
                try await runSynthetic("gradient HEVC", pattern: .gradient, enc: hevcLL, seconds: s)
                try await runSynthetic("scroll H.264", pattern: .scroll, enc: h264LL, seconds: s)
                try await runSynthetic("scroll HEVC", pattern: .scroll, enc: hevcLL, seconds: s)
                var h264Speed = h264LL; h264Speed.name += " +speed"; h264Speed.prioritizeSpeed = true
                var hevcSpeed = hevcLL; hevcSpeed.name += " +speed"; hevcSpeed.prioritizeSpeed = true
                try await runSynthetic("scroll H.264 speed", pattern: .scroll, enc: h264Speed, seconds: s)
                try await runSynthetic("scroll HEVC speed", pattern: .scroll, enc: hevcSpeed, seconds: s)
                var h264Normal = h264LL; h264Normal.name = "H.264 High non-LLRC"; h264Normal.lowLatency = false
                try await runSynthetic("scroll H.264 non-LLRC", pattern: .scroll, enc: h264Normal, seconds: s)
            case "zoom2":
                let t = try await mainTarget()
                try await runCapture("zoom 500ms H.264 key-on-change", enc: h264LL, seconds: 25, zoom: .step500, target: t, keyOnRegionChange: true)
                try await runCapture("zoom 500ms HEVC", enc: hevcLL, seconds: 25, zoom: .step500, target: t)
                try await runCapture("zoom 500ms HEVC key-on-change", enc: hevcLL, seconds: 25, zoom: .step500, target: t, keyOnRegionChange: true)
            case "surface":
                let t = try await mainTarget()
                try await runCapture("surface plain", enc: h264LL, seconds: 15, zoom: .pan, target: t, surfaceMode: 0)
                try await runCapture("surface lock", enc: h264LL, seconds: 15, zoom: .pan, target: t, surfaceMode: 1)
                try await runCapture("surface copy", enc: h264LL, seconds: 15, zoom: .pan, target: t, surfaceMode: 2)
            case "cadence":
                for base in [h264LL, hevcLL] {
                    var e60 = base; e60.name += " expected60"
                    var e30 = base; e30.name += " expected30"; e30.fps = 30
                    try await runSynthetic("scroll \(e60.name) paced 30", pattern: .scroll, enc: e60, seconds: 15, paceFps: 30)
                    try await runSynthetic("scroll \(e30.name) paced 30", pattern: .scroll, enc: e30, seconds: 15, paceFps: 30)
                }
                var n30 = h264LL; n30.name = "H.264 High non-LLRC expected30"; n30.lowLatency = false; n30.fps = 30
                try await runSynthetic("scroll \(n30.name) paced 30", pattern: .scroll, enc: n30, seconds: 15, paceFps: 30)
            case "synthquick":
                try await runSynthetic("scroll H.264", pattern: .scroll, enc: h264LL, seconds: 3)
            default:
                log("modes: info profiles params probe sharp static zoom pan synth synthquick")
            }
        } catch {
            log("FAILED: \(error)")
        }
        let after = await windowOwners()
        let appeared = after.filter { before[$0.key] == nil }.map { $0.value }.sorted()
        let gone = before.filter { after[$0.key] == nil }.count
        log("on-screen windows that appeared during the run: \(appeared.isEmpty ? "none" : appeared.joined(separator: "; ")); windows gone: \(gone)")
        log.dump(to: "\(logDir)/\(mode)-\(stamp).txt")
    }
}
