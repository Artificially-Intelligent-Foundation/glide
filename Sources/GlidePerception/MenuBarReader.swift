import ApplicationServices
import Foundation
import GlideCore

/// Reads the frontmost app's menu bar and presses items in it. This is the
/// "dynamic tool builder": the available menu actions change with the app.
public final class MenuBarReader {
    public init() {}

    public struct Item: Equatable, Sendable {
        public let path: String      // "File > New Window"
        public let enabled: Bool
    }

    public func items(limit: Int = 80) -> [Item] {
        guard let app = frontmostApp() else { return [] }
        guard let barRaw = AXAttributes.copy(app, kAXMenuBarAttribute as CFString) else { return [] }
        let bar = barRaw as! AXUIElement
        AXUIElementSetMessagingTimeout(bar, 0.5)

        var out: [Item] = []
        for top in AXAttributes.children(bar) {
            let title = AXAttributes.string(top, kAXTitleAttribute as CFString)
            guard !title.isEmpty else { continue }
            for menu in AXAttributes.children(top) {
                collect(menu, prefix: title, into: &out, limit: limit)
            }
            if out.count >= limit { break }
        }
        return out
    }

    /// Presses the item whose path matches (or ends with) the requested path.
    public func press(path: String) -> Bool {
        guard let app = frontmostApp() else { return false }
        guard let barRaw = AXAttributes.copy(app, kAXMenuBarAttribute as CFString) else { return false }
        let bar = barRaw as! AXUIElement
        AXUIElementSetMessagingTimeout(bar, 0.5)

        let wanted = path.lowercased()
        for top in AXAttributes.children(bar) {
            let title = AXAttributes.string(top, kAXTitleAttribute as CFString)
            for menu in AXAttributes.children(top) {
                if let hit = find(menu, prefix: title, wanted: wanted, depth: 0) {
                    return AXUIElementPerformAction(hit, kAXPressAction as CFString) == .success
                }
            }
        }
        return false
    }

    // MARK: Internals

    private func collect(_ element: AXUIElement, prefix: String,
                         into out: inout [Item], limit: Int) {
        for child in AXAttributes.children(element) {
            guard out.count < limit else { return }
            let title = AXAttributes.string(child, kAXTitleAttribute as CFString)
            guard !title.isEmpty else { continue }
            let role = AXAttributes.string(child, kAXRoleAttribute as CFString)
            let enabled = AXAttributes.bool(child, kAXEnabledAttribute as CFString) ?? true
            let path = prefix.isEmpty ? title : "\(prefix) > \(title)"

            if role == "AXMenuItem" {
                out.append(Item(path: path, enabled: enabled))
            } else {
                collect(child, prefix: path, into: &out, limit: limit)
            }
        }
    }

    private func find(_ element: AXUIElement, prefix: String,
                      wanted: String, depth: Int) -> AXUIElement? {
        guard depth < 4 else { return nil }
        for child in AXAttributes.children(element) {
            let title = AXAttributes.string(child, kAXTitleAttribute as CFString)
            guard !title.isEmpty else { continue }
            let role = AXAttributes.string(child, kAXRoleAttribute as CFString)
            let path = prefix.isEmpty ? title : "\(prefix) > \(title)"
            let lower = path.lowercased()

            if role == "AXMenuItem", lower == wanted || lower.hasSuffix(wanted) {
                return child
            }
            if let hit = find(child, prefix: path, wanted: wanted, depth: depth + 1) { return hit }
        }
        return nil
    }

    private func frontmostApp() -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.5)
        guard let raw = AXAttributes.copy(system, kAXFocusedApplicationAttribute as CFString)
        else { return nil }
        return (raw as! AXUIElement)
    }
}
