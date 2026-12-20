import CoreGraphics

public struct CapturedFrame {
    public let image: CGImage
    public let screenSize: CGSize      // points
    public let displayID: CGDirectDisplayID

    public init(image: CGImage, screenSize: CGSize, displayID: CGDirectDisplayID) {
        self.image = image; self.screenSize = screenSize; self.displayID = displayID
    }

    public var pixelSize: CGSize { CGSize(width: image.width, height: image.height) }
}
