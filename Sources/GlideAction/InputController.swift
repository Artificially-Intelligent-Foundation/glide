import CoreGraphics
import Foundation
import GlideCore

public final class InputController {
    private let held = HeldInput()

    public init() {}

    public var isSecureInputEnabled: Bool { KeyboardEvents.isSecureInputEnabled }
    public var hasHeldInput: Bool { !held.isEmpty }

    public func pointer() -> CGPoint { MouseEvents.location() }
    public func warp(to point: CGPoint) { MouseEvents.warp(to: point) }
    public func move(to point: CGPoint) { MouseEvents.move(to: point) }

    /// Posts a click at `point` without moving the system pointer: the event
    /// carries its own location, so the user's cursor stays where they left it.
    public func click(at point: CGPoint, button: MouseButton = .left, count: Int = 1) {
        Log.event("input", "click \(Int(point.x)),\(Int(point.y)) button=\(button.rawValue) count=\(count)")
        MouseEvents.click(at: point, button: button, count: count)
    }

    public func drag(from start: CGPoint, to end: CGPoint) {
        Log.event("input", "drag \(Int(start.x)),\(Int(start.y)) → \(Int(end.x)),\(Int(end.y))")
        MouseEvents.drag(from: start, to: end)
    }

    public func type(_ text: String) {
        Log.event("input", "type \(text.count) chars: \(text.prefix(120))")
        UnicodeTyping.type(text)
    }

    @discardableResult
    public func key(_ name: String, modifiers: [String] = []) -> Bool {
        guard let code = KeyCodeMap.code(for: name) else { return false }
        let flags = KeyCodeMap.flags(for: modifiers)
        Log.event("input", "key \(name) mods=\(modifiers.joined(separator: "+"))")
        held.recordKey(code, flags: flags)
        KeyboardEvents.press(code: code, flags: flags)
        return true
    }

    public func scroll(vertical: Int32, horizontal: Int32 = 0) {
        Log.event("input", "scroll dy=\(vertical) dx=\(horizontal)")
        ScrollEvents.scroll(vertical: vertical, horizontal: horizontal)
    }

    public func swipe(_ direction: SwipeDirection) {
        Log.event("input", "swipe \(direction.rawValue)")
        Gestures.swipe(direction)
    }

    public func functionKey(_ index: Int) {
        Log.event("input", "fn F\(index)")
        FunctionKeys.press(index)
    }

    public func releaseAll() {
        Log.event("input", "releaseAll")
        held.releaseAll()
    }
}
