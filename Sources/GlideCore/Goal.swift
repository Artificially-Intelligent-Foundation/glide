public struct Goal: Sendable {
    public var title: String
    public var steps: [String]
    public var success: String
    public var avoid: [String]

    public init(title: String, steps: [String], success: String, avoid: [String] = []) {
        self.title = title
        self.steps = steps
        self.success = success
        self.avoid = avoid
    }
}
