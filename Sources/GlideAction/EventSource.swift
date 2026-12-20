import CoreGraphics

enum EventSource {
    static let hid = CGEventSource(stateID: .hidSystemState)
    static let combined = CGEventSource(stateID: .combinedSessionState)
    static func fresh() -> CGEventSource? {
        let source = CGEventSource(stateID: .hidSystemState)
        source?.setLocalEventsFilterDuringSuppressionState(
            [.permitLocalMouseEvents, .permitLocalKeyboardEvents],
            state: .eventSuppressionStateSuppressionInterval)
        return source
    }
}
