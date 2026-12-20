import AppKit
import CoreGraphics

public enum ScreenGeometry {
    /// CG (top-left origin, global) → AppKit (bottom-left origin, global).
    public static func appKitPoint(fromCG point: CGPoint) -> CGPoint {
        let mainHeight = CGDisplayBounds(CGMainDisplayID()).height
        return CGPoint(x: point.x, y: mainHeight - point.y)
    }

    public static func screen(containing point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
    }

    /// Pill sits under the notch / menu bar, horizontally centred.
    public static func pillFrame(size: CGSize, on screen: NSScreen) -> NSRect {
        let topInset = max(screen.safeAreaInsets.top, 8)
        let y = screen.frame.maxY - topInset - size.height - 6
        return NSRect(x: screen.frame.midX - size.width / 2, y: y,
                      width: size.width, height: size.height)
    }
}
