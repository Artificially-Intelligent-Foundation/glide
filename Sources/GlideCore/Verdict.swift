public enum Verdict: Sendable {
    case proceed
    case replan(items: [String], reason: String)
    case blocked(String)
}
