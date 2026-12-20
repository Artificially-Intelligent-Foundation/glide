import Foundation
import MoonshineVoice

/// Thin wrapper over the Moonshine transcriber: download the model once, then
/// push audio in and receive partials plus VAD-completed lines.
final class MoonshineStream {
    private var transcriber: Transcriber?
    private var architecture: ModelArch?

    var onPartial: ((String) -> Void)?
    var onLine: ((String) -> Void)?
    var onProgress: ((Double) -> Void)?
    var onFailure: ((String) -> Void)?

    func prepare(architecture: ModelArch = .mediumStreaming) async throws {
        if transcriber != nil, self.architecture == architecture { return }

        let spec = ModelSpec.stt(language: "en", modelArch: architecture)
        let directory = try ModelCache.directory(for: spec)
        try await AssetDownloader().ensureModelPresent(root: directory, spec: spec) { [weak self] progress in
            let total = max(Double(progress.bytesTotal), 1)
            let fraction = min(1, Double(progress.bytesDownloaded) / total)
            Task { @MainActor in self?.onProgress?(fraction) }
        }

        // VAD tuning: a breath must not end the utterance. Higher threshold means
        // "only count speech when it is clearly speech"; the look-behind requires
        // a real pause before a phrase is considered finished.
        let options = [
            TranscriberOption(name: "vad_threshold", value: "0.65"),
            TranscriberOption(name: "vad_look_behind_sample_count", value: "16000"),
            TranscriberOption(name: "vad_max_segment_duration", value: "30"),
        ]
        let transcriber = try Transcriber(modelPath: directory.path,
                                          modelArch: architecture,
                                          options: options)
        try transcriber.addListener { [weak self] event in
            if let changed = event as? LineTextChanged {
                let text = changed.line.text
                Task { @MainActor in self?.onPartial?(text) }
            } else if let completed = event as? LineCompleted {
                let text = completed.line.text
                Task { @MainActor in self?.onLine?(text) }
            } else if let failure = event as? TranscriptError {
                let message = failure.error.localizedDescription
                Task { @MainActor in self?.onFailure?(message) }
            }
        }
        try transcriber.start()

        self.transcriber = transcriber
        self.architecture = architecture
    }

    func feed(_ samples: [Float]) {
        try? transcriber?.addAudio(samples, sampleRate: 16_000)
    }

    func stop() {
        try? transcriber?.stop()
        transcriber?.close()
        transcriber = nil
        architecture = nil
    }
}
