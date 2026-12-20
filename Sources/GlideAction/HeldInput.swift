import CoreGraphics
import Foundation

/// Tracks every pressed key and button so a stop can always release them.
public final class HeldInput {
    private var keys = Set<CGKeyCode>()
    private var buttons = Set<MouseButton>()
    private var flags: CGEventFlags = []

    public init() {}

    func recordKey(_ code: CGKeyCode, flags: CGEventFlags) {
        keys.insert(code)
        self.flags = flags
    }

    func recordButton(_ button: MouseButton) { buttons.insert(button) }

    public var isEmpty: Bool { keys.isEmpty && buttons.isEmpty && flags.isEmpty }

    public func releaseAll() {
        for button in buttons {
            MouseEvents.button(button, down: false, at: MouseEvents.location())
        }
        for code in keys {
            KeyboardEvents.key(down: false, code: code, flags: [])
        }
        for (mask, code) in HeldInput.modifierCodes where flags.contains(mask) {
            KeyboardEvents.key(down: false, code: code, flags: [])
        }
        keys.removeAll(); buttons.removeAll(); flags = []
    }

    static let modifierCodes: [(CGEventFlags, CGKeyCode)] = [
        (.maskCommand, 55), (.maskShift, 56), (.maskAlternate, 58), (.maskControl, 59),
    ]
}
