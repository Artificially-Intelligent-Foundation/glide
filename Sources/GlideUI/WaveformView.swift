import AppKit

/// 48-bar meter fed by the real RMS level of the microphone. When nobody is
/// speaking it keeps breathing, so the call never looks dead.
final class WaveformView: NSView {
    private var levels: [CGFloat] = Array(repeating: 0, count: 48)
    private var idlePhase: CGFloat = 0
    private var timer: Timer?
    private var active = false

    override var isFlipped: Bool { true }

    func update(_ levels: [CGFloat]) {
        self.levels = levels
        needsDisplay = true
    }

    func setActive(_ active: Bool) {
        self.active = active
        timer?.invalidate()
        timer = nil
        guard active else { needsDisplay = true; return }
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.idlePhase += 0.09
            self.needsDisplay = true
        }
    }

    private func isQuiet() -> Bool {
        levels.allSatisfy { $0 < 0.03 }
    }

    override func draw(_ dirtyRect: NSRect) {
        let count = levels.count
        guard count > 0, bounds.width > 0 else { return }
        let slot = bounds.width / CGFloat(count)
        let barWidth = max(1, slot * 0.62)
        let gap = max(0.5, slot - barWidth)
        let quiet = isQuiet()

        for index in 0..<count {
            var level = levels[index]
            var alpha: CGFloat = 0.30 + 0.70 * level

            if quiet {
                // Gentle travelling ripple when there is no speech.
                let wave = sin(idlePhase + CGFloat(index) * 0.33)
                level = 0.10 + 0.07 * wave
                alpha = 0.22 + 0.08 * wave
            }

            let height = max(2.5, level * bounds.height)
            let rect = NSRect(x: CGFloat(index) * (barWidth + gap),
                              y: (bounds.height - height) / 2,
                              width: barWidth,
                              height: height)
            NSColor.white.withAlphaComponent(alpha).setFill()
            NSBezierPath(roundedRect: rect,
                         xRadius: barWidth / 2,
                         yRadius: barWidth / 2).fill()
        }
    }
}
