import CoreGraphics

public enum MouseEvents {
    public static func move(to point: CGPoint) {
        guard let event = CGEvent(mouseEventSource: EventSource.hid, mouseType: .mouseMoved,
                                  mouseCursorPosition: point, mouseButton: .left) else { return }
        event.post(tap: .cghidEventTap)
    }

    public static func click(at point: CGPoint, button: MouseButton, count: Int) {
        let source = EventSource.fresh()
        for index in 1...max(1, count) {
            let down = CGEvent(mouseEventSource: source, mouseType: button.downType,
                               mouseCursorPosition: point, mouseButton: button.cgButton)
            let up = CGEvent(mouseEventSource: source, mouseType: button.upType,
                             mouseCursorPosition: point, mouseButton: button.cgButton)
            down?.setIntegerValueField(.mouseEventClickState, value: Int64(index))
            up?.setIntegerValueField(.mouseEventClickState, value: Int64(index))
            down?.post(tap: .cghidEventTap)
            usleep(12_000)
            up?.post(tap: .cghidEventTap)
            if index < count { usleep(40_000) }
        }
    }

    public static func button(_ button: MouseButton, down: Bool, at point: CGPoint) {
        let type = down ? button.downType : button.upType
        guard let event = CGEvent(mouseEventSource: EventSource.hid, mouseType: type,
                                  mouseCursorPosition: point, mouseButton: button.cgButton) else { return }
        event.post(tap: .cghidEventTap)
    }

    /// Press at `from`, glide through waypoints, release at `to`. No cursor move.
    public static func drag(from start: CGPoint, to end: CGPoint, steps: Int = 18) {
        let source = EventSource.fresh()
        func post(_ type: CGEventType, _ point: CGPoint) {
            guard let event = CGEvent(mouseEventSource: source, mouseType: type,
                                      mouseCursorPosition: point, mouseButton: .left)
            else { return }
            event.post(tap: .cghidEventTap)
        }

        post(.leftMouseDown, start)
        usleep(40_000)
        let count = max(2, steps)
        for step in 1...count {
            let t = CGFloat(step) / CGFloat(count)
            // Ease in-out so the drag looks like a hand, not a teleport.
            let eased = t * t * (3 - 2 * t)
            let point = CGPoint(x: start.x + (end.x - start.x) * eased,
                                y: start.y + (end.y - start.y) * eased)
            post(.leftMouseDragged, point)
            usleep(12_000)
        }
        usleep(40_000)
        post(.leftMouseUp, end)
    }

    public static func warp(to point: CGPoint) {
        CGWarpMouseCursorPosition(point)
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    public static func location() -> CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }
}
