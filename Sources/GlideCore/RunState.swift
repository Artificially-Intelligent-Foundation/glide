public enum RunState: Equatable, Sendable {
    case idle
    case thinking
    case acting(String)
    case finished(String)
    case failed(String)

    public var isBusy: Bool {
        switch self {
        case .thinking, .acting: return true
        default: return false
        }
    }
}
