import AppKit
import CoreMedia
import Synchronization
import ScreenCaptureKit
import VideoToolbox
import FerryKit

/// Captures a display and encodes it for the phone (PRD 6.5), following the screen spike (docs/spikes/screen.md):
/// HEVC with low-latency rate control on the hardware encoder (H.264 as the fallback), keyframes only at the
/// start, on request and on zoom jumps, parameter sets with every keyframe, and at most two frames in flight,
/// dropping before encoding when the phone falls behind.
final class ScreenStreamer: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "ferry.host.screen", qos: .userInteractive)
    private var stream: SCStream?
    private var encoder: VTCompressionSession?
    private var codec: VideoFrame.Codec = .hevc
    private var request: ScreenRequest
    private var displayID: CGDirectDisplayID = 0
    private var displayBounds: CGRect = .zero
    private var region = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    private var outputSize = CGSize(width: 1920, height: 1080)
    private var forceKeyframe = true
    private var inFlight: [UInt32: TimeInterval] = [:]
    private var number: UInt32 = 0
    private var stopped = false
    /// The region of the last frame sent; a frame showing a different region is sent as a keyframe.
    private var lastSentRegion: NormalizedRect?
    /// Lifecycle calls (start, update, stop) run one after another, never interleaved.
    private let chainLock = NSLock()
    private var chain: Task<Void, Never>?
    /// Bumped whenever the capture is replaced or stopped. An encoded frame from an older capture is never
    /// sent, so no frame of one display goes out labelled as another. A mutex: the encoder's callback runs on
    /// its own thread and must not wait on `queue`, which waits on the encoder when it invalidates it.
    private let generation = Mutex<UInt64>(0)
    private let send: @Sendable (VideoFrame) -> Void
    private let onError: @Sendable (String) -> Void
    /// Called when the streamer ends itself (the phone stopped acknowledging), so the session stops it and
    /// closes the video channel through the usual path.
    private let onEnded: @Sendable () -> Void

    init(request: ScreenRequest, send: @escaping @Sendable (VideoFrame) -> Void, onError: @escaping @Sendable (String) -> Void,
         onEnded: @escaping @Sendable () -> Void = {}) {
        self.request = request
        self.send = send
        self.onError = onError
        self.onEnded = onEnded
    }

    // MARK: Control

    /// Runs lifecycle work strictly in call order. The entry points below are plain calls, not async, so a caller on
    /// one queue enqueues in the order it calls; an unstructured task per call could start in either order.
    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
        chainLock.lock()
        let previous = chain
        chain = Task {
            await previous?.value
            await work()
        }
        chainLock.unlock()
    }

    private var isStopped: Bool { queue.sync { stopped } }

    func start() {
        let r = queue.sync { request }
        enqueue { [self] in
            do {
                try await configure(r, restart: true)
            } catch {
                if !isStopped { onError("The screen could not start: \(error.localizedDescription). Check Screen Recording for Ferry Host in System Settings.") }
            }
        }
    }

    func update(_ r: ScreenRequest) {
        enqueue { [self] in
            guard !isStopped else { return }
            let old = queue.sync { request }
            let rebuild = r.display != old.display || r.maxWidth != old.maxWidth || r.maxHeight != old.maxHeight || r.quality != old.quality
            do {
                try await configure(r, restart: rebuild)
            } catch {
                if !isStopped { onError("The screen could not change: \(error.localizedDescription)") }
            }
        }
    }

    /// The Mac's displays changed. A capture whose display moved or changed size starts again with the new
    /// geometry; one whose display is gone waits for the phone to choose another.
    func displaysChanged() {
        enqueue { [self] in
            guard !isStopped else { return }
            let (r, id, before) = queue.sync { (request, displayID, displayBounds) }
            let now = CGDisplayBounds(id)
            guard !now.isEmpty, now != before else { return }
            do {
                try await configure(r, restart: true)
            } catch {
                if !isStopped { onError("The screen could not change: \(error.localizedDescription)") }
            }
        }
    }

    func requestKeyframe() { queue.async { self.forceKeyframe = true } }

    func ack(_ n: UInt32) { queue.async { self.inFlight[n] = nil } }

    func stop() {
        queue.sync { stopped = true }
        generation.withLock { $0 &+= 1 }
        enqueue { [self] in
            let s: SCStream? = queue.sync {
                let s = stream
                stream = nil
                if let e = encoder { VTCompressionSessionInvalidate(e) }
                encoder = nil
                return s
            }
            try? await s?.stopCapture()
        }
    }

    // MARK: Setup

    private func configure(_ r: ScreenRequest, restart: Bool) async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == r.display })
                ?? content.displays.first(where: { CGDisplayIsMain($0.displayID) != 0 }) ?? content.displays.first else {
            throw NSError(domain: "Ferry", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display to capture"])
        }
        let bounds = CGDisplayBounds(display.displayID)
        let reg = r.region ?? NormalizedRect(x: 0, y: 0, width: 1, height: 1)
        let source = CGRect(x: reg.x * bounds.width, y: reg.y * bounds.height, width: reg.width * bounds.width, height: reg.height * bounds.height)
        let size = ScreenStreamer.outputSize(region: source.size, request: r)
        let config = SCStreamConfiguration()
        config.width = Int(size.width)
        config.height = Int(size.height)
        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        config.queueDepth = 3
        config.showsCursor = true
        config.sourceRect = source
        config.colorSpaceName = CGColorSpace.itur_709

        guard !isStopped else { return }
        let current = queue.sync { stream }
        if restart || current == nil {
            // The old capture is detached and stopped before the display changes, so none of its frames can be
            // labelled with the new display.
            if let old = current {
                // Frames of the old capture will never be acknowledged; forget them so the new one is not held back.
                queue.sync { stream = nil; inFlight = [:] }
                generation.withLock { $0 &+= 1 }
                try? await old.stopCapture()
            }
            guard !isStopped else { return }
            queue.sync {
                displayID = display.displayID
                displayBounds = bounds
                region = reg
                request = r
            }
            let filter = SCContentFilter(display: display, excludingWindows: [])
            let s = SCStream(filter: filter, configuration: config, delegate: self)
            try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
            try queue.sync {
                try makeEncoder(size: size, quality: r.quality)
                stream = s
                forceKeyframe = true
                lastSentRegion = nil
            }
            try await s.startCapture()
            // Stopped while starting: do not leave a capture running that nobody tracks.
            if isStopped { try? await s.stopCapture() }
        } else {
            // Same display: the region each frame shows comes from the frame itself.
            queue.sync {
                region = reg
                request = r
            }
            try await current?.updateConfiguration(config)
        }
    }

    static func outputSize(region: CGSize, request r: ScreenRequest) -> CGSize {
        let cap: CGSize = switch r.quality {
        case .saver: CGSize(width: 1280, height: 720)
        case .sharp: CGSize(width: 2560, height: 1440)
        case .balanced, .automatic: CGSize(width: 1920, height: 1080)
        }
        let maxW = min(CGFloat(max(r.maxWidth, 320)), cap.width), maxH = min(CGFloat(max(r.maxHeight, 240)), cap.height)
        let aspect = region.width / max(region.height, 1)
        var w = maxW, h = maxW / aspect
        if h > maxH { h = maxH; w = maxH * aspect }
        func even(_ v: CGFloat) -> CGFloat { CGFloat(Int(v) & ~1) }
        return CGSize(width: max(even(w), 64), height: max(even(h), 64))
    }

    private func makeEncoder(size: CGSize, quality: ScreenRequest.Quality) throws {
        if let e = encoder { VTCompressionSessionInvalidate(e) }
        encoder = nil
        outputSize = size
        let spec: [CFString: Any] = [
            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
        ]
        for (c, type) in [(VideoFrame.Codec.hevc, kCMVideoCodecType_HEVC), (.h264, kCMVideoCodecType_H264)] {
            var session: VTCompressionSession?
            let status = VTCompressionSessionCreate(allocator: nil, width: Int32(size.width), height: Int32(size.height), codecType: type,
                                                    encoderSpecification: spec as CFDictionary, imageBufferAttributes: nil,
                                                    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
            guard status == noErr, let s = session else { continue }
            let bitrate: Int = switch quality {
            case .saver: 3_000_000
            case .sharp: 12_000_000
            case .balanced, .automatic: 8_000_000
            }
            let props: [CFString: Any] = [
                kVTCompressionPropertyKey_RealTime: true,
                kVTCompressionPropertyKey_AllowFrameReordering: false,
                kVTCompressionPropertyKey_ProfileLevel: c == .hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel,
                kVTCompressionPropertyKey_AverageBitRate: bitrate,
                kVTCompressionPropertyKey_ExpectedFrameRate: 60,
                kVTCompressionPropertyKey_MaxKeyFrameInterval: 100_000,
                kVTCompressionPropertyKey_ColorPrimaries: kCVImageBufferColorPrimaries_ITU_R_709_2,
                kVTCompressionPropertyKey_TransferFunction: kCVImageBufferTransferFunction_ITU_R_709_2,
                kVTCompressionPropertyKey_YCbCrMatrix: kCVImageBufferYCbCrMatrix_ITU_R_709_2,
            ]
            for (k, v) in props { VTSessionSetProperty(s, key: k, value: v as CFTypeRef) }
            VTCompressionSessionPrepareToEncodeFrames(s)
            encoder = s
            codec = c
            return
        }
        throw NSError(domain: "Ferry", code: 2, userInfo: [NSLocalizedDescriptionKey: "No hardware video encoder"])
    }

    // MARK: Frames

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, !stopped, stream === self.stream, let encoder, sample.isValid,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let info = attachments.first,
              let statusRaw = info[.status] as? Int, SCFrameStatus(rawValue: statusRaw) == .complete,
              let pixels = CMSampleBufferGetImageBuffer(sample) else { return }
        // Drop before encoding while the phone has not shown the last two frames. They never age out; a phone
        // that stops acknowledging for 3 s ends the stream instead of letting frames pile up.
        let now = ProcessInfo.processInfo.systemUptime
        if let oldest = inFlight.values.min(), now - oldest > 3 {
            stopped = true
            generation.withLock { $0 &+= 1 }
            onError("The phone stopped showing the screen. Open Screen again.")
            onEnded()
            return
        }
        if inFlight.count >= 2 { return }

        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
        let captureNs = UInt64(max(0, CMTimeGetSeconds(pts)) * 1e9)
        let cursor = cursorPosition()
        // The region this frame actually shows: ScreenCaptureKit applies a new source rect a few frames late.
        let frameRegion = shownRegion(info) ?? region
        let regionChanged = lastSentRegion.map { ScreenStreamer.differs($0, frameRegion) } ?? true
        let key = forceKeyframe || regionChanged
        forceKeyframe = false
        lastSentRegion = frameRegion
        number &+= 1
        let n = number
        let display = displayID, size = outputSize, c = codec
        let gen = generation.withLock { $0 }
        inFlight[n] = now
        let props: CFDictionary? = key ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
        VTCompressionSessionEncodeFrame(encoder, imageBuffer: pixels, presentationTimeStamp: pts, duration: .invalid,
                                        frameProperties: props, infoFlagsOut: nil) { [weak self] status, _, encoded in
            guard let self else { return }
            guard self.generation.withLock({ $0 }) == gen else {
                self.queue.async { self.inFlight[n] = nil }
                return
            }
            guard status == noErr, let encoded, let frame = ScreenStreamer.frame(
                from: encoded, number: n, codec: c, captureTime: captureNs, display: display, region: frameRegion,
                size: size, cursor: cursor) else {
                self.queue.async { self.inFlight[n] = nil; self.forceKeyframe = true }
                return
            }
            self.send(frame)
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        // Only the live capture's failure matters; a replaced one stopping is expected. The stop can come before
        // macOS reports an unplugged display gone, so look again a second later: by then the display is offline
        // or the phone has already moved the capture to another one, and neither needs an error.
        queue.asyncAfter(deadline: .now() + 1) { [self] in
            guard stream === self.stream, !stopped, CGDisplayIsOnline(displayID) != 0 else { return }
            stopped = true
            generation.withLock { $0 &+= 1 }
            onError("The screen stopped: \(error.localizedDescription)")
            // Ends the stream as well, so the phone's Screen shows it stopped instead of a frozen picture.
            onEnded()
        }
    }

    /// The captured rectangle from the frame's own info, normalised to the display.
    private func shownRegion(_ info: [SCStreamFrameInfo: Any]) -> NormalizedRect? {
        guard let dict = info[.screenRect] as? NSDictionary, let r = CGRect(dictionaryRepresentation: dict as CFDictionary),
              displayBounds.width > 0, displayBounds.height > 0 else { return nil }
        var local = r
        if !displayBounds.contains(CGPoint(x: r.midX, y: r.midY)), r.maxX <= displayBounds.width + 1 { local = r } else {
            local = r.offsetBy(dx: -displayBounds.minX, dy: -displayBounds.minY)
        }
        let x = min(max(local.minX / displayBounds.width, 0), 1), y = min(max(local.minY / displayBounds.height, 0), 1)
        let w = min(max(local.width / displayBounds.width, 0.01), 1 - x), h = min(max(local.height / displayBounds.height, 0.01), 1 - y)
        return NormalizedRect(x: x, y: y, width: w, height: h)
    }

    private static func differs(_ a: NormalizedRect, _ b: NormalizedRect) -> Bool {
        abs(a.x - b.x) > 0.02 || abs(a.y - b.y) > 0.02 || abs(a.width - b.width) > 0.02 || abs(a.height - b.height) > 0.02
    }

    private func cursorPosition() -> (Float, Float) {
        let p = CGEvent(source: nil)?.location ?? .zero
        guard displayBounds.contains(p) else { return (-1, -1) }
        return (Float((p.x - displayBounds.minX) / displayBounds.width), Float((p.y - displayBounds.minY) / displayBounds.height))
    }

    static func frame(from sample: CMSampleBuffer, number: UInt32, codec: VideoFrame.Codec, captureTime: UInt64, display: UInt32,
                      region: NormalizedRect, size: CGSize, cursor: (Float, Float)) -> VideoFrame? {
        guard let block = CMSampleBufferGetDataBuffer(sample) else { return nil }
        var length = 0
        var pointer: UnsafeMutablePointer<CChar>?
        guard CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &pointer) == noErr,
              let pointer else { return nil }
        let payload = Data(bytes: pointer, count: length)
        let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[CFString: Any]]
        let notSync = attachments?.first?[kCMSampleAttachmentKey_NotSync] as? Bool ?? false
        var sets: [Data] = []
        if !notSync, let format = CMSampleBufferGetFormatDescription(sample) {
            sets = parameterSets(format, codec: codec)
        }
        return VideoFrame(number: number, isKeyframe: !notSync, codec: codec, captureTime: captureTime, display: display,
                          region: region, width: UInt16(size.width), height: UInt16(size.height),
                          cursorX: cursor.0, cursorY: cursor.1, parameterSets: sets, payload: payload)
    }

    private static func parameterSets(_ format: CMFormatDescription, codec: VideoFrame.Codec) -> [Data] {
        var count = 0
        var out: [Data] = []
        let get: (Int, UnsafeMutablePointer<UnsafePointer<UInt8>?>, UnsafeMutablePointer<Int>, UnsafeMutablePointer<Int>?) -> OSStatus = { i, ptr, size, countOut in
            codec == .hevc
                ? CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(format, parameterSetIndex: i, parameterSetPointerOut: ptr, parameterSetSizeOut: size, parameterSetCountOut: countOut, nalUnitHeaderLengthOut: nil)
                : CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: i, parameterSetPointerOut: ptr, parameterSetSizeOut: size, parameterSetCountOut: countOut, nalUnitHeaderLengthOut: nil)
        }
        var p: UnsafePointer<UInt8>?
        var size = 0
        guard get(0, &p, &size, &count) == noErr else { return [] }
        for i in 0..<count {
            if get(i, &p, &size, nil) == noErr, let p { out.append(Data(bytes: p, count: size)) }
        }
        return out
    }
}
