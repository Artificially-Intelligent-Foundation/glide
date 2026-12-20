import AVFoundation
import Foundation
import GlideCore

/// Drives the pill's voice mode: microphone, Moonshine streaming, waveform
/// levels, and the final transcript hand-off.
@MainActor
public final class VoiceController {
    public enum State: Equatable {
        case off
        case preparing(Double)      // 0...1 of the model download
        case listening
        case failed(String)
    }

    public private(set) var state: State = .off {
        didSet { onChange?() }
    }
    public private(set) var partial: String = "" {
        didSet { onChange?() }
    }
    public private(set) var levels: [CGFloat] = Array(repeating: 0, count: 48)

    public var onChange: (() -> Void)?
    /// Fires as soon as the user starts talking, for barge-in.
    public var onSpeechStarted: (() -> Void)?
    /// Every finished line while the call is open.
    public var onUtterance: ((String) -> Void)?

    private let capture = MicrophoneCapture()
    private let stream = MoonshineStream()
    private var smoothed: CGFloat = 0
    private var isRunning = false
    private var lastLevelPublish = CFAbsoluteTimeGetCurrent()
    private var pendingLine: String?
    private var pendingLineWork: DispatchWorkItem?

    public init() {
        stream.onPartial = { [weak self] text in self?.handlePartial(text) }
        stream.onLine = { [weak self] text in self?.handleLine(text) }
        stream.onProgress = { [weak self] fraction in self?.state = .preparing(fraction) }
        stream.onFailure = { [weak self] message in self?.fail(message) }

        capture.onLevel = { [weak self] rms in self?.handleLevel(rms) }
        capture.onSamples = { [weak self] samples in self?.stream.feed(samples) }
    }

    public var isActive: Bool {
        switch state {
        case .preparing, .listening: return true
        case .off, .failed: return false
        }
    }

    public func toggle() {
        if isActive { stop() } else { Task { await start() } }
    }

    public func start() async {
        guard !isRunning else { return }
        isRunning = true
        partial = ""
        state = .preparing(0)

        guard await requestMicrophone() else { fail("Microphone access is off."); return }
        if Task.isCancelled { stop(); return }

        do {
            try await stream.prepare()
            guard isRunning else { return }
            try capture.start()
            state = .listening
        } catch {
            fail(error.localizedDescription)
        }
    }

    public func stop() {
        guard isRunning || state != .off else { return }
        pendingLineWork?.cancel()
        pendingLine = nil
        isRunning = false
        capture.stop()
        let stream = self.stream
        DispatchQueue.global(qos: .userInitiated).async { stream.stop() }
        partial = ""
        smoothed = 0
        levels = Array(repeating: 0, count: levels.count)
        state = .off
    }

    // MARK: Internals

    /// A call stays open: every line is a new utterance. Hold it for a beat;
    /// a breath is not the end of a sentence.
    private func handleLine(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        pendingLine = trimmed
        pendingLineWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let line = self.pendingLine else { return }
            self.pendingLine = nil
            self.partial = line
            self.onUtterance?(line)
        }
        pendingLineWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)
    }

    private func handlePartial(_ text: String) {
        // Speech resumed while a line was being held back: keep listening.
        if !text.isEmpty, pendingLine != nil {
            pendingLineWork?.cancel()
            pendingLine = nil
        }
        let wasEmpty = partial.isEmpty
        partial = text
        if wasEmpty, !text.isEmpty { onSpeechStarted?() }
    }

    private func handleLevel(_ rms: Float) {
        // Fast attack, slow release, so the bars feel like a voice meter.
        let target = min(1, CGFloat(sqrt(max(0, rms) * 6)))
        smoothed = target > smoothed ? target : smoothed * 0.82 + target * 0.18

        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastLevelPublish > 1.0 / 45.0 else { return }
        lastLevelPublish = now

        var next = levels
        next.removeFirst()
        next.append(smoothed)
        levels = next
    }

    private func fail(_ message: String) {
        isRunning = false
        capture.stop()
        stream.stop()
        state = .failed(message)
        Log.error("voice: \(message)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, case .failed = self.state else { return }
            self.state = .off
        }
    }

    private func requestMicrophone() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    continuation.resume(returning: granted)
                }
            }
        default: return false
        }
    }
}
