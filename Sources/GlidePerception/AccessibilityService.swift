import ApplicationServices
import AppKit
import CoreGraphics
import GlideCore

public final class AccessibilityService {
    private let invalidation = AXInvalidation()
    private let cacheLock = NSLock()
    private var cachedSnapshot: AccessibilitySnapshot?
    private var cachedEpoch: UInt64 = .max
    private var cachedPID: pid_t = 0

    public init() {}

    public func snapshot(limit: Int = 120, screenSize: CGSize) -> AccessibilitySnapshot {
        guard Permissions.hasAccessibility else { return .empty }

        let front = NSWorkspace.shared.frontmostApplication
        let pid = front?.processIdentifier ?? 0
        let epoch = invalidation.current

        cacheLock.lock()
        if let cached = cachedSnapshot, cachedPID == pid, cachedEpoch == epoch {
            cacheLock.unlock()
            Log.event("ax", "cache hit pid=\(pid)")
            return cached
        }
        cacheLock.unlock()

        invalidation.observe(pid: pid)
        let started = CFAbsoluteTimeGetCurrent()
        let built = walk(limit: limit, screenSize: screenSize)
        let elapsed = (CFAbsoluteTimeGetCurrent() - started) * 1000
        Log.event("ax", String(format: "walk %.0f ms pid=%d app=%@ elements=%d",
                               elapsed, pid, front?.localizedName ?? "?", built.elements.count))

        cacheLock.lock()
        cachedSnapshot = built
        cachedPID = pid
        cachedEpoch = epoch
        cacheLock.unlock()
        return built
    }

    private func walk(limit: Int, screenSize: CGSize) -> AccessibilitySnapshot {
        let system = AXUIElementCreateSystemWide()
        // A busy or hung app makes AX calls block for seconds. Cap it.
        AXUIElementSetMessagingTimeout(system, 0.5)
        guard let appRaw = AXAttributes.copy(system, kAXFocusedApplicationAttribute as CFString)
        else { return .empty }
        let app = appRaw as! AXUIElement
        AXUIElementSetMessagingTimeout(app, 0.5)

        let appName = NSRunningApplication(processIdentifier: pid(of: app))?.localizedName ?? ""
        let window = AXAttributes.copy(app, kAXFocusedWindowAttribute as CFString)
            .map { $0 as! AXUIElement }
        let windowTitle = window.map { AXAttributes.string($0, kAXTitleAttribute as CFString) } ?? ""

        let focus = [appName, windowTitle].filter { !$0.isEmpty }.joined(separator: " — ")
        let root = window ?? app
        let walker = AXTreeWalker(limit: limit, screenSize: screenSize)
        let result = walker.walk(root)

        return AccessibilitySnapshot(focus: focus, appName: appName, windowTitle: windowTitle,
                                     elements: result.elements,
                                     refs: result.refs, screenSize: screenSize)
    }

    @discardableResult
    public func press(index: Int, in snapshot: AccessibilitySnapshot) -> Bool {
        guard let element = snapshot.refs[safe: index] else { return false }
        var names: CFArray?
        guard AXUIElementCopyActionNames(element, &names) == .success,
              let actions = names as? [String] else { return false }
        guard actions.contains(kAXPressAction as String) else { return false }
        return AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
    }

    @discardableResult
    public func focus(index: Int, in snapshot: AccessibilitySnapshot) -> Bool {
        guard let element = snapshot.refs[safe: index] else { return false }
        return AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString,
                                            kCFBooleanTrue) == .success
    }

    /// Replaces the whole value. Works on native fields, ignored by most web views.
    @discardableResult
    public func replaceText(_ text: String, index: Int, in snapshot: AccessibilitySnapshot) -> Bool {
        guard let element = snapshot.refs[safe: index] else { return false }
        return AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString,
                                            text as CFTypeRef) == .success
    }

    /// Select-all then insert at the caret. This is the path WebKit and Electron
    /// fields actually honour, where setting `AXValue` is silently ignored.
    @discardableResult
    public func insertText(_ text: String, index: Int, in snapshot: AccessibilitySnapshot) -> Bool {
        guard let element = snapshot.refs[safe: index] else { return false }
        AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue)

        let characters = AXAttributes.copy(element, kAXNumberOfCharactersAttribute as CFString) as? Int
        var range = CFRange(location: 0, length: characters ?? 0)
        if let value = AXValueCreate(.cfRange, &range) {
            AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, value)
        }
        return AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString,
                                            text as CFTypeRef) == .success
    }

    /// Password fields legitimately refuse synthetic input.
    public func isSecureField(index: Int, in snapshot: AccessibilitySnapshot) -> Bool {
        guard let element = snapshot.refs[safe: index] else { return false }
        let role = AXAttributes.string(element, kAXRoleAttribute as CFString)
        let subrole = AXAttributes.string(element, kAXSubroleAttribute as CFString)
        return role == "AXSecureTextField" || subrole.contains("Secure")
    }

    /// What the control actually reports back, for verification.
    public func value(index: Int, in snapshot: AccessibilitySnapshot) -> String? {
        guard let element = snapshot.refs[safe: index] else { return nil }
        return AXAttributes.copy(element, kAXValueAttribute as CFString) as? String
    }

    public func focusedElement() -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.5)
        guard let raw = AXAttributes.copy(system, kAXFocusedUIElementAttribute as CFString)
        else { return nil }
        return (raw as! AXUIElement)
    }

    /// True when the element currently has keyboard focus.
    public func isFocused(index: Int, in snapshot: AccessibilitySnapshot) -> Bool {
        guard let element = snapshot.refs[safe: index], let focused = focusedElement()
        else { return false }
        return CFEqual(element, focused)
    }

    /// Roles that actually respond to a press. Containers are deliberately
    /// excluded: pressing a scroll area does nothing useful and swallows the click.
    static let leafRoles: Set<String> = [
        "AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuItem",
        "AXMenuBarItem", "AXLink", "AXSwitch", "AXDisclosureTriangle",
        "AXSlider", "AXTabGroup", "AXSegmentedControl", "AXToolbar",
    ]

    public func isLeafControl(_ element: ElementInfo) -> Bool {
        AccessibilityService.leafRoles.contains("AX" + element.role)
    }

    /// The leaf control a click should land on: the element under the point if
    /// it is pressable, otherwise the nearest leaf whose frame contains it.
    public func pressTarget(at point: CGPoint,
                            in snapshot: AccessibilitySnapshot,
                            slack: CGFloat = 14) -> ElementInfo? {
        if let hit = elementIndex(at: point, in: snapshot),
           let element = snapshot.elements.first(where: { $0.index == hit }),
           isLeafControl(element) {
            return element
        }
        let candidates = snapshot.elements.filter { isLeafControl($0) && $0.isEnabled }
        let nearest = candidates
            .map { element -> (ElementInfo, CGFloat, CGFloat) in
                let gap = distance(point, element.frame)
                // A small control only snaps when the point is really inside it.
                let allowed = min(slack, max(4, element.frame.height * 0.6))
                return (element, gap, allowed)
            }
            .filter { $0.1 <= $0.2 }
            .sorted { $0.1 < $1.1 }
        return nearest.first?.0
    }

    /// Best element under a screen point, preferring enabled controls with a label.
    public func elementIndex(at point: CGPoint, in snapshot: AccessibilitySnapshot) -> Int? {
        let hits = snapshot.elements.filter { $0.frame.contains(point) }
        let ranked = hits.sorted { lhs, rhs in
            let lhsScore = (lhs.isTextField ? 2 : 0) + (lhs.isEnabled ? 1 : 0) + (lhs.label.isEmpty ? 0 : 1)
            let rhsScore = (rhs.isTextField ? 2 : 0) + (rhs.isEnabled ? 1 : 0) + (rhs.label.isEmpty ? 0 : 1)
            if lhsScore != rhsScore { return lhsScore > rhsScore }
            return lhs.frame.width * lhs.frame.height < rhs.frame.width * rhs.frame.height
        }
        return ranked.first?.index
    }

    private func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return sqrt(dx * dx + dy * dy)
    }

    private func pid(of app: AXUIElement) -> pid_t {
        var pid: pid_t = 0
        AXUIElementGetPid(app, &pid)
        return pid
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
