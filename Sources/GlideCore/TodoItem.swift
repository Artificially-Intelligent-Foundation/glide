public enum TodoState: String, Codable, Sendable {
    case pending, active, done, blocked
}

public struct TodoItem: Codable, Equatable, Sendable {
    public var id: Int
    public var text: String
    public var success: String
    public var state: TodoState
    public var attempts: Int
    /// A broad phase ("Set up the draft") that gets expanded into concrete steps
    /// the first time it becomes active.
    public var isBroad: Bool

    public init(id: Int, text: String, success: String,
                state: TodoState = .pending, attempts: Int = 0, isBroad: Bool = false) {
        self.id = id; self.text = text; self.success = success
        self.state = state; self.attempts = attempts; self.isBroad = isBroad
    }
}
