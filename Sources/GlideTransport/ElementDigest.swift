import Foundation
import GlideCore

public enum ElementDigest {
    public static func text(_ elements: [ElementInfo], limit: Int = 120) -> String {
        elements.prefix(limit).map(line).joined(separator: "\n")
    }

    public static func line(_ element: ElementInfo) -> String {
        let rect = element.frame
        let rectText = "\(Int(rect.minX)),\(Int(rect.minY)),\(Int(rect.width)),\(Int(rect.height))"
        var parts = [element.id, element.role]
        if !element.label.isEmpty { parts.append("\"\(element.label)\"") }
        if !element.value.isEmpty { parts.append("value=\"\(element.value.prefix(60))\"") }
        parts.append("(\(rectText))")
        if !element.isEnabled { parts.append("disabled") }
        if element.source != "ax" { parts.append("[\(element.source)]") }
        return parts.joined(separator: " ")
    }
}
