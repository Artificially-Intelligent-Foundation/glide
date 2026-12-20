import CoreGraphics
import CoreMedia
import Foundation
import GlideCore
import ScreenCaptureKit
import VideoToolbox

/// Keeps a short ring of recent frames from a continuous SCStream, so a decision
/// always sees the freshest picture (and knows whether the screen is still moving).
public final class ScreenWatcher: NSObject, SCStreamOutput, SCStreamDelegate {
    public struct Snapshot: Sendable {
        public let image: CGImage
        public let screenSize: CGSize
        public let capturedAt: Date
        /// Fraction of the picture that differs from the previous frame.
        public let changedRatio: Double
        /// True when two consecutive frames were essentially identical.
        public let settled: Bool
    }

    public static let shared = ScreenWatcher()

    public var fps: Int = 6

    private var stream: SCStream?
    private var screenSize: CGSize = .zero
    private var latest: Snapshot?
    private var lastTiny: [UInt8]?
    private let lock = NSLock()
    private var starting = false

    private override init() { super.init() }

    // MARK: Lifecycle

    public func start() {
        lock.lock()
        if stream != nil || starting { lock.unlock(); return }
        starting = true
        lock.unlock()

        Task { [weak self] in
            guard let self else { return }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false,
                                                                                   onScreenWindowsOnly: true)
                let ownBundle = Bundle.main.bundleIdentifier
                let ownWindows = content.windows.filter {
                    $0.owningApplication?.bundleIdentifier == ownBundle
                }
                let mainID = CGMainDisplayID()
                guard let display = content.displays.first(where: { $0.displayID == mainID })
                        ?? content.displays.first else { return }

                let filter = SCContentFilter(display: display, excludingWindows: ownWindows)
                let configuration = SCStreamConfiguration()
                configuration.width = display.width
                configuration.height = display.height
                configuration.showsCursor = false
                configuration.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(max(1, self.fps)))
                configuration.pixelFormat = kCVPixelFormatType_32BGRA

                let bounds = CGDisplayBounds(display.displayID)
                self.screenSize = bounds.width > 0 ? bounds.size
                                                   : CGSize(width: display.width, height: display.height)

                let stream = SCStream(filter: filter, configuration: configuration, delegate: self)
                try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: .global(qos: .userInitiated))
                try await stream.startCapture()

                self.lock.lock()
                self.stream = stream
                self.starting = false
                self.lock.unlock()
                Log.info("screen watcher started (\(self.fps) fps)")
            } catch {
                self.lock.lock(); self.starting = false; self.lock.unlock()
                Log.warn("screen watcher unavailable: \(error.localizedDescription)")
            }
        }
    }

    public func stop() {
        lock.lock()
        let running = stream
        stream = nil
        lock.unlock()
        Task { try? await running?.stopCapture() }
    }

    // MARK: Reading

    public func latestSnapshot(maxAge: TimeInterval = 0.4) -> Snapshot? {
        lock.lock(); defer { lock.unlock() }
        guard let latest, Date().timeIntervalSince(latest.capturedAt) <= maxAge else { return nil }
        return latest
    }

    /// Waits until the picture stops changing (or the timeout), so a decision is
    /// never made on a frame caught mid-animation.
    public func waitUntilSettled(timeout: TimeInterval = 1.2) async -> Snapshot? {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let snapshot = latestSnapshot(), snapshot.settled { return snapshot }
            try? await Task.sleep(nanoseconds: 60_000_000)
        }
        return latestSnapshot()
    }

    // MARK: SCStreamOutput

    public func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                       of type: SCStreamOutputType) {
        guard type == .screen, sampleBuffer.isValid,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        var image: CGImage?
        guard VTCreateCGImageFromCVPixelBuffer(pixelBuffer, options: nil, imageOut: &image) == noErr,
              let image else { return }

        let tiny = ScreenWatcher.tiny(image)
        lock.lock()
        let previous = lastTiny
        lastTiny = tiny
        let ratio = previous.map { ScreenWatcher.difference($0, tiny) } ?? 1
        let snapshot = Snapshot(image: image, screenSize: screenSize, capturedAt: Date(),
                                changedRatio: ratio, settled: ratio < 0.004)
        latest = snapshot
        lock.unlock()
    }

    public func stream(_ stream: SCStream, didStopWithError error: Error) {
        Log.warn("screen watcher stopped: \(error.localizedDescription)")
        lock.lock(); self.stream = nil; lock.unlock()
    }

    // MARK: Motion metric

    private static func tiny(_ image: CGImage) -> [UInt8] {
        let size = 32
        var pixels = [UInt8](repeating: 0, count: size * size)
        guard let context = CGContext(data: &pixels, width: size, height: size,
                                      bitsPerComponent: 8, bytesPerRow: size,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return pixels }
        context.interpolationQuality = .low
        context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
        return pixels
    }

    private static func difference(_ a: [UInt8], _ b: [UInt8]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 1 }
        var changed = 0
        for index in a.indices where abs(Int(a[index]) - Int(b[index])) > 12 { changed += 1 }
        return Double(changed) / Double(a.count)
    }
}
