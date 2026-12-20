import Foundation
import GlideCore

public enum LLMRequestBuilder {
    public static func body(settings: LLMSettings,
                            system: String,
                            messages: [LLMMessage],
                            imageJPEG: Data?) -> [String: Any] {
        var out: [[String: Any]] = [["role": "system", "content": system]]
        let lastUserIndex = messages.lastIndex(where: { $0.role == "user" })

        for (index, message) in messages.enumerated() {
            if let imageJPEG, index == lastUserIndex {
                out.append([
                    "role": message.role,
                    "content": [
                        ["type": "text", "text": message.text],
                        ["type": "image_url",
                         "image_url": ["url": "data:image/jpeg;base64,\(imageJPEG.base64EncodedString())"]],
                    ],
                ])
            } else {
                out.append(["role": message.role, "content": message.text])
            }
        }

        var body: [String: Any] = [
            "model": settings.model,
            "messages": out,
            "temperature": 0.2,
        ]
        if let reasoning = settings.reasoningParameter {
            body["reasoning_effort"] = reasoning
        }
        return body
    }
}
