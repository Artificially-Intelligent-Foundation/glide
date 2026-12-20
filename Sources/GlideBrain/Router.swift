import Foundation
import GlideCore
import GlideTransport

public enum Router {
    /// `true` when the request can be handled by Jev alone.
    public static func isSimple(request: String, focus: String, jev: JevClient) async throws -> Bool {
        let state: [String: Any] = ["request": request, "focus": focus]
        let questions: [String: Any] = [
            "complexity": [
                "type": "choice",
                "instructions": "How much work does `state.request` need on this Mac?",
                "criteria": [
                    "simple": "One obvious action from the current screen, finished in a single step.",
                    "complex": "Several steps, navigation, several apps, or information that must be looked up.",
                ],
            ],
        ]
        let answers = try await jev.ask(state: state, questions: questions)
        let choice = (answers["complexity"] as? [String: Any])?["choice"] as? String
        return choice == "simple"
    }
}
