import Foundation

public struct LLMSettings: Codable, Equatable, Sendable {
    public var baseURL: String
    public var apiKey: String
    public var model: String
    public var maxContextTokens: Int
    public var reasoning: String      // off | low | medium | high

    public init(baseURL: String = "https://api.openai.com/v1/chat/completions",
                apiKey: String = "",
                model: String = "gpt-4.1",
                maxContextTokens: Int = 64_000,
                reasoning: String = "medium") {
        self.baseURL = baseURL; self.apiKey = apiKey; self.model = model
        self.maxContextTokens = maxContextTokens; self.reasoning = reasoning
    }

    public var reasoningParameter: String? {
        reasoning == "off" || reasoning.isEmpty ? nil : reasoning
    }
}
