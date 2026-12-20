import Foundation
import GlideCore
import GlideTransport

public enum Planner {
    public static func plan(request: String,
                            focus: String,
                            llm: OpenAICompatibleClient) async throws -> TaskPlan {
        let user = """
        Request: \(request)
        Current app: \(focus.isEmpty ? "unknown" : focus)
        """
        let reply = try await llm.complete(system: Prompts.planner,
                                           messages: [.user(user)])
        guard let object = JSON.decodeLoose(reply) as? [String: Any] else {
            return .single(request)
        }

        let rawItems = (object["items"] as? [Any]) ?? []
        var items: [TodoItem] = []
        for entry in rawItems.prefix(7) {
            guard let dict = entry as? [String: Any] else { continue }
            let text = (dict["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !text.isEmpty else { continue }
            let success = (dict["success"] as? String) ?? text
            let broad = (dict["broad"] as? Bool) ?? false
            items.append(TodoItem(id: items.count, text: text, success: success, isBroad: broad))
        }
        if items.isEmpty {
            // Older prompt shape, or a model that ignored the schema.
            let steps = (object["steps"] as? [Any])?.compactMap { $0 as? String } ?? []
            let success = (object["success"] as? String) ?? request
            items = steps.prefix(7).enumerated().map {
                TodoItem(id: $0.offset, text: $0.element, success: success)
            }
        }
        guard !items.isEmpty else { return .single(request) }
        var plan = TaskPlan(items: items)
        plan.start()
        return plan
    }

    /// Splits one broad subtask into concrete steps.
    public static func expand(subtask: TodoItem,
                              request: String,
                              focus: String,
                              done: [String],
                              llm: OpenAICompatibleClient) async throws -> [(text: String, success: String)] {
        let user = """
        Request: \(request)
        Current app: \(focus.isEmpty ? "unknown" : focus)
        Subtask: \(subtask.text)
        Subtask complete when: \(subtask.success)
        Already done:
        \(done.isEmpty ? "  nothing yet" : done.map { "  - \($0)" }.joined(separator: "\n"))
        """
        let reply = try await llm.complete(system: Prompts.expander, messages: [.user(user)])
        guard let object = JSON.decodeLoose(reply) as? [String: Any],
              let raw = object["steps"] as? [Any] else { return [] }
        var steps: [(text: String, success: String)] = []
        for entry in raw.prefix(5) {
            guard let dict = entry as? [String: Any] else { continue }
            let text = (dict["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !text.isEmpty else { continue }
            steps.append((text, (dict["success"] as? String) ?? text))
        }
        return steps
    }
}
