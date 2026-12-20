import CoreGraphics
import GlideCore

/// Implemented by the UI so the brain stays free of any view dependency.
@MainActor
public protocol AgentObserver: AnyObject {
    func agentDidReceiveSteer(_ directive: String)
    func agentDidChange(_ state: RunState)
    func agentWillPerform(_ description: String, at point: CGPoint?)
    /// The step finished; how long the action itself took.
    func agentDidCompleteStep(_ description: String, milliseconds: Int)
    func agentDidFinish()
}

public extension AgentObserver {
    func agentDidReceiveSteer(_ directive: String) {}
    func agentDidCompleteStep(_ description: String, milliseconds: Int) {}
}
