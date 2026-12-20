import Foundation

/// The LLM field is a full endpoint. Older configs that pointed at a base still work.
public enum LLMEndpoint {
    public static func url(for endpoint: String) -> URL {
        var trimmed = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        guard !trimmed.isEmpty else { return URL(string: "https://invalid.local")! }

        let lower = trimmed.lowercased()
        if lower.hasSuffix("/chat/completions") {
            return URL(string: trimmed) ?? URL(string: "https://invalid.local")!
        }
        if lower.hasSuffix("/v1") {
            return URL(string: trimmed + "/chat/completions") ?? URL(string: "https://invalid.local")!
        }
        if lower.contains("/v1/") {
            return URL(string: trimmed) ?? URL(string: "https://invalid.local")!
        }
        return URLBuilder.endpoint(trimmed, "v1/chat/completions")
    }
}
