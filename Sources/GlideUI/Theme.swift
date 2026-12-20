import AppKit

public enum Theme {
    public static let background = NSColor(srgbRed: 0.043, green: 0.043, blue: 0.047, alpha: 1)
    public static let surface = NSColor(srgbRed: 0.09, green: 0.09, blue: 0.10, alpha: 1)
    public static let text = NSColor(white: 0.94, alpha: 1)
    public static let secondary = NSColor(white: 0.62, alpha: 1)
    public static let hairline = NSColor(white: 1.0, alpha: 0.09)

    // Animation timing — one curve everywhere, slightly slow so it reads as motion.
    public static let quick: TimeInterval = 0.24
    public static let standard: TimeInterval = 0.34
    public static let slow: TimeInterval = 0.46
    public static let curve = CAMediaTimingFunction(controlPoints: 0.33, 0.0, 0.2, 1.0)
}
