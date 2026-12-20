import ApplicationServices
import CoreGraphics

enum AXAttributes {
    static func copy(_ element: AXUIElement, _ attribute: CFString) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return value
    }

    static func string(_ element: AXUIElement, _ attribute: CFString) -> String {
        if let text = copy(element, attribute) as? String { return text }
        return ""
    }

    static func point(_ element: AXUIElement, _ attribute: CFString) -> CGPoint? {
        guard let raw = copy(element, attribute) else { return nil }
        var value = CGPoint.zero
        guard AXValueGetValue(raw as! AXValue, .cgPoint, &value) else { return nil }
        return value
    }

    static func size(_ element: AXUIElement, _ attribute: CFString) -> CGSize? {
        guard let raw = copy(element, attribute) else { return nil }
        var value = CGSize.zero
        guard AXValueGetValue(raw as! AXValue, .cgSize, &value) else { return nil }
        return value
    }

    static func bool(_ element: AXUIElement, _ attribute: CFString) -> Bool? {
        (copy(element, attribute) as? NSNumber)?.boolValue
    }

    static func children(_ element: AXUIElement) -> [AXUIElement] {
        (copy(element, kAXChildrenAttribute as CFString) as? [AXUIElement]) ?? []
    }
}
