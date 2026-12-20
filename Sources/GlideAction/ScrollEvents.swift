import CoreGraphics

public enum ScrollPhase: Int64 {
    case began = 1, changed = 2, ended = 4, cancelled = 8
}

public enum ScrollEvents {
    public static func scroll(vertical: Int32, horizontal: Int32, continuous: Bool = true) {
        guard let event = CGEvent(scrollWheelEvent2Source: EventSource.hid,
                                  units: continuous ? .pixel : .line,
                                  wheelCount: 2,
                                  wheel1: vertical,
                                  wheel2: horizontal,
                                  wheel3: 0) else { return }
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: continuous ? 1 : 0)
        event.post(tap: .cghidEventTap)
    }

    public static func phased(vertical: Int32, horizontal: Int32, phase: ScrollPhase) {
        guard let event = CGEvent(scrollWheelEvent2Source: EventSource.hid,
                                  units: .pixel,
                                  wheelCount: 2,
                                  wheel1: vertical,
                                  wheel2: horizontal,
                                  wheel3: 0) else { return }
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase.rawValue)
        event.post(tap: .cghidEventTap)
    }
}
