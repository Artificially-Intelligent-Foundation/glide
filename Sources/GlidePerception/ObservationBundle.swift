import GlideCore

public struct ObservationBundle {
    public let observation: Observation
    public let snapshot: AccessibilitySnapshot

    public init(observation: Observation, snapshot: AccessibilitySnapshot) {
        self.observation = observation; self.snapshot = snapshot
    }
}
