import Foundation
import GlideCore
import GlideTransport

public enum Monitor {
    /// Verifies and, if needed, re-plans. Gets the same picture Jev saw, with a
    /// hard timeout so a slow supervisor can never wedge the loop.
    public static func review(plan: TaskPlan,
                              goal: String,
                              recentSteps: [String],
                              image: Data,
                              llm: OpenAICompatibleClient,
                              timeout: TimeInterval = 15) async throws -> Verdict {
        let items = plan.items.map { item -> String in
            let mark = item.state == .done ? "x" : (item.state == .active ? ">" : " ")
            return "  [\(mark)] \(item.text)  —  done when: \(item.success)"
        }.joined(separator: "\n")

        let user = """
        Goal: \(goal)
        Todo:
        \(items)
        Active item: \(plan.active?.text ?? "none") (attempts: \(plan.active?.attempts ?? 0))
        Last actions:
        \(recentSteps.suffix(6).enumerated().map { "  \($0.offset + 1). \($0.element)" }.joined(separator: "\n"))

        The screenshot shows the current screen.
        """

        let reply = try await withThrowingTaskGroup(of: String.self) { group -> String in
            group.addTask {
                try await llm.complete(system: Prompts.monitor, messages: [.user(user)],
                                       imageJPEG: image.isEmpty ? nil : image)
            }
            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                throw CancellationError()
            }
            defer { group.cancelAll() }
            guard let first = try await group.next() else { throw CancellationError() }
            return first
        }

        guard let object = JSON.decodeLoose(reply) as? [String: Any] else { return .proceed }
        let verdict = (object["verdict"] as? String)?.lowercased() ?? "continue"
        let confidence = (object["confidence"] as? Double) ?? 0.5

        switch verdict {
        case "replan":
            guard confidence >= 0.5 else { return .proceed }
            let items = (object["items"] as? [Any])?.compactMap { $0 as? String } ?? []
            guard !items.isEmpty else { return .proceed }
            return .replan(items: items, reason: (object["reason"] as? String) ?? "")
        case "blocked":
            guard confidence >= 0.6 else { return .proceed }
            return .blocked((object["reason"] as? String) ?? "Stopped.")
        case "abort":
            return .replan(items: [], reason: (object["reason"] as? String) ?? "Stopped.")
        default:
            return .proceed
        }
    }
}
