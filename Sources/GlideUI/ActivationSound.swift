import AppKit
import AVFoundation
import GlideCore

/// Short chime when the call opens. Trimmed so it starts on the first frame.
@MainActor
public final class ActivationSound {
    public static let shared = ActivationSound()
    private var player: AVAudioPlayer?

    private init() {}

    public func play() {
        guard let url = Bundle.module.url(forResource: "activation", withExtension: "m4a",
                                          subdirectory: "Sounds")
                ?? Bundle.module.url(forResource: "activation", withExtension: "m4a")
        else {
            Log.warn("activation sound missing")
            return
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.volume = 0.55
            player.prepareToPlay()
            player.play()
            self.player = player
        } catch {
            Log.warn("activation sound failed: \(error.localizedDescription)")
        }
    }
}
