import CoreGraphics
import Foundation

public enum SwipeDirection: String, Sendable {
    case left, right, up, down
}

/// Synthesises two-finger trackpad swipes as phased continuous scroll events,
/// which is what macOS interprets as page / space navigation.
public enum Gestures {
    public static func swipe(_ direction: SwipeDirection, distance: Double = 620, steps: Int = 6) {
        let sign: Double
        switch direction {
        case .left, .up: sign = -1
        case .right, .down: sign = 1
        }

        let horizontal = (direction == .left || direction == .right)
        ScrollEvents.phased(vertical: 0, horizontal: 0, phase: .began)
        usleep(8_000)

        for step in 1...steps {
            let progress = Double(step) / Double(steps)
            let delta = Int32(sign * distance * (1.0 - progress * 0.35) / Double(steps))
            ScrollEvents.phased(vertical: horizontal ? 0 : delta,
                                horizontal: horizontal ? delta : 0,
                                phase: .changed)
            usleep(UInt32(9_000 + step * 1_500))
        }

        ScrollEvents.phased(vertical: 0, horizontal: 0, phase: .ended)
    }
}
