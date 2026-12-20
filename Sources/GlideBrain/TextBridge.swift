import Foundation
import GlideCore
import GlideTransport

/// Jev can only point at a field; the LLM owns every string that gets typed.
public enum TextBridge {
    public static func text(request: String,
                            goal: String,
                            recentSteps: [String],
                            fieldLabel: String,
                            app: String,
                            llm: OpenAICompatibleClient) async throws -> String {
        var user = """
        The user asked: "\(request)"
        Goal: \(goal)
        App: \(app.isEmpty ? "unknown" : app)
        Field: \(fieldLabel.isEmpty ? "an empty text field" : fieldLabel)
        """
        if !recentSteps.isEmpty {
            user += "\nActions already taken:\n"
                + recentSteps.suffix(4).enumerated()
                    .map { "\($0.offset + 1). \($0.element)" }
                    .joined(separator: "\n")
        }

        var reply = try await llm.complete(system: Prompts.textWriter, messages: [.user(user)])
        reply = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if reply.hasPrefix("```") {
            reply = reply.split(separator: "\n", omittingEmptySubsequences: false)
                .filter { !$0.hasPrefix("```") }
                .joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if reply.count >= 2, reply.hasPrefix("\""), reply.hasSuffix("\"") {
            reply = String(reply.dropFirst().dropLast())
        }
        return String(reply.prefix(400))
    }
}
