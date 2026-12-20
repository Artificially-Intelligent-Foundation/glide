import CoreGraphics

/// Normalised box, edges as fractions of image width/height (0...1).
public struct Box: Equatable, Sendable {
    public var top: Double
    public var bottom: Double
    public var left: Double
    public var right: Double

    public init(top: Double, bottom: Double, left: Double, right: Double) {
        self.top = top; self.bottom = bottom; self.left = left; self.right = right
    }

    public var centerX: Double { (left + right) / 2 }
    public var centerY: Double { (top + bottom) / 2 }
    public var isValid: Bool { right > left && bottom > top }

    public var cgRect: CGRect {
        CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }

    public func point(in size: CGSize) -> CGPoint {
        CGPoint(x: centerX * size.width, y: centerY * size.height)
    }
}
