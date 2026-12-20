import ApplicationServices
import CoreGraphics
import GlideCore

final class AXTreeWalker {
    private let limit: Int
    private let screenSize: CGSize
    private var elements: [ElementInfo] = []
    private var refs: [AXUIElement] = []
    private var visited = 0

    init(limit: Int, screenSize: CGSize) {
        self.limit = limit
        self.screenSize = screenSize
    }

    func walk(_ root: AXUIElement) -> (elements: [ElementInfo], refs: [AXUIElement]) {
        descend(root, depth: 0)
        return (elements, refs)
    }

    private func descend(_ element: AXUIElement, depth: Int) {
        guard elements.count < limit, depth < 40, visited < 4000 else { return }
        visited += 1

        if let info = describe(element) {
            elements.append(info)
            refs.append(element)
        }
        for child in AXAttributes.children(element) {
            descend(child, depth: depth + 1)
        }
    }

    private func describe(_ element: AXUIElement) -> ElementInfo? {
        let role = AXAttributes.string(element, kAXRoleAttribute as CFString)
        guard !role.isEmpty else { return nil }
        guard let origin = AXAttributes.point(element, kAXPositionAttribute as CFString),
              let size = AXAttributes.size(element, kAXSizeAttribute as CFString)
        else { return nil }
        guard size.width > 4, size.height > 4 else { return nil }
        guard origin.x + size.width > 0, origin.y + size.height > 0,
              origin.x < screenSize.width, origin.y < screenSize.height else { return nil }

        let label = AXAttributes.string(element, kAXTitleAttribute as CFString)
            + AXAttributes.string(element, kAXDescriptionAttribute as CFString)
        var value = AXAttributes.string(element, kAXValueAttribute as CFString)
        let isTextField = AXTreeWalker.textFieldRoles.contains(role)

        if !isTextField, label.isEmpty, value.isEmpty,
           !AXTreeWalker.alwaysInteresting.contains(role) {
            return nil
        }
        if value.count > 80 { value = String(value.prefix(80)) }

        return ElementInfo(
            index: elements.count,
            role: role.replacingOccurrences(of: "AX", with: ""),
            label: label.trimmingCharacters(in: .whitespacesAndNewlines),
            value: value,
            frame: CGRect(origin: origin, size: size),
            isTextField: isTextField,
            isEnabled: AXAttributes.bool(element, kAXEnabledAttribute as CFString) ?? true
        )
    }

    static let textFieldRoles: Set<String> = [
        "AXTextField", "AXTextArea", "AXSearchField", "AXComboBox",
    ]

    static let alwaysInteresting: Set<String> = [
        "AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuItem",
        "AXMenuBarItem", "AXLink", "AXTabGroup", "AXRadioGroup", "AXSlider",
        "AXSwitch", "AXDisclosureTriangle", "AXSegmentedControl", "AXToolbar",
        "AXScrollArea", "AXTable", "AXOutline",
    ]
}
