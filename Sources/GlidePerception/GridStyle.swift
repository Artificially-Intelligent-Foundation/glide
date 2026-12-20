import CoreGraphics

public struct GridStyle {
    public var spacing: CGFloat
    public var lineAlpha: CGFloat
    public var labelSize: CGFloat
    public var badgeAlpha: CGFloat

    public init(spacing: CGFloat = 100, lineAlpha: CGFloat = 0.22,
                labelSize: CGFloat = 11, badgeAlpha: CGFloat = 0.85) {
        self.spacing = spacing; self.lineAlpha = lineAlpha
        self.labelSize = labelSize; self.badgeAlpha = badgeAlpha
    }

    public static let `default` = GridStyle()
}
