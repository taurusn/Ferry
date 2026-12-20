import AVFoundation
import CoreMedia
import Network
import Synchronization
import UIKit
import FerryKit

/// Receives the Mac's screen on its own encrypted channel and shows it (PRD 6.5).
///
/// Frames are decoded by `AVSampleBufferDisplayLayer` straight from the channel's queue, never through the main
/// thread. P-frames are dropped until a keyframe arrives; every shown frame is acknowledged so at most two are
/// in flight.
@MainActor @Observable
final class ScreenSession {
    enum State: Equatable { case idle, starting, streaming, failed(String) }

    private(set) var state: State = .idle
    private(set) var fps: Double = 0
    private(set) var latencyMs: Double?
    /// The display region the newest frame shows, for mapping touches (0...1 of the display).
    private(set) var shownRegion = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    private(set) var cursor: CGPoint?
    private(set) var frameSize = CGSize(width: 16, height: 9)
    private(set) var zoom: Double = 1
    private(set) var request: ScreenRequest?
    /// The display the newest frame shows. Touches go there, so they always land on what the picture shows,
    /// even while a switch is under way (PRD SCR-5).
    private(set) var shownDisplay: UInt32?

    let layer = AVSampleBufferDisplayLayer()
    private var sink: VideoSink?
    private var channel: SecureChannel?
    private var generation = 0
    private weak var source: MacConnection?
    private var sourceEpoch = 0
    private var firstFrame: Task<Void, Never>?

    private var currentSource: MacConnection? {
        guard let source, source === AppModel.shared.connection, source.sessionEpoch == sourceEpoch else { return nil }
        return source
    }
    private var lastRegionSend = Date.distantPast

    var display: UInt32 { request?.display ?? 0 }

    func start(connection: MacConnection, maxPixels: CGSize, quality: ScreenRequest.Quality = .automatic, display chosen: UInt32? = nil) {
        guard state == .idle || { if case .failed = state { return true }; return false }() else { return }
        guard let welcome = connection.welcome else { return }
        guard connection.permissions.contains(.screen) else {
            state = .failed(String(localized: "Screen is off for this phone. Turn it on in Ferry Host's settings on the Mac."))
            return
        }
        source = connection
        sourceEpoch = connection.sessionEpoch
        let displayID = DisplayInfo.resolve(chosen, in: connection.displays)?.id ?? 0
        let req = ScreenRequest(display: displayID, region: nil, maxWidth: Int(maxPixels.width), maxHeight: Int(maxPixels.height), quality: quality)
        request = req
        zoom = 1
        shownDisplay = nil
        state = .starting
        generation += 1
        let gen = generation
        Task {
            do {
                guard gen == generation, currentSource === connection else { return }
                let response = try await connection.run(.startScreen(req))
                guard gen == generation, currentSource === connection else { return }
                guard case .screenStarted(let token) = response else {
                    state = .failed(String(localized: "The screen did not start."))
                    return
                }
                openChannel(connection: connection, welcome: welcome, token: token, gen: gen)
            } catch let f as CommandFailure {
                guard gen == generation else { return }
                state = .failed(f.message)
            } catch {
                guard gen == generation else { return }
                state = .failed(String(localized: "The screen did not start."))
            }
        }
    }

    private func openChannel(connection: MacConnection, welcome: Welcome, token: Data, gen: Int) {
        guard let link = connection.openLink(serviceClass: .interactiveVideo) else { state = .failed(String(localized: "Lost the Mac.")); return }
        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .video, remoteStatic: connection.mac.publicKey),
                                          localStatic: AppModel.shared.identity, label: "ferry.phone.video") else {
            state = .failed(String(localized: "The screen did not start."))
            return
        }
        let sink = VideoSink(layer: layer, channel: ch, clockOffset: { connection.clockOffset })
        self.sink = sink
        channel = ch
        // A successful start command still needs a decodable picture. Limit
        // this timer to startup so a static desktop can stay still indefinitely.
        firstFrame = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(12)) } catch { return }
            guard let self, self.generation == gen, self.state == .starting else { return }
            self.stop()
            self.state = .failed(String(localized: "No picture arrived from the Mac. Try again."))
        }
        layer.videoGravity = .resizeAspect
        layer.sampleBufferRenderer.flush()
        ch.start(.init(ready: { _ in
            let hello = Hello(role: .video, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
                              deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token)
            ch.send(.hello, json: hello)
        }))
        nonisolated(unsafe) weak var me = self
        ch.attach(frames: { frame in sink.handle(frame) }, closed: { _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let s = me, s.generation == gen, s.channel === ch else { return }
                    if s.state == .streaming || s.state == .starting { s.state = .failed(String(localized: "The screen stopped. Tap to try again.")) }
                    s.firstFrame?.cancel()
                    s.firstFrame = nil
                    s.sink?.invalidate()
                    s.sink = nil
                    s.channel = nil
                    s.layer.sampleBufferRenderer.flush(removingDisplayedImage: true, completionHandler: nil)
                }
            }
        })
        sink.onStats = { stats in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let s = me, s.generation == gen, s.channel === ch else { return }
                    s.firstFrame?.cancel()
                    s.firstFrame = nil
                    s.state = .streaming
                    s.shownDisplay = stats.display
                    s.fps = stats.fps
                    s.latencyMs = stats.latencyMs
                    s.shownRegion = stats.region
                    s.cursor = stats.cursor
                    s.frameSize = stats.size
                    s.followPointer()
                }
            }
        }
        // Only this screen's own sink can ask its own connection for a keyframe.
        sink.onNeedKeyframe = { [weak connection] in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let s = me, s.generation == gen, s.channel === ch, let connection,
                          AppModel.shared.connection === connection else { return }
                    connection.perform(.requestKeyframe)
                }
            }
        }
    }

    /// Shows another display or quality. A running stream changes in place through the Mac's update path, which
    /// stops the old capture before the new one starts; otherwise the screen starts afresh.
    func change(connection: MacConnection, maxPixels: CGSize, quality: ScreenRequest.Quality, display chosen: UInt32?) {
        guard currentSource === connection, state == .streaming, channel != nil, var req = request else {
            stop()
            start(connection: connection, maxPixels: maxPixels, quality: quality, display: chosen)
            return
        }
        let target = DisplayInfo.resolve(chosen, in: connection.displays)?.id ?? req.display
        guard target != req.display || quality != req.quality else { return }
        req.display = target
        req.quality = quality
        req.region = nil
        zoom = 1
        request = req
        connection.perform(.updateScreen(req))
    }

    func stop() {
        generation += 1
        firstFrame?.cancel()
        firstFrame = nil
        sink?.invalidate()
        channel?.close()
        channel = nil
        sink = nil
        if state != .idle { currentSource?.perform(.stopScreen) }
        source = nil
        request = nil
        shownDisplay = nil
        cursor = nil
        zoom = 1
        state = .idle
        layer.sampleBufferRenderer.flush(removingDisplayedImage: true, completionHandler: nil)
    }

    // MARK: Zoom (PRD SCR-4): the zoomed region follows the pointer and is captured at full resolution.

    func setZoom(_ z: Double) {
        zoom = min(max(z, 1), 4)
        sendRegion(force: true)
    }

    private func followPointer() {
        guard zoom > 1.01, let c = cursor, let req = request, let r = req.region else { return }
        // Move the region when the pointer leaves its middle 60 percent.
        let inner = CGRect(x: r.x + r.width * 0.2, y: r.y + r.height * 0.2, width: r.width * 0.6, height: r.height * 0.6)
        if !inner.contains(c) { sendRegion(force: false) }
    }

    private func sendRegion(force: Bool) {
        guard var req = request else { return }
        guard force || Date().timeIntervalSince(lastRegionSend) > 0.1 else { return }
        lastRegionSend = Date()
        if zoom <= 1.01 {
            req.region = nil
        } else {
            let w = 1 / zoom, h = 1 / zoom
            let c = cursor ?? CGPoint(x: 0.5, y: 0.5)
            let x = min(max(c.x - w / 2, 0), 1 - w), y = min(max(c.y - h / 2, 0), 1 - h)
            req.region = NormalizedRect(x: x, y: y, width: w, height: h)
        }
        request = req
        currentSource?.perform(.updateScreen(req))
    }

    /// Maps a point in the picture (0...1 of the visible video) to the display (0...1).
    func displayPoint(fromPicture u: CGPoint) -> CGPoint {
        let r = shownRegion
        return CGPoint(x: min(max(r.x + u.x * r.width, 0), 1), y: min(max(r.y + u.y * r.height, 0), 1))
    }
}

/// Decodes on the channel's queue; reports stats to the main thread a few times a second.
final class VideoSink: @unchecked Sendable {
    struct Stats { var fps: Double; var latencyMs: Double?; var display: UInt32; var region: NormalizedRect; var cursor: CGPoint?; var size: CGSize }

    private let layer: AVSampleBufferDisplayLayer
    private weak var channel: SecureChannel?
    private let clockOffset: @MainActor () -> Int64?
    /// Written on the main thread, read on the channel's queue.
    private let offset = Mutex<Int64?>(nil)
    private var format: CMVideoFormatDescription?
    // The network queue must not put the old desktop back after stop cleared it.
    private let accepting = Mutex(true)
    func invalidate() { accepting.withLock { $0 = false } }

    private var waitingForKeyframe = true
    private var lastNumber: UInt32 = 0
    private var frames = 0
    private var windowStart = CACurrentMediaTime()
    private var latencies: [Double] = []
    private var fps: Double = 0
    /// What the last report said the picture shows; a frame showing something else is reported at once.
    private var reported: (display: UInt32, region: NormalizedRect, width: UInt16, height: UInt16)?
    private var lastKeyframeAsk = 0.0
    var onStats: (@Sendable (Stats) -> Void)?
    var onNeedKeyframe: (@Sendable () -> Void)?

    init(layer: AVSampleBufferDisplayLayer, channel: SecureChannel, clockOffset: @escaping @MainActor () -> Int64?) {
        self.layer = layer
        self.channel = channel
        self.clockOffset = clockOffset
    }

    func handle(_ frame: Frame) {
        guard frame.type == .videoFrame, let v = try? VideoFrame(decoding: frame.payload) else { return }
        if v.isKeyframe {
            format = VideoSink.formatDescription(v)
            waitingForKeyframe = format == nil
        } else if v.number != lastNumber &+ 1 {
            // A gap breaks the chain of references until the next keyframe.
            waitingForKeyframe = true
        }
        lastNumber = v.number
        if layer.sampleBufferRenderer.status == .failed {
            accepting.withLock { if $0 { layer.sampleBufferRenderer.flush() } }
            waitingForKeyframe = true
        }
        guard !waitingForKeyframe, let format, let sample = VideoSink.sampleBuffer(v.payload, format: format) else {
            askKeyframe()
            ack(v)
            return
        }
        accepting.withLock { if $0 { layer.sampleBufferRenderer.enqueue(sample) } }
        ack(v)
        stats(v)
    }

    private func ack(_ v: VideoFrame) {
        channel?.send(Frame(.videoAck, VideoAck(number: v.number, shownAt: monotonicNanos()).encoded()))
    }

    private func askKeyframe() {
        let now = CACurrentMediaTime()
        guard now - lastKeyframeAsk > 0.5 else { return }
        lastKeyframeAsk = now
        onNeedKeyframe?()
    }

    private func stats(_ v: VideoFrame) {
        frames += 1
        if let offset = offset.withLock({ $0 }) {
            let ms = Double(Int64(bitPattern: monotonicNanos()) - (Int64(bitPattern: v.captureTime) - offset)) / 1e6
            if ms > -100, ms < 3000 { latencies.append(ms) }
        }
        let now = CACurrentMediaTime()
        // Touches map through the display, region and size, so a change of any of them cannot wait for the window.
        let moved = reported.map { $0.display != v.display || $0.region != v.region || $0.width != v.width || $0.height != v.height } ?? true
        guard moved || now - windowStart >= 0.5 else { return }
        if now - windowStart >= 0.5 {
            fps = Double(frames) / (now - windowStart)
            frames = 0
            windowStart = now
        }
        reported = (v.display, v.region, v.width, v.height)
        let sorted = latencies.sorted()
        latencies.removeAll(keepingCapacity: true)
        let latency = sorted.isEmpty ? nil : sorted[sorted.count / 2]
        let cursor = v.cursorX >= 0 ? CGPoint(x: Double(v.cursorX), y: Double(v.cursorY)) : nil
        onStats?(Stats(fps: fps, latencyMs: latency, display: v.display, region: v.region, cursor: cursor,
                       size: CGSize(width: Int(v.width), height: Int(v.height))))
        let getter = clockOffset
        DispatchQueue.main.async { [weak self] in
            let o = MainActor.assumeIsolated { getter() }
            self?.offset.withLock { $0 = o }
        }
    }

    static func formatDescription(_ v: VideoFrame) -> CMVideoFormatDescription? {
        guard !v.parameterSets.isEmpty else { return nil }
        let joined = v.parameterSets.reduce(Data(), +)
        var offsets: [Int] = []
        var o = 0
        for p in v.parameterSets { offsets.append(o); o += p.count }
        let sizes = v.parameterSets.map(\.count)
        var out: CMVideoFormatDescription?
        joined.withUnsafeBytes { raw in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return }
            let pointers = offsets.map { UnsafePointer(base + $0) }
            pointers.withUnsafeBufferPointer { ptrs in
                sizes.withUnsafeBufferPointer { sz in
                    if v.codec == .hevc {
                        CMVideoFormatDescriptionCreateFromHEVCParameterSets(allocator: nil, parameterSetCount: pointers.count,
                                                                            parameterSetPointers: ptrs.baseAddress!, parameterSetSizes: sz.baseAddress!,
                                                                            nalUnitHeaderLength: 4, extensions: nil, formatDescriptionOut: &out)
                    } else {
                        CMVideoFormatDescriptionCreateFromH264ParameterSets(allocator: nil, parameterSetCount: pointers.count,
                                                                            parameterSetPointers: ptrs.baseAddress!, parameterSetSizes: sz.baseAddress!,
                                                                            nalUnitHeaderLength: 4, formatDescriptionOut: &out)
                    }
                }
            }
        }
        return out
    }

    static func sampleBuffer(_ payload: Data, format: CMVideoFormatDescription) -> CMSampleBuffer? {
        var block: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: payload.count, blockAllocator: nil,
                                                 customBlockSource: nil, offsetToData: 0, dataLength: payload.count, flags: 0,
                                                 blockBufferOut: &block) == noErr, let block else { return nil }
        let copied = payload.withUnsafeBytes { raw in
            CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: payload.count)
        }
        guard copied == noErr else { return nil }
        var sample: CMSampleBuffer?
        var size = payload.count
        guard CMSampleBufferCreateReady(allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: 1,
                                        sampleTimingEntryCount: 0, sampleTimingArray: nil, sampleSizeEntryCount: 1,
                                        sampleSizeArray: &size, sampleBufferOut: &sample) == noErr, let sample else { return nil }
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true), CFArrayGetCount(attachments) > 0 {
            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
            CFDictionarySetValue(dict, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
        }
        return sample
    }
}
