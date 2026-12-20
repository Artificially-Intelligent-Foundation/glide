import ApplicationServices
import CoreGraphics
import GlideCore

public struct AccessibilitySnapshot {
    public let focus: String
    public let appName: String
    public let windowTitle: String
    public let elements: [ElementInfo]
    public let refs: [AXUIElement]
    public let screenSize: CGSize

    public init(focus: String, appName: String = "", windowTitle: String = "",
                elements: [ElementInfo], refs: [AXUIElement], screenSize: CGSize) {
        self.focus = focus; self.appName = appName; self.windowTitle = windowTitle
        self.elements = elements; self.refs = refs; self.screenSize = screenSize
    }

    public static let empty = AccessibilitySnapshot(focus: "", elements: [], refs: [],
                                                    screenSize: .zero)
}
