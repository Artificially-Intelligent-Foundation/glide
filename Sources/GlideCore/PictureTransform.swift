import CoreGraphics

/// The single place that knows how picture pixels map to desktop points.
/// Both the renderer (drawing the grid) and the executor (turning a model box
/// into a click) must use this, or every click drifts.
public struct PictureTransform: Equatable, Sendable {
    public let imageSize: CGSize
    public let screenSize: CGSize

    public init(imageSize: CGSize, screenSize: CGSize) {
        self.imageSize = imageSize
        self.screenSize = screenSize
    }

    public var scaleX: CGFloat { screenSize.width / max(imageSize.width, 1) }
    public var scaleY: CGFloat { screenSize.height / max(imageSize.height, 1) }

    /// Normalised box → desktop point.
    public func point(for box: Box) -> CGPoint {
        CGPoint(x: box.centerX * screenSize.width,
                y: box.centerY * screenSize.height)
    }

    /// Desktop point → normalised box, for verification and logging.
    public func box(for point: CGPoint) -> Box {
        let x = point.x / max(screenSize.width, 1)
        let y = point.y / max(screenSize.height, 1)
        return Box(top: y, bottom: y, left: x, right: x)
    }

    /// Desktop point → picture pixel, used when drawing.
    public func imagePoint(for point: CGPoint) -> CGPoint {
        CGPoint(x: point.x / scaleX, y: point.y / scaleY)
    }

    /// Picture pixel → desktop point.
    public func screenPoint(forImagePoint p: CGPoint) -> CGPoint {
        CGPoint(x: p.x * scaleX, y: p.y * scaleY)
    }
}
