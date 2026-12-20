import Carbon
import CoreGraphics

public enum KeyboardEvents {
    public static func press(code: CGKeyCode, flags: CGEventFlags) {
        let source = EventSource.fresh()
        let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false)
        down?.flags = flags
        up?.flags = flags
        down?.post(tap: .cghidEventTap)
        usleep(9_000)
        up?.post(tap: .cghidEventTap)
    }

    public static func key(down: Bool, code: CGKeyCode, flags: CGEventFlags) {
        let event = CGEvent(keyboardEventSource: EventSource.hid, virtualKey: code, keyDown: down)
        event?.flags = flags
        event?.post(tap: .cghidEventTap)
    }

    public static var isSecureInputEnabled: Bool { IsSecureEventInputEnabled() }
}
