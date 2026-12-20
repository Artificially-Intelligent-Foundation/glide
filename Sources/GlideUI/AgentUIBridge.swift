import CoreGraphics
import GlideBrain
import GlideCore

/// Fans agent callbacks out to the pill and the overlay cursor.
@MainActor
public final class AgentUIBridge: AgentObserver {
    private let pill: PillController
    private let cursor: AgentCursorController

    public init(agent: Agent, pill: PillController, cursor: AgentCursorController) {
        self.pill = pill
        self.cursor = cursor
        agent.observer = self
    }

    public func agentDidChange(_ state: RunState) {
        pill.apply(state: state)
        if state.isBusy { cursor.show() } else { cursor.hideCursor() }
    }

    public func agentWillPerform(_ description: String, at point: CGPoint?) {
        pill.apply(intent: description)
        guard let point else { return }
        cursor.show()
        // Snap rather than glide: the click lands long before an animation would.
        cursor.move(toCG: point, click: description.hasPrefix("Click"), animated: false)
    }

    public func agentDidCompleteStep(_ description: String, milliseconds: Int) {
        pill.apply(stepMilliseconds: milliseconds)
    }

    public func agentDidReceiveSteer(_ directive: String) {
        pill.apply(steer: directive)
    }

    public func agentDidFinish() {
        pill.finish()
        cursor.hide()
    }
}
