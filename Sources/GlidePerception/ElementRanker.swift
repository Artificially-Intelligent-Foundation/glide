import Foundation
import GlideCore

/// Orders candidates by how likely they are to be what the request is about, so
/// the model sees ~40 relevant controls instead of 200 in tree order.
public enum ElementRanker {
    private static let leafRoles: Set<String> = [
        "AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuItem",
        "AXLink", "AXSwitch", "AXTextField", "AXTextArea", "AXComboBox", "AXSearchField",
        "AXDisclosureTriangle", "AXSlider", "AXTabGroup", "AXSegmentedControl",
    ]

    public static func rank(_ elements: [ElementInfo], query: String, limit: Int = 60) -> [ElementInfo] {
        let tokens = Set(query.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.count >= 3 })
        guard !tokens.isEmpty else { return Array(elements.prefix(limit)) }

        let scored = elements.map { element -> (ElementInfo, Int) in
            let haystack = (element.label + " " + element.value).lowercased()
            var score = 0
            for token in tokens where haystack.contains(token) { score += 4 }
            if leafRoles.contains("AX" + element.role) { score += 1 }
            if element.isEnabled { score += 1 }
            if element.source == "ax" { score += 1 }
            return (element, score)
        }
        let sorted = scored.sorted {
            if $0.1 != $1.1 { return $0.1 > $1.1 }
            return $0.0.index < $1.0.index
        }
        return Array(sorted.prefix(limit).map(\.0))
    }
}
