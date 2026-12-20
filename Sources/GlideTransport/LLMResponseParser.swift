import Foundation
import GlideCore

public enum LLMResponseParser {
    public static func text(from root: Any) throws -> String {
        if let message = JSON.value(root, "choices.0.message") as? [String: Any] {
            if let text = content(message["content"]) { return text }
            if let text = message["reasoning_content"] as? String, !text.isEmpty { return text }
        }
        if let text = JSON.value(root, "choices.0.text") as? String { return text }
        if let text = root as? String { return text }
        throw APIError.decode("no message content")
    }

    private static func content(_ any: Any?) -> String? {
        if let text = any as? String { return text }
        if let parts = any as? [Any] {
            let pieces = parts.compactMap { part -> String? in
                guard let dict = part as? [String: Any] else { return nil }
                return dict["text"] as? String
            }
            if !pieces.isEmpty { return pieces.joined() }
        }
        return nil
    }
}
