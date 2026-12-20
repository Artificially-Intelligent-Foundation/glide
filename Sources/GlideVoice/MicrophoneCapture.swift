import AVFoundation
import Foundation

/// Owns the input device: meters the waveform and hands 16 kHz mono samples to
/// the transcriber. Moonshine's own `MicTranscriber` would hide the levels.
final class MicrophoneCapture {
    private let engine = AVAudioEngine()
    private var converter: AVAudioConverter?
    private let target = AVAudioFormat(commonFormat: .pcmFormatFloat32,
                                       sampleRate: 16_000,
                                       channels: 1,
                                       interleaved: false)!

    var onSamples: (([Float]) -> Void)?
    var onLevel: ((Float) -> Void)?

    func start() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw VoiceError.noInputDevice
        }
        guard let converter = AVAudioConverter(from: format, to: target) else {
            throw VoiceError.converterUnavailable
        }
        self.converter = converter

        input.installTap(onBus: 0, bufferSize: 1_024, format: format) { [weak self] buffer, _ in
            self?.handle(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw VoiceError.engineFailed(error.localizedDescription)
        }
    }

    func stop() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        converter = nil
    }

    private func handle(_ buffer: AVAudioPCMBuffer) {
        guard let channel = buffer.floatChannelData?[0] else { return }
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return }

        var sum: Float = 0
        for index in 0..<frames { sum += channel[index] * channel[index] }
        onLevel?(sqrt(sum / Float(frames)))

        guard let converter, let output = makeBuffer(frames: frames) else { return }
        var supplied = false
        var conversionError: NSError?
        converter.convert(to: output, error: &conversionError) { _, status in
            if supplied {
                status.pointee = .noDataNow
                return nil
            }
            supplied = true
            status.pointee = .haveData
            return buffer
        }
        guard conversionError == nil,
              output.frameLength > 0,
              let samples = output.floatChannelData?[0] else { return }
        onSamples?(Array(UnsafeBufferPointer(start: samples, count: Int(output.frameLength))))
    }

    private func makeBuffer(frames: Int) -> AVAudioPCMBuffer? {
        let ratio = target.sampleRate / 48_000
        let capacity = AVAudioFrameCount(max(64, Double(frames) * ratio + 64))
        return AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity)
    }
}
