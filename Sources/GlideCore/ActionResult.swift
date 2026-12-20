import CoreGraphics

public struct ActionResult: Sendable {
    public let text: String
    public let point: CGPoint?
    public let didClick: Bool

    public init(text: String, point: CGPoint? = nil, didClick: Bool = false) {
        self.text = text; self.point = point; self.didClick = didClick
    }

    public static func failed(_ text: String) -> ActionResult { ActionResult(text: text) }
}
